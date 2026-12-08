import base64
import io
import wave
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, select
from sqlalchemy.orm import sessionmaker
from PIL import Image
from app.main import app
from app.core.database import Base, get_db
from app.core.config import settings
from app.models.entities import MemoryNoteRecord, UserProfile
from app.models.personal import PersonalSettings
from app.services import legacy_voice
from app.services.auto_memory_extractor import extract_and_persist_turn_memories
from app.services.memory_rag import load_active_preference_memory, retrieve_scope_locked_context
from app.services.personal_features import wake_match


def image_bytes(color='red'):
    buf = io.BytesIO()
    Image.new('RGB', (8, 8), color).save(buf, format='PNG')
    return buf.getvalue()


def wav_bytes():
    buf = io.BytesIO()
    with wave.open(buf, 'wb') as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(16000)
        wav.writeframes(b'\x01\x00' * 1600)
    return buf.getvalue()


@pytest.fixture
def personal(tmp_path, monkeypatch):
    engine = create_engine('sqlite:///' + str(tmp_path / 'test.db'), connect_args={'check_same_thread': False})
    sessions = sessionmaker(bind=engine, expire_on_commit=False)
    Base.metadata.create_all(engine)
    monkeypatch.setattr(settings, 'personal_asset_store_dir', str(tmp_path / 'private'))
    monkeypatch.setattr(settings, 'legacy_voice_base_url', '')
    monkeypatch.setattr(settings, 'legacy_voice_token', '')
    def database():
        with sessions() as db:
            yield db
    app.dependency_overrides[get_db] = database
    with sessions() as db:
        db.add(UserProfile(id='default_user', wiki_about='PRIVATE_PROFILE', preferred_title='测试用户'))
        db.add(MemoryNoteRecord(id='private_note', folder_id='test', folder_name='test', title='私人偏好', content='PRIVATE_SECRET 我对芒果过敏'))
        db.commit()
    with TestClient(app) as client:
        yield client, sessions
    app.dependency_overrides.pop(get_db, None)
    engine.dispose()


def upload(client, kind='photo', album_id=None, raw=None, request_id='request_0001'):
    body = {'request_id': request_id, 'kind': kind, 'album_id': album_id, 'title': '测试标题', 'file_name': '../file.png' if kind == 'photo' else 'audio.wav', 'content_base64': base64.b64encode(raw or (image_bytes() if kind == 'photo' else wav_bytes())).decode()}
    return client.post('/v1/personal/assets', json=body)


def test_settings_persist_and_block_memory_read_write(personal, monkeypatch):
    client, sessions = personal
    assert client.post('/v1/personal/settings', json={'memory_enabled': False}).status_code == 200
    assert client.get('/v1/personal/settings').json()['memory_enabled'] is False
    with sessions() as db:
        profile = db.get(UserProfile, 'default_user')
        assert load_active_preference_memory(db, profile, False) == []
        assert retrieve_scope_locked_context(db, '芒果过敏', [], profile=profile) == []
        assert extract_and_persist_turn_memories(db, user_text='我家养了一只金毛犬叫豆丁', use_cloud_llm=False) == []
    assert client.get('/v1/personal/memories').json()['total'] == 1  # Turning off is not deletion.
    client.post('/v1/personal/settings', json={'memory_enabled': True})
    with sessions() as db:
        profile = db.get(UserProfile, 'default_user')
        assert load_active_preference_memory(db, profile, True) == []
        assert retrieve_scope_locked_context(db, '芒果过敏', [], profile=profile, is_side_chat=True) == []


def test_pending_extraction_rechecks_consent(personal, monkeypatch):
    _, sessions = personal
    def model(**_):
        with sessions() as db:
            db.add(PersonalSettings(id='default_user', memory_enabled=False))
            db.commit()
        return {'content': '{"memories":[{"title":"宠物","content":"我家养了一只金毛犬叫豆丁"}]}'}
    monkeypatch.setattr('app.services.auto_memory_extractor.complete_djh2_llm', model)
    with sessions() as db:
        assert extract_and_persist_turn_memories(db, user_text='我家养了一只金毛犬叫豆丁') == []
        assert len(db.scalars(select(MemoryNoteRecord)).all()) == 1


