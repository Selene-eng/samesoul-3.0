"""截图回归：模糊意图不扣费，异步状态与成片必须真实。"""
import sqlite3

import httpx
import pytest
from langgraph.checkpoint.sqlite import SqliteSaver
from sqlalchemy import create_engine, select
from sqlalchemy.orm import Session
from sqlalchemy.pool import StaticPool

from app.agent.smart_planner import match_deterministic_action_turn
from app.agent.tools import execute_tool_with_scope_lock
from app.core.config import settings
from app.core.database import Base
from app.models.entities import GeneratedMediaRecord, UserProfile, VideoGenerationTaskRecord
from app.schemas.api_schemas import ChatTurnRequest
from app.services import seedance_service as service


@pytest.fixture
def db():
    engine = create_engine('sqlite://', connect_args={'check_same_thread': False}, poolclass=StaticPool)
    Base.metadata.create_all(engine)
    with Session(engine) as session:
        session.add(UserProfile(id='default_user'))
        session.commit()
        yield session
    engine.dispose()


def plan(db, text, history=None):
    return match_deterministic_action_turn(clean_input=text, quoted_title=None, is_side_chat=False,
        history_msgs=history or [], recalled_context=[], injected_tools=[],
        profile=db.get(UserProfile, 'default_user'), ckpt_backend_name='test')


@pytest.mark.parametrize('text', ['我想生成个视频', '我要生成视频', '帮我生成个视频', '生成一段视频',
    '请帮我做一个5秒的横屏视频', '给我制作一个1080p有声视频', '我想要个视频'])
def test_vague_video_intent_asks_theme_without_submission(db, text):
    result = plan(db, text)
    assert result and not result['planned_tool_calls']
    assert '想做什么主题的视频' in result['draft_reply']
    assert not db.scalars(select(VideoGenerationTaskRecord)).all()


def test_theme_continuation_preserves_parameters(db):
    result = plan(db, '小猫在窗边晒太阳', [
        {'role': 'user', 'content': '帮我做一个8秒的横屏无声视频'},
        {'role': 'assistant', 'content': '想做什么主题的视频？描述一下主体和画面就行。'}])
    args = result['planned_tool_calls'][0]['args']
    assert '小猫在窗边晒太阳' in args['prompt']
    assert args['duration'] == 8 and args['ratio'] == '16:9' and not args['generate_audio']


@pytest.mark.parametrize('text', ['取消', '算了', '好的', '多少钱？', '你支持什么模型', '你好', '帮我画张图', '我想翻译一段英文'])
def test_theme_question_does_not_hijack_other_turns(db, text):
    result = plan(db, text, [{'role': 'assistant', 'content': '想做什么主题的视频？'}])
    assert not result or not any(t['name'] == 'generate_video' for t in result['planned_tool_calls'])


def test_urge_does_not_repeat_a_submitted_video(db):
    result = plan(db, '直接执行', [
        {'role': 'user', 'content': '生成一个小猫打哈欠的视频'},
        {'role': 'assistant', 'content': '视频任务已提交，正在排队。'}])
    assert not result['planned_tool_calls']


@pytest.fixture
def mock_ark(monkeypatch):
    monkeypatch.setattr(settings, 'ark_api_key', 'test-video-key')
    monkeypatch.setattr(service, '_ensure_background_poller', lambda *a: None)
    monkeypatch.setattr(service, '_download_to_media_store', lambda *a: None)
    def install(response):
        monkeypatch.setattr(service, '_ark_http_client', lambda **kw: httpx.Client(transport=httpx.MockTransport(lambda r: response)))
    return install


def test_missing_video_key_is_failure_never_local_success(db, monkeypatch):
    monkeypatch.setattr(settings, 'ark_api_key', '')
    monkeypatch.setattr(settings, 'llm_api_key', 'unrelated-chat-key')
    task, media = service.submit_seedance_video_task(db, prompt='小猫打哈欠')
    assert task.status == media.status == 'failed'
    assert task.ark_task_id is None and media.network_url is None
    assert 'ARK_API_KEY' in media.error_message


@pytest.mark.parametrize('response', [httpx.Response(403, text='access denied'), httpx.Response(200, json={})])
def test_rejected_or_missing_task_id_is_failure(db, mock_ark, response):
    mock_ark(response)
    task, media = service.submit_seedance_video_task(db, prompt='小猫打哈欠')
    assert task.status == media.status == 'failed'
    assert task.error_message and media.error_message


def test_real_task_progress_and_missing_output(db, mock_ark):
    mock_ark(httpx.Response(200, json={'id': 'ark-test-1'}))
    task, media = service.submit_seedance_video_task(db, session_id='video-session', prompt='小猫打哈欠')
    assert task.status == media.status == 'queued' and media.network_url is None
    service._sync_ark_task_dict_to_db(db, task, {'status': 'running'})
    assert task.status == media.status == 'running'
    service._sync_ark_task_dict_to_db(db, task, {'status': 'succeeded', 'content': {}})
    assert task.status == media.status == 'failed'
    assert '未提供' in task.error_message


