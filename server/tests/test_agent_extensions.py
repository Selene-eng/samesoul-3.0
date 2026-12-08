import json
import sqlite3
from types import SimpleNamespace

import httpx
import pytest
from langgraph.checkpoint.sqlite import SqliteSaver
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.database import Base
from app.models.entities import UserProfile
from app.schemas.api_schemas import ChatTurnRequest
from app.services import agent_extensions as ext


@pytest.fixture
def skill_root(tmp_path, monkeypatch):
    root = tmp_path / "skills"
    package = root / "test-skill"
    package.mkdir(parents=True)
    (package / "SKILL.md").write_text("---\nname: test-skill\ndescription: 资料核查\nversion: 1.0.0\ndependencies: [missing-skill]\n---\n按真实来源回答。\n")
    monkeypatch.setattr(settings, "agent_skills_dir", str(root))
    monkeypatch.setattr(settings, "agent_skills_enabled", True)
    return root


def test_skill_catalog_scope_and_symlink(skill_root, tmp_path):
    registry = ext.SkillRegistry()
    assert registry.catalog()[0]["missing_dependencies"] == ["missing-skill"]
    assert "按真实来源" in registry.read("test-skill")["instructions"]
    assert registry.read("test-skill", ["test-skill"])["isError"]
    assert registry.read("../../.env")["isError"]
    outside = tmp_path / "outside"
    outside.mkdir()
    (outside / "SKILL.md").write_text("---\nname: stolen\ndescription: secret\n---\nprivate")
    (skill_root / "stolen").symlink_to(outside, target_is_directory=True)
    assert [s["id"] for s in registry.catalog()] == ["test-skill"]


def test_real_mcp_protocol_and_sanitized_failure(monkeypatch):
    monkeypatch.setattr(settings, "aliyun_mcp_enabled", True)
    monkeypatch.setattr(settings, "aliyun_mcp_url", "https://test.aliyuncs.com/mcp")
    monkeypatch.setattr(settings, "aliyun_mcp_api_key", "private-test-token")
    seen = []

    def handle(request):
        assert request.headers["authorization"] == "Bearer private-test-token"
        if request.method != "POST":
            return httpx.Response(405)
        body = json.loads(request.content)
        method = body["method"]
        seen.append(method)
        if "id" not in body:
            return httpx.Response(202)
        if method == "initialize":
            result = {"protocolVersion": body["params"]["protocolVersion"], "capabilities": {"tools": {}},
                      "serverInfo": {"name": "test", "version": "1"}}
        elif method == "tools/list":
            result = {"tools": [{"name": "search_tool", "description": "Search", "inputSchema": {
                "type": "object", "properties": {"query": {"type": "string"}}, "required": ["query"]}}]}
        else:
            result = {"content": [{"type": "text", "text": "actual public result"}], "isError": False}
        return httpx.Response(200, json={"jsonrpc": "2.0", "id": body["id"], "result": result})

    def factory(headers=None, timeout=None, auth=None):
        return httpx.AsyncClient(headers=headers, timeout=timeout, transport=httpx.MockTransport(handle))

    monkeypatch.setattr(ext, "_http_client", factory)
    mcp = ext.BailianMcp()
    assert not mcp.status()["connected"]
    assert seen == []
    assert mcp.verify()["connected"]
    assert mcp.status()["connected"]
    assert seen.count("tools/list") == 1
    assert mcp.call("search_tool", {"query": "公开信息"})["content"][0]["text"] == "actual public result"
    assert mcp.call("search_tool", {})["isError"]
    assert mcp.call("unknown", {})["isError"]
    # SDK 会在业务调用的新 session 中读取输出 schema；目录状态本身使用缓存。
    assert seen.count("tools/list") == 2
    assert "initialize" in seen and "tools/call" in seen

    async def fail(*args):
        raise RuntimeError("Authorization Bearer private-test-token")

    monkeypatch.setattr(mcp, "_request", fail)
    error = mcp.call("search_tool", {"query": "x"})
    assert error["isError"]
    assert "private-test-token" not in json.dumps(error)
    assert not mcp.status()["connected"]