def test_memory_pin_search_archive(personal):
    client, _ = personal
    assert client.get('/v1/personal/memories', params={'q': '芒果'}).json()['total'] == 1
    assert client.get('/v1/personal/memories', params={'q': '%'}).json()['total'] == 0
    assert client.post('/v1/personal/memories/private_note/pin', json={'pinned': True}).json()['pinned'] is True
    assert client.get('/v1/personal/memories').json()['items'][0]['pinned'] is True
    assert client.post('/v1/personal/memories/archive', json={'ids': ['private_note', 'private_note', 'missing']}).json()['archived'] == 1
    assert client.get('/v1/personal/memories').json()['total'] == 0
    assert client.post('/v1/personal/memories/private_note/pin', json={'pinned': True}).status_code == 404


def test_album_upload_retry_and_original_delete(personal):
    client, _ = personal
    album = client.post('/v1/personal/albums', json={'title': '周末旅行'}).json()
    raw = image_bytes()
    response = upload(client, album_id=album['id'], raw=raw)
    assert response.status_code == 200, response.text
    item = response.json()
    assert item['file_name'] == 'file.png'
    assert item['index_status'] == 'not_indexed'
    assert upload(client, album_id=album['id'], raw=raw).json()['id'] == item['id']
    assert upload(client, album_id=album['id'], raw=image_bytes('blue')).status_code == 409
    assert client.get('/v1/personal/albums').json()['items'][0]['photo_count'] == 1
    original = client.get(item['file_url'])
    assert original.content == raw
    assert original.headers['cache-control'] == 'no-store'
    assert client.post(f"/v1/personal/albums/{album['id']}/delete").json()['deleted_photos'] == 1
    assert client.get(item['file_url']).status_code == 404
    assert not list(settings_path().iterdir())


def settings_path():
    from pathlib import Path
    return Path(settings.personal_asset_store_dir)


def test_audio_save_edit_reopen_and_failed_asr_retains_original(personal):
    client, _ = personal
    response = upload(client, kind='recording')
    assert response.status_code == 200, response.text
    item = response.json()
    assert item['process_status'] == 'saved'
    assert client.post(f"/v1/personal/assets/{item['id']}/transcribe").status_code == 503
    assert client.get(item['file_url']).content == wav_bytes()
    assert client.post(f"/v1/personal/assets/{item['id']}/update", json={'transcript': '今天和妈妈一起吃饭', 'title': '家庭晚餐'}).status_code == 200
    result = client.get('/v1/personal/assets', params={'kind': 'recording', 'q': '妈妈'}).json()
    assert result['total'] == 1
    assert result['items'][0]['transcript_source'] == 'manual'
    assert client.get('/v1/personal/memories').json()['total'] == 1  # No unreviewed memory write.


def test_transcription_uses_provider_result_and_rejects_bad_result(personal, monkeypatch):
    client, _ = personal
    item = upload(client, kind='recording').json()
    monkeypatch.setattr(legacy_voice, 'request', lambda *a, **kw: {'text': '真实转写文本'})
    assert client.post(f"/v1/personal/assets/{item['id']}/transcribe").json()['transcript'] == '真实转写文本'
    monkeypatch.setattr(legacy_voice, 'request', lambda *a, **kw: {'text': {'error': 'bad'}})
    assert client.post(f"/v1/personal/assets/{item['id']}/transcribe").status_code == 502
    assert client.get('/v1/personal/assets', params={'kind': 'recording'}).json()['items'][0]['transcript'] == '真实转写文本'


@pytest.mark.parametrize('payload', [b'not an image', b'\x89PNG\r\n\x1a\n', b'<svg onload="alert(1)"></svg>'])
def test_invalid_photo_rejected(personal, payload):
    client, _ = personal
    album = client.post('/v1/personal/albums', json={'title': '相册'}).json()
    assert upload(client, album_id=album['id'], raw=payload).status_code == 422
    assert client.get('/v1/personal/assets', params={'kind': 'photo'}).json()['total'] == 0