def test_real_output_and_provider_failure(db, mock_ark):
    mock_ark(httpx.Response(200, json={'id': 'ark-test-2'}))
    task, media = service.submit_seedance_video_task(db, prompt='小猫打哈欠')
    service._sync_ark_task_dict_to_db(db, task, {'status': 'succeeded', 'duration': 8,
        'content': {'video_url': 'https://example.com/actual.mp4'}})
    assert task.status == media.status == 'succeeded'
    assert media.network_url == 'https://example.com/actual.mp4' and media.duration_seconds == 8
    task2, media2 = service.submit_seedance_video_task(db, prompt='小狗打哈欠')
    service._sync_ark_task_dict_to_db(db, task2, {'status': 'failed', 'error': {'message': 'access denied'}})
    assert task2.status == media2.status == 'failed' and media2.error_message


def test_edit_does_not_pick_video_from_another_session(db, monkeypatch):
    db.add(VideoGenerationTaskRecord(id='other-video', session_id='other-session', status='succeeded',
        remote_video_url='https://example.com/other.mp4'))
    db.commit()
    monkeypatch.setattr('app.agent.tools.submit_seedance_video_task', lambda **kw: pytest.fail('不应提交跨会话视频'))
    result = execute_tool_with_scope_lock(db, db.get(UserProfile, 'default_user'), 'generate_video',
        {'prompt': '把视频延长5秒', 'omni_reference_task_type': 'extend'}, False, session_id='current-session')
    assert '当前会话没有' in result['assistant_reply'] and 'generated_media' not in result


@pytest.mark.parametrize('stream', [False, True])
def test_graph_reports_failure_and_resets_video_response(db, monkeypatch, stream):
    from app.agent import graph
    connection = sqlite3.connect(':memory:', check_same_thread=False)
    saver = SqliteSaver(connection)
    saver.setup()
    monkeypatch.setattr(graph, 'get_checkpointer', lambda: (saver, 'isolated-video-test'))
    monkeypatch.setattr(graph, 'build_candidate_specs', lambda **kw: [])
    monkeypatch.setattr(graph, 'extension_tools', lambda *a: ([], ''))
    monkeypatch.setattr(graph, 'complete_djh2_llm', lambda **kw: {'content': '你好，有什么需要帮忙的？', 'tool_calls': []})
    monkeypatch.setattr(graph, 'needs_realtime_web_search', lambda *a: False)
    monkeypatch.setattr(settings, 'ark_api_key', '')
    monkeypatch.setattr(settings, 'ollama_enabled', False)
    vague = graph.run_samesoul_langgraph_turn(db, ChatTurnRequest(session_id='my-video', user_text='我想生成个视频'))
    assert '主题' in vague.reply_text and vague.generated_media is None
    req = ChatTurnRequest(session_id='my-video', user_text='小猫在窗边晒太阳')
    if stream:
        import json
        events = ''.join(graph.stream_samesoul_langgraph_turn(db, req))
        done = next(block for block in events.split('\n\n') if block.startswith('event: done'))
        result = json.loads(done.split('data: ', 1)[1])
        assert '视频生成失败' in result['reply_text']
        assert result['generated_media']['status'] == 'failed'
    else:
        result = graph.run_samesoul_langgraph_turn(db, req)
        assert '视频生成失败' in result.reply_text and '已提交' not in result.reply_text
        assert result.generated_media.status == 'failed' and result.follow_up_bubble_text is None
    task = db.scalar(select(VideoGenerationTaskRecord))
    assert task.session_id == 'my-video'
    normal = graph.run_samesoul_langgraph_turn(db, ChatTurnRequest(session_id='my-video', user_text='你好'))
    assert '视频生成失败' not in normal.reply_text and normal.generated_media is None
    connection.close()


@pytest.mark.parametrize('error_type, message, expected', [
    (httpx.ConnectError, '[SSL: UNEXPECTED_EOF_WHILE_READING] EOF occurred in violation of protocol (_ssl.c:1032)', '连接视频服务时中断'),
    (httpx.ReadTimeout, 'response timed out', '暂未确认提交结果'),
])
def test_network_error_never_claims_success_or_repeats_submission(db, monkeypatch, error_type, message, expected):
    monkeypatch.setattr(settings, 'ark_api_key', 'test-video-key')
    requests = []
    def handle(request):
        requests.append(request)
        raise error_type(message, request=request)
    monkeypatch.setattr(service, '_ark_http_client', lambda **kw: httpx.Client(transport=httpx.MockTransport(handle)))
    task, media = service.submit_seedance_video_task(db, prompt='小猫在窗边晒太阳')
    assert len(requests) == 1
    assert task.status == media.status == 'failed' and task.ark_task_id is None
    assert expected in task.error_message
    assert '[SSL:' not in media.error_message and '_ssl.c' not in media.error_message