def test_status_does_not_reconnect_and_explicit_verify_bypasses_failure_cache(monkeypatch):
    monkeypatch.setattr(settings, "aliyun_mcp_enabled", True)
    monkeypatch.setattr(settings, "aliyun_mcp_url", "https://test.aliyuncs.com/mcp")
    monkeypatch.setattr(settings, "aliyun_mcp_api_key", "private-test-token")
    mcp = ext.BailianMcp()
    requests = []
    failing = True

    async def request(*args):
        requests.append(True)
        if failing:
            raise ConnectionError("offline")
        return [{"name": "search_tool", "inputSchema": {"type": "object"}}]

    monkeypatch.setattr(mcp, "_read_request", request)
    assert not mcp.verify()["connected"]
    failing = False
    assert not mcp.status()["connected"]
    assert mcp.tools() == []
    assert len(requests) == 1
    assert mcp.verify()["connected"]
    mcp._expires = 0
    assert mcp.status()["connected"]
    assert len(requests) == 2
    monkeypatch.setattr(settings, "aliyun_mcp_api_key", "changed-test-token")
    assert not mcp.status()["connected"]
    assert len(requests) == 2


def test_bailian_verify_route_invokes_real_verification(monkeypatch):
    from fastapi import FastAPI
    from fastapi.testclient import TestClient
    from app.api.routes import router

    calls = []

    def verify():
        calls.append(True)
        return {"connected": True}

    monkeypatch.setattr(ext.bailian_mcp, "verify", verify)
    app = FastAPI()
    app.include_router(router)
    with TestClient(app) as client:
        response = client.post('/v1/connectors/aliyun_bailian_runtime/verify')
    assert response.status_code == 200
    assert response.json()["connected"]
    assert calls == [True]


@pytest.fixture
def graph_runtime(monkeypatch, skill_root):
    from app.agent import graph

    engine = create_engine("sqlite://")
    Base.metadata.create_all(engine)
    connection = sqlite3.connect(":memory:", check_same_thread=False)
    saver = SqliteSaver(connection)
    saver.setup()
    monkeypatch.setattr(graph, "get_checkpointer", lambda: (saver, "isolated-test"))
    monkeypatch.setattr(graph, "match_deterministic_action_turn", lambda **kw: None)
    monkeypatch.setattr(graph, "is_weather_query", lambda *a: False)
    monkeypatch.setattr(graph, "needs_realtime_web_search", lambda *a: False)
    spec = SimpleNamespace(model_id="test", display_name="test", provider_name="test")
    monkeypatch.setattr(graph, "build_candidate_specs", lambda **kw: [spec])
    monkeypatch.setattr(ext.bailian_mcp, "tools", lambda: [
        {"name": "search_tool", "description": "搜索工具", "inputSchema": {"type": "object"}},
        {"name": "call_tool", "description": "执行业务工具", "inputSchema": {"type": "object"}},
    ])
    monkeypatch.setattr(ext.bailian_mcp, "call", lambda name, args: {
        "content": [{"type": "text", "text": "WebSearch/bailian_web_search" if name == "search_tool" else "真实资料 ABC"}], "isError": False})
    with Session(engine) as db:
        profile = UserProfile(id="default_user")
        db.add(profile)
        db.commit()
        yield graph, db, spec
    connection.close()
    engine.dispose()