def test_private_origin_host_and_raw_file_guard(personal):
    client, _ = personal
    item = upload(client, kind='recording').json()
    for path in ['/v1/personal/settings', item['file_url']]:
        assert client.get(path, headers={'Origin': 'https://attacker.example'}).status_code == 403
        assert client.get(path, headers={'Host': 'attacker.example'}).status_code == 403
    with TestClient(app, client=('198.51.100.1', 1234)) as remote:
        assert remote.get('/v1/personal/settings').status_code == 403


def test_wake_phrase_preserves_question_and_never_claims_hardware(personal):
    client, _ = personal
    body = {'transcript': 'Hi，Samesoul，今天吃什么？'}
    assert client.post('/v1/personal/wake/check', json=body).json()['matched'] is False
    client.post('/v1/personal/settings', json={'wake_enabled': True})
    result = client.post('/v1/personal/wake/check', json=body).json()
    assert result['matched'] is True and result['question'] == '今天吃什么？'
    assert result['hardware_listening'] is False
    assert wake_match('请说 Hi Samesoul', 'Hi Samesoul')['matched'] is False
    assert wake_match('hi samesoulish', 'Hi Samesoul')['matched'] is False
    assert client.post('/v1/personal/settings', json={'wake_word': '!!!'}).status_code == 422


def test_speaker_requires_consent_and_checks_actual_readiness(personal, monkeypatch):
    client, _ = personal
    assert client.get('/v1/personal/speaker/status').json()['ready'] is False
    sample = {'content_base64': base64.b64encode(wav_bytes()).decode(), 'name': '妈妈', 'relationship': '母亲'}
    assert client.post('/v1/personal/speaker/profiles', json=sample).status_code == 422
    monkeypatch.setattr(legacy_voice, 'configured', lambda: True)
    monkeypatch.setattr(legacy_voice, 'request', lambda *a, **kw: {'ready': False, 'calibrated': False})
    assert client.get('/v1/personal/speaker/status').json()['ready'] is False
    monkeypatch.setattr(legacy_voice, 'request', lambda *a, **kw: {'ready': True, 'calibrated': False})
    status = client.get('/v1/personal/speaker/status').json()
    assert status['ready'] is True and status['provider_status']['calibrated'] is False


def test_reviewed_recording_memory_is_idempotent_and_deleted_with_source(personal):
    client, sessions = personal
    item = upload(client, kind='recording').json()
    path = f"/v1/personal/assets/{item['id']}"
    assert client.post(path + '/remember', json={'confirmed': True, 'content': '我喜欢去海边'}).status_code == 422
    client.post(path + '/update', json={'transcript': '我喜欢去海边'})
    assert client.post(path + '/remember', json={'confirmed': False, 'content': '我喜欢去海边'}).status_code == 422
    client.post('/v1/personal/settings', json={'memory_enabled': False})
    assert client.post(path + '/remember', json={'confirmed': True, 'content': '我喜欢去海边'}).status_code == 409
    client.post('/v1/personal/settings', json={'memory_enabled': True})
    saved = client.post(path + '/remember', json={'confirmed': True, 'content': '我喜欢去海边'}).json()
    again = client.post(path + '/remember', json={'confirmed': True, 'content': '我喜欢去山里'}).json()
    assert saved['memory_note_id'] == again['memory_note_id']
    note_id = saved['memory_note_id']
    with sessions() as db:
        assert db.get(MemoryNoteRecord, note_id).content == '我喜欢去山里'
    assert client.post(path + '/delete').status_code == 200
    with sessions() as db:
        assert db.get(MemoryNoteRecord, note_id).tense == '过去'
    assert client.get(item['file_url']).status_code == 404