def cancel_task(db, status='queued'):
    task = VideoGenerationTaskRecord(id='cancel-test', ark_task_id='cgt-test', media_id='cancel-media', status=status)
    media = GeneratedMediaRecord(id='cancel-media', is_video=True, title='小猫视频', prompt='小猫在窗边',
        art_preset='empress_heroine', status=status)
    db.add_all([task, media])
    db.commit()
    return task, media


def cancellation_transport(monkeypatch, statuses, delete_status=200):
    requests = []
    states = iter(statuses)
    def handle(request):
        requests.append(request.method)
        if request.method == 'DELETE':
            return httpx.Response(delete_status, json={})
        return httpx.Response(200, json={'status': next(states)})
    monkeypatch.setattr(service, '_ark_http_client', lambda **kw: httpx.Client(transport=httpx.MockTransport(handle)))
    monkeypatch.setattr(settings, 'ark_api_key', 'test-video-key')
    return requests


def test_cancel_queued_requires_provider_confirmation_and_is_idempotent(db, monkeypatch):
    task, media = cancel_task(db)
    requests = cancellation_transport(monkeypatch, ['queued', 'cancelled'])
    _, cancelled, message = service.cancel_seedance_video_task(db, task.id)
    assert cancelled and '已取消' in message
    assert task.status == media.status == 'cancelled'
    assert requests == ['GET', 'DELETE', 'GET']
    service.cancel_seedance_video_task(db, task.id)
    assert requests == ['GET', 'DELETE', 'GET']  # 重复点击不能变成删除 cancelled 记录。
    service._sync_ark_task_dict_to_db(db, task, {'status': 'running'})
    assert task.status == media.status == 'cancelled'  # 先发后到的轮询不能复活任务。


@pytest.mark.parametrize('initial', ['queued', 'running'])
def test_cancel_refreshes_running_status_without_delete(db, monkeypatch, initial):
    task, media = cancel_task(db, initial)
    requests = cancellation_transport(monkeypatch, ['running'])
    _, cancelled, message = service.cancel_seedance_video_task(db, task.id)
    assert not cancelled and '不支持中途取消' in message
    assert task.status == media.status == 'running'
    assert requests == ['GET']


@pytest.mark.parametrize('status', ['succeeded', 'failed', 'expired', 'cancelled'])
def test_cancel_never_deletes_terminal_tasks(db, monkeypatch, status):
    task, _ = cancel_task(db, status)
    requests = cancellation_transport(monkeypatch, [])
    result, cancelled, _ = service.cancel_seedance_video_task(db, task.id)
    assert result.status == status and cancelled == (status == 'cancelled')
    assert not requests


@pytest.mark.parametrize('after, delete_status', [('queued', 200), ('running', 409)])
def test_cancel_race_never_claims_false_success(db, monkeypatch, after, delete_status):
    task, media = cancel_task(db)
    requests = cancellation_transport(monkeypatch, ['queued', after], delete_status)
    _, cancelled, message = service.cancel_seedance_video_task(db, task.id)
    assert not cancelled and task.status == media.status == after
    assert requests == ['GET', 'DELETE', 'GET']
    assert '已取消' not in message


def test_cancel_unknown_provider_state_never_sends_delete(db, monkeypatch):
    task, _ = cancel_task(db)
    requests = cancellation_transport(monkeypatch, ['unknown'])
    with pytest.raises(service.VideoTaskCancellationError):
        service.cancel_seedance_video_task(db, task.id)
    assert requests == ['GET'] and task.status == 'queued'


def test_cancel_endpoint_preserves_truth_on_success_and_provider_failure(db, monkeypatch):
    from fastapi import FastAPI
    from fastapi.testclient import TestClient
    from app.api.routes import router
    from app.core.database import get_db
    task, _ = cancel_task(db)
    cancellation_transport(monkeypatch, ['queued', 'cancelled'])
    app = FastAPI()
    app.include_router(router)
    app.dependency_overrides[get_db] = lambda: db
    with TestClient(app) as client:
        response = client.post(f'/v1/videos/tasks/{task.id}/cancel')
        assert response.status_code == 200
        assert response.json()['cancelled'] and response.json()['task']['status'] == 'cancelled'
        assert client.post('/v1/videos/tasks/missing/cancel').status_code == 404
        task.status = 'queued'
        db.commit()
        monkeypatch.setattr(settings, 'ark_api_key', '')
        failed = client.post(f'/v1/videos/tasks/{task.id}/cancel')
        assert failed.status_code == 502 and task.status == 'queued'