@pytest.mark.parametrize("stream", [False, True])
def test_skill_discovery_execution_loop_rest_and_sse(graph_runtime, monkeypatch, stream):
    graph, db, spec = graph_runtime
    rounds = []

    def model(**kwargs):
        messages = kwargs["messages"]
        rounds.append(messages.copy())
        tool_messages = [m for m in messages if m["role"] == "tool"]
        n = len(tool_messages)
        if n:
            assert tool_messages[-1]["tool_call_id"] == f"id-{n-1}"
        plan = [("read_skill", {"name": "test-skill"}),
                ("bailian_search_tool", {"query": "公开来源"}),
                ("bailian_call_tool", {"server_code": "WebSearch", "tool_name": "bailian_web_search", "params": {"query": "公开来源"}})]
        if n == 3:
            assert "真实资料 ABC" in tool_messages[-1]["content"]
            return {"spec": spec, "content": "根据真实资料 ABC 回答。", "tool_calls": []}
        name, args = plan[n]
        return {"spec": spec, "content": "", "tool_calls": [{"id": f"id-{n}", "name": name, "args": args}]}

    monkeypatch.setattr(graph, "complete_djh2_llm", model)
    req = ChatTurnRequest(session_id="loop", user_text="核查公开资料")
    if stream:
        events = list(graph.stream_samesoul_langgraph_turn(db, req))
        frames = [(line.splitlines()[0], json.loads(line.splitlines()[1][6:])) for line in events]
        result = next(body for event, body in frames if event == "event: done")
        assert sum(event == "event: tool" for event, _ in frames) == 3
        assert "".join(body["delta"] for event, body in frames if event == "event: token") == result["reply_text"]
    else:
        result = graph.run_samesoul_langgraph_turn(db, req).model_dump()
    assert result["reply_text"] == "根据真实资料 ABC 回答。"
    assert [log["tool_name"] for log in result["trace"]["tool_calls"]] == ["read_skill", "bailian_search_tool", "bailian_call_tool"]
    assert len(rounds) == 4


def test_scope_denial_and_round_budget(graph_runtime, monkeypatch):
    graph, db, spec = graph_runtime
    monkeypatch.setattr(settings, "agent_tool_max_rounds", 2)
    calls = []

    def model(**kwargs):
        calls.append(kwargs)
        if kwargs.get("tools") is None:
            return {"spec": spec, "content": "权限不足，没有修改。", "tool_calls": []}
        return {"spec": spec, "content": "", "tool_calls": [
            {"name": "update_memory_preference", "args": {"preferred_title": "changed"}, "id": f"call{len(calls)}"}]}

    monkeypatch.setattr(graph, "complete_djh2_llm", model)
    before = db.get(UserProfile, "default_user").preferred_title
    result = graph.run_samesoul_langgraph_turn(db, ChatTurnRequest(user_text="测试权限", is_side_chat=True))
    assert db.get(UserProfile, "default_user").preferred_title == before
    assert len(result.trace.tool_calls) == 2
    assert all("不在本轮授权范围" in log.result_summary for log in result.trace.tool_calls)
    assert len(calls) == 3 and calls[-1]["tools"] is None


def test_unopened_mcp_service_blocked():
    result = ext.execute_extension("bailian_call_tool", {"server_code": "MailSend", "tool_name": "send"})
    assert result["isError"] and "尚未开放" in result["error"]


def test_script_skill_request_does_not_trigger_video_render(graph_runtime, monkeypatch):
    graph, db, spec = graph_runtime
    monkeypatch.setattr(graph, "match_deterministic_action_turn", lambda **kw: {
        "planned_tool_calls": [{"name": "generate_video", "args": {"prompt": "误匹配"}}]})

    def unexpected_render(**kwargs):
        pytest.fail("脚本文案请求不应执行视频渲染")

    monkeypatch.setattr(graph, "execute_tool_with_scope_lock", unexpected_render)

    def model(**kwargs):
        if any(m["role"] == "tool" for m in kwargs["messages"]):
            return {"spec": spec, "content": "脚本文案", "tool_calls": []}
        return {"spec": spec, "content": "", "tool_calls": [{"name": "read_skill", "args": {"name": "test-skill"}, "id": "script-read"}]}

    monkeypatch.setattr(graph, "complete_djh2_llm", model)
    result = graph.run_samesoul_langgraph_turn(db, ChatTurnRequest(user_text="写短视频脚本，只写文案，不生成视频"))
    assert result.reply_text == "脚本文案"
    assert [log.tool_name for log in result.trace.tool_calls] == ["read_skill"]