def test_agent_trace_honors_memory_and_history_settings(personal):
    from app.models.entities import ChatMessageRecord
    client, sessions = personal
    with sessions() as db:
        db.add(ChatMessageRecord(session_id='test_privacy', is_user=True, text='PRIVATE_HISTORY'))
        db.commit()
    client.post('/v1/personal/settings', json={'memory_enabled': False})
    response = client.post('/v1/chat/turn', json={'session_id': 'test_privacy', 'user_text': '你好'})
    assert response.status_code == 200, response.text
    trace = response.json()['trace']
    assert trace['active_preference_memory'] == []
    assert trace['recalled_context_items'] == []
    assert trace['history_turn_count'] == 0
    assert 'PRIVATE_PROFILE' not in trace['assembled_payload_preview']
    assert 'PRIVATE_HISTORY' not in trace['assembled_payload_preview']


def test_empty_memory_never_fabricates_health_or_active_spaces(personal):
    _, sessions = personal
    with sessions() as db:
        db.delete(db.get(MemoryNoteRecord, 'private_note'))
        db.commit()
        assert retrieve_scope_locked_context(db, '我的睡眠和健康如何', [], profile=db.get(UserProfile, 'default_user')) == []


def test_voice_bridge_keeps_credentials_server_side_and_rejects_expired_auth(personal, monkeypatch):
    import httpx
    from fastapi import HTTPException
    monkeypatch.setattr(settings, 'legacy_voice_base_url', 'http://127.0.0.1:8088')
    monkeypatch.setattr(settings, 'legacy_voice_token', 'test-only-token')
    real_client = httpx.Client
    seen = []
    def handle(request):
        seen.append(request)
        return httpx.Response(200, json={'code': 200, 'data': {'ready': True, 'calibrated': False}})
    monkeypatch.setattr(legacy_voice.httpx, 'Client', lambda **kw: real_client(transport=httpx.MockTransport(handle), **kw))
    assert legacy_voice.request('GET', '/api/voice/speaker/status')['ready'] is True
    assert seen[0].headers['Authorization'] == 'Bearer test-only-token'
    assert seen[0].url.path == '/api/voice/speaker/status'
    def expired(request):
        return httpx.Response(200, json={'code': 401, 'msg': 'secret internal error'})
    monkeypatch.setattr(legacy_voice.httpx, 'Client', lambda **kw: real_client(transport=httpx.MockTransport(expired), **kw))
    with pytest.raises(HTTPException) as error:
        legacy_voice.request('GET', '/api/voice/speaker/profiles')
    assert error.value.status_code == 401
    assert 'secret' not in error.value.detail


def test_speaker_rename_and_replace_require_correct_provider_contract(personal, monkeypatch):
    client, _ = personal
    calls = []
    def provider(method, path, **kwargs):
        calls.append((method, path, kwargs))
        return {'id': 'profile1', 'name': '母亲', 'relationship': '妈妈'}
    monkeypatch.setattr(legacy_voice, 'request', provider)
    assert client.post('/v1/personal/speaker/profiles/profile1/rename', json={'name': '母亲'}).status_code == 200
    assert calls[-1] == ('PUT', '/api/voice/speaker/profiles/profile1/name', {'json': {'name': '母亲'}})
    sample = {'content_base64': base64.b64encode(wav_bytes()).decode()}
    assert client.post('/v1/personal/speaker/profiles/profile1/sample', json=sample).status_code == 422
    assert len(calls) == 1
    sample['consent'] = True
    assert client.post('/v1/personal/speaker/profiles/profile1/sample', json=sample).status_code == 200
    assert calls[-1][1] == '/api/voice/speaker/profiles/profile1/sample'
    assert calls[-1][2]['data']['consent'] == 'true'