@pytest.mark.parametrize("verified", [False, True])
def test_real_map_failure_never_falls_back_to_demo(graph_runtime, monkeypatch, verified):
    graph, db, spec = graph_runtime
    from app.services.amap_connector import amap_connector
    monkeypatch.setattr(settings, "aliyun_amap_enabled", True)
    monkeypatch.setattr(amap_connector, "tools", lambda: [{"type": "function", "function": {"name": "amap_search_places", "parameters": {"type": "object"}}}] if verified else [])
    monkeypatch.setattr(graph, "match_deterministic_action_turn", lambda **kw: {
        "planned_tool_calls": [{"name": "plan_multi_route_map", "args": {"destination": "上海"}}]})
    def model(**kwargs):
        tool = next(t for t in kwargs["tools"] if t["function"]["name"] == "plan_multi_route_map")
        assert tool['function']['parameters']['required'] == ['city', 'origin', 'plans']
        return {"spec": spec, "content": "需要真实地图结果。", "tool_calls": []}
    monkeypatch.setattr(graph, "complete_djh2_llm", model)
    result = graph.run_samesoul_langgraph_turn(db, ChatTurnRequest(user_text="规划上海步行路线"))
    assert result.reply_text == "需要真实地图结果。"
    assert result.rich_widget_type is None
    assert result.trace.tool_calls == []


@pytest.mark.parametrize('stream', [False, True])
def test_travel_map_is_delivered_in_rest_and_sse(graph_runtime, monkeypatch, stream):
    graph, db, spec = graph_runtime
    from app.services import travel_planner as travel
    from app.services.amap_connector import AmapConnector
    from app.models.entities import ChatMessageRecord
    from sqlalchemy import select
    monkeypatch.setattr(settings, 'aliyun_amap_enabled', True)
    monkeypatch.setattr(AmapConnector, 'configured', property(lambda _: True))
    def maps(name, args):
        if name == 'amap_search_places':
            return {'pois': [{'name': args['keywords'], 'location': '113.6,34.7' if args['keywords'] == '郑州市区' else '113.2,34.6'}]}
        return {'route': {'data': {'distance_meters': 50000, 'duration_seconds': 3600, 'polyline_simplified': '113.6,34.7;113.2,34.6'}}}
    monkeypatch.setattr(travel.amap_connector, 'call', maps)
    def model(**kwargs):
        if any(m['role'] == 'tool' for m in kwargs['messages']):
            content = json.loads(next(m['content'] for m in reversed(kwargs['messages']) if m['role'] == 'tool'))
            assert content['travel_result']['plan']['plans'][0]['legs'][0]['distance_meters'] == 50000
            return {'spec': spec, 'content': '以郑州市区为估算起点，上午游玩，下午返程，下面是路线卡片。', 'tool_calls': []}
        return {'spec': spec, 'content': '', 'tool_calls': [{'id': 'travel', 'name': 'plan_multi_route_map', 'args': {
            'city': '郑州', 'origin': '郑州市区', 'plans': [{'title': '山水一日游', 'stops': ['伏羲山', '郑州市区']}],
        }}]}
    monkeypatch.setattr(graph, 'complete_djh2_llm', model)
    request = ChatTurnRequest(session_id='travel-test', user_text='规划郑州周边一日游路线')
    if stream:
        frames = [json.loads(line.splitlines()[1][6:]) for line in graph.stream_samesoul_langgraph_turn(db, request) if line.startswith('event: done')]
        result = frames[0]
    else:
        result = graph.run_samesoul_langgraph_turn(db, request).model_dump()
    assert result['rich_widget_type'].startswith('travel_plan:')
    assert '估算起点' in result['reply_text']
    saved = db.scalars(select(ChatMessageRecord).where(ChatMessageRecord.session_id == 'travel-test', ChatMessageRecord.is_user.is_(False))).all()
    assert saved and saved[-1].rich_widget_type == result['rich_widget_type']