def test_photo_timeline_dates_categories_and_pagination(personal):
    client, _ = personal
    album = client.post('/v1/personal/albums', json={'title': '旅行'}).json()
    items = [upload(client, album_id=album['id'], request_id=f'timeline_{i:04}').json() for i in range(3)]
    for item, day, category in zip(items, ['2026-01-02', '2026-01-03', '2026-01-03'], ['旅行', '旅行', '家人']):
        result = client.post(f"/v1/personal/assets/{item['id']}/update", json={'occurred_on': day, 'category': category})
        assert result.status_code == 200, result.text
        assert result.json()['date_source'] == 'manual'
    client.post(f"/v1/personal/assets/{items[0]['id']}/update", json={'pinned': True})
    query = {'kind': 'photo', 'sort': 'timeline', 'limit': 2, 'date_from': '2026-01-02', 'date_to': '2026-01-03'}
    first = client.get('/v1/personal/assets', params=query).json()
    assert first['total'] == 3 and first['has_more'] is True and first['next_offset'] == 2
    assert [item['timeline_date'] for item in first['items']] == ['2026-01-03', '2026-01-03']
    second = client.get('/v1/personal/assets', params={**query, 'offset': first['next_offset']}).json()
    assert second['items'][0]['id'] == items[0]['id']  # Pinned does not break chronological grouping.
    assert second['has_more'] is False and second['next_offset'] is None
    assert {item['id'] for item in first['items']}.isdisjoint({item['id'] for item in second['items']})
    filtered = client.get('/v1/personal/assets', params={**query, 'category': '家人'}).json()
    assert filtered['total'] == 1
    assert {entry['name']: entry['count'] for entry in filtered['categories']} == {'旅行': 2, '家人': 1}
    assert client.get('/v1/personal/assets', params={'kind': 'photo', 'sort': 'recent'}).json()['items'][0]['id'] == items[0]['id']


def test_existing_photo_without_details_and_cleared_date_remain_visible(personal):
    from app.models.personal import PersonalPhotoDetails
    client, sessions = personal
    album = client.post('/v1/personal/albums', json={'title': '旧照片'}).json()
    item = upload(client, album_id=album['id']).json()
    with sessions() as db:
        db.delete(db.get(PersonalPhotoDetails, item['id']))
        db.commit()
    existing = client.get('/v1/personal/assets', params={'kind': 'photo', 'category': '未分类'}).json()['items'][0]
    assert existing['date_source'] == 'uploaded'
    assert existing['timeline_date'] == existing['created_at'][:10]
    assert existing['created_at'].endswith('+00:00')
    path = f"/v1/personal/assets/{item['id']}/update"
    assert client.post(path, json={'occurred_on': '2020-02-29'}).json()['timeline_date'] == '2020-02-29'
    cleared = client.post(path, json={'occurred_on': None}).json()
    assert cleared['date_source'] == 'uploaded' and cleared['occurred_on'] is None
    assert cleared['timeline_date'] == existing['timeline_date']


def test_batch_organize_is_atomic_and_survives_reopening(personal):
    from app.models.personal import PersonalAsset, PersonalPhotoDetails
    client, sessions = personal
    source = client.post('/v1/personal/albums', json={'title': '原相册'}).json()
    target = client.post('/v1/personal/albums', json={'title': '新相册'}).json()
    photos = [upload(client, album_id=source['id'], request_id=f'organize_{i:04}').json() for i in range(2)]
    ids = [item['id'] for item in photos]
    action = '/v1/personal/assets/organize'
    assert client.post(action, json={'ids': [*ids, 'missing'], 'category': '旅行'}).status_code == 404
    assert client.get('/v1/personal/assets', params={'kind': 'photo', 'category': '旅行'}).json()['total'] == 0
    assert client.post(action, json={'ids': ids, 'album_id': 'missing', 'category': '旅行'}).status_code == 404
    recording = upload(client, kind='recording', request_id='organize_audio').json()
    assert client.post(action, json={'ids': [*ids, recording['id']], 'category': '旅行'}).status_code == 422
    assert client.post(action, json={'ids': [*ids, ids[0]], 'album_id': target['id'], 'category': '旅行'}).json()['updated'] == 2
    with sessions() as db:
        assert all(db.get(PersonalAsset, item_id).album_id == target['id'] for item_id in ids)
        assert all(db.get(PersonalPhotoDetails, item_id).category == '旅行' for item_id in ids)
    counts = {album['id']: album['photo_count'] for album in client.get('/v1/personal/albums').json()['items']}
    assert counts[source['id']] == 0 and counts[target['id']] == 2
    assert client.post(f"/v1/personal/albums/{source['id']}/delete").status_code == 200
    assert client.get(photos[0]['file_url']).status_code == 200  # Moving retains original bytes.
    assert client.post(f"/v1/personal/albums/{target['id']}/delete").status_code == 200
    with sessions() as db:
        assert all(db.get(PersonalPhotoDetails, item_id) is None for item_id in ids)