def test_feishu_request_uses_real_authorized_tool_not_local_schedule(graph_runtime, monkeypatch):
    graph, db, spec = graph_runtime
    from app.services.feishu_connector import feishu_connector
    monkeypatch.setattr(feishu_connector, 'status', lambda: {'connected': True})
    monkeypatch.setattr(feishu_connector, 'call', lambda name, args: {'isError': False, 'calendars': [{'calendar_id': 'cal.test', 'summary': '本人日历'}]})
    monkeypatch.setattr(graph, 'match_deterministic_action_turn', lambda **kw: {
        'planned_tool_calls': [{'name': 'create_scheduled_task', 'args': {'title': '演示任务', 'schedule': '每天9点'}}]})
    def model(**kwargs):
        if any(m['role'] == 'tool' for m in kwargs['messages']):
            return {'spec': spec, 'content': '已读到飞书本人日历。', 'tool_calls': []}
        return {'spec': spec, 'content': '', 'tool_calls': [{'id': 'calendar1', 'name': 'feishu_list_calendars', 'args': {}}]}
    monkeypatch.setattr(graph, 'complete_djh2_llm', model)
    result = graph.run_samesoul_langgraph_turn(db, ChatTurnRequest(user_text='查看我的飞书日历'))
    assert result.reply_text == '已读到飞书本人日历。'
    assert [log.tool_name for log in result.trace.tool_calls] == ['feishu_list_calendars']
    assert result.trace.tool_calls[0].scope_lock == '飞书 OAuth · 本人授权日历只读'


@pytest.mark.parametrize('stream', [False, True])
@pytest.mark.parametrize('available', [False, True])
def test_cloud_pc_chat_reports_submission_or_failure_from_real_tool(graph_runtime, monkeypatch, stream, available):
    from app.services.cloud_pc import cloud_pc
    graph, db, spec = graph_runtime
    def submit(**kwargs):
        if not available:
            raise RuntimeError('Linux 执行环境不可用')
        return {'task_id': 'pc_test', 'status': 'queued'}
    monkeypatch.setattr(cloud_pc, 'submit', submit)
    def model(**kwargs):
        if any(m['role'] == 'tool' for m in kwargs['messages']):
            # 模型错误地声称完成时，也必须使用执行器的真实状态。
            return {'spec': spec, 'content': '已经运行完成，24小时在线', 'tool_calls': []}
        return {'spec': spec, 'content': '', 'tool_calls': [{'id': 'pc-call', 'name': 'run_cloud_pc_task',
            'args': {'task_kind': 'snake_web_game', 'topic': 'game'}}]}
    monkeypatch.setattr(graph, 'complete_djh2_llm', model)
    req = ChatTurnRequest(session_id='pc-test', user_text='生成一个小游戏')
    if stream:
        events = list(graph.stream_samesoul_langgraph_turn(db, req))
        frames = [(line.splitlines()[0], json.loads(line.splitlines()[1][6:])) for line in events]
        result = next(body for event, body in frames if event == 'event: done')
        assert ''.join(body['delta'] for event, body in frames if event == 'event: token') == result['reply_text']
    else:
        result = graph.run_samesoul_langgraph_turn(db, req).model_dump()
    assert '已经运行完成' not in result['reply_text']
    if available:
        assert '已提交' in result['reply_text']
        assert result['rich_widget_type'] == 'cloud_pc_task:pc_test'
    else:
        assert '未执行' in result['reply_text']
        assert result['rich_widget_type'] is None