@pytest.mark.parametrize('params', [
    {'date_from': '2026-02-30'},
    {'date_from': '2026-12-08', 'date_to': '2026-01-01'},
    {'sort': 'unknown'},
    {'limit': 101},
])
def test_photo_invalid_filters_rejected(personal, params):
    client, _ = personal
    assert client.get('/v1/personal/assets', params={'kind': 'photo', **params}).status_code == 422


def test_photo_metadata_validation_and_recording_boundary(personal):
    client, _ = personal
    item = upload(client, kind='recording').json()
    assert client.post(f"/v1/personal/assets/{item['id']}/update", json={'category': '家人'}).status_code == 422
    assert client.get('/v1/personal/assets', params={'kind': 'recording', 'category': '家人'}).status_code == 422
    album = client.post('/v1/personal/albums', json={'title': '相册'}).json()
    photo = upload(client, album_id=album['id'], request_id='metadata_photo').json()
    path = f"/v1/personal/assets/{photo['id']}/update"
    for body in [{'occurred_on': '2025-02-29'}, {'category': ''}, {'category': None}, {'album_id': None}, {'album_id': 'missing'}]:
        assert client.post(path, json=body).status_code in {404, 422}
    assert client.post('/v1/personal/assets/organize', json={'ids': [photo['id']]}).status_code == 422
    assert client.post('/v1/personal/assets/organize', json={'ids': [photo['id']] * 101, 'category': '家人'}).status_code == 422


def test_reviewed_photo_memory_updates_and_album_delete_archives_source(personal):
    from app.models.personal import PersonalPhotoDetails
    client, sessions = personal
    album = client.post('/v1/personal/albums', json={'title': '生日'}).json()
    photo = upload(client, album_id=album['id']).json()
    path = f"/v1/personal/assets/{photo['id']}"
    assert client.post(path + '/remember', json={'confirmed': True, 'content': '妈妈的生日'}).status_code == 422
    client.post(path + '/update', json={'note': '2026年陪妈妈在海边过生日'})
    assert client.post(path + '/remember', json={'confirmed': False, 'content': '妈妈的生日'}).status_code == 422
    client.post('/v1/personal/settings', json={'memory_enabled': False})
    assert client.post(path + '/remember', json={'confirmed': True, 'content': '妈妈的生日'}).status_code == 409
    client.post('/v1/personal/settings', json={'memory_enabled': True})
    saved = client.post(path + '/remember', json={'confirmed': True, 'content': '陪妈妈在海边过生日'}).json()
    again = client.post(path + '/remember', json={'confirmed': True, 'content': '陪妈妈在山里过生日'}).json()
    assert saved['memory_note_id'] == again['memory_note_id']
    with sessions() as db:
        note = db.get(MemoryNoteRecord, saved['memory_note_id'])
        assert note.content == '陪妈妈在山里过生日'
        assert note.origin_hint == '记忆相册:' + photo['id'] and note.folder_name == '记忆相册'
    assert client.post(f"/v1/personal/albums/{album['id']}/delete").status_code == 200
    with sessions() as db:
        assert db.get(MemoryNoteRecord, saved['memory_note_id']).tense == '过去'
        assert db.get(PersonalPhotoDetails, photo['id']) is None


def test_remember_rechecks_switch_after_embedding(personal, monkeypatch):
    client, sessions = personal
    item = upload(client, kind='recording').json()
    path = f"/v1/personal/assets/{item['id']}"
    client.post(path + '/update', json={'transcript': '喜欢海边'})
    def embedding(_):
        with sessions() as db:
            db.add(PersonalSettings(id='default_user', memory_enabled=False))
            db.commit()
        return [[0.1]]
    monkeypatch.setattr('app.services.memory_rag.compute_embeddings_batch', embedding)
    assert client.post(path + '/remember', json={'confirmed': True, 'content': '喜欢海边'}).status_code == 409
    with sessions() as db:
        assert len(db.scalars(select(MemoryNoteRecord)).all()) == 1
