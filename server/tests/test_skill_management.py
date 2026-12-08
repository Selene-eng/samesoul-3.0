from concurrent.futures import ThreadPoolExecutor
import json

from fastapi import FastAPI
from fastapi.testclient import TestClient
import pytest

from app.api.skill_routes import router
from app.core.config import settings
from app.services import agent_extensions as ext
from app.services.skill_registry import SkillError, SkillRegistry


@pytest.fixture
def registry(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, 'agent_skills_dir', str(tmp_path / 'skills'))
    monkeypatch.setattr(settings, 'agent_skills_enabled', True)
    monkeypatch.setattr(ext.bailian_mcp, 'tools', lambda *a, **k: [])
    return SkillRegistry()


def create(registry, name='weekly-review'):
    return registry.create(name, '每周复盘', '当用户要求每周复盘时使用', '先整理已完成事项，再总结收获和下周计划。')


def test_created_skill_survives_new_registry_and_enters_runtime(registry):
    created = create(registry)
    assert created['skill']['authorized'] is True
    assert SkillRegistry().detail('weekly-review')['workflow'] == '先整理已完成事项，再总结收获和下周计划。'
    schemas, prompt = ext.extension_tools()
    read_schema = next(s['function'] for s in schemas if s['function']['name'] == 'read_skill')
    assert 'weekly-review' in read_schema['parameters']['properties']['name']['enum']
    assert 'weekly-review' in prompt
    assert '下周计划' in ext.execute_extension('read_skill', {'name': 'weekly-review'})['instructions']
    assert (registry.local / 'weekly-review' / 'SKILL.md').stat().st_mode & 0o777 == 0o600


def test_disable_persists_and_direct_read_cannot_bypass(registry):
    create(registry)
    registry.set_authorized('weekly-review', False)
    assert SkillRegistry().catalog()[0]['authorized'] is False
    assert SkillRegistry().read('weekly-review')['isError']
    assert ext.execute_extension('read_skill', {'name': 'weekly-review'}, [])['isError']
    assert not any(s['function']['name'] == 'read_skill' for s in ext.extension_tools()[0])
    registry.set_authorized('weekly-review', True)
    assert SkillRegistry().read('weekly-review', ['weekly-review'])['isError']
    assert not SkillRegistry().read('weekly-review').get('isError')


def test_import_markdown_dependencies_and_newlines(registry):
    doc = '\ufeff---\r\nname: paper-digest\r\ndescription: 精读用户提供的论文\r\ndependencies: [paper-search]\r\n---\r\n先检查原文，再列出结论。\r\n'
    detail = registry.import_markdown(doc)
    assert detail['skill']['missing_dependencies'] == ['paper-search']
    assert detail['skill']['source']['origin'] == 'user'
    assert detail['workflow'] == '先检查原文，再列出结论。'


@pytest.mark.parametrize('doc', [
    'not markdown',
    '---\nname: ../../escape\ndescription: bad\n---\nworkflow',
    '---\nname: valid\ndescription: [bad]\n---\nworkflow',
    '---\nname: valid\ndescription: ok\ndependencies: shell\n---\nworkflow',
    '---\nname: valid\ndescription: ok\n---\n ',
    '---\nname: valid\ndescription: ok\n---\n' + 'a' * 60000,
    '---\n!!python/object:object {}\n---\nworkflow',
])
def test_malformed_import_never_creates_a_package(registry, doc):
    with pytest.raises(SkillError):
        registry.import_markdown(doc)
    assert registry.catalog() == []


def test_duplicate_never_overwrites_existing_skill(registry):
    create(registry)
    with pytest.raises(SkillError, match='已存在'):
        create(registry)
    assert len(registry.catalog()) == 1
    assert registry.detail('weekly-review')['skill']['source']['title'] == '每周复盘'
    system = registry.root / 'system-skill'
    system.mkdir()
    (system / 'SKILL.md').write_text('---\nname: system-skill\ndescription: 内置技能\n---\n原始内容', encoding='utf-8')
    with pytest.raises(SkillError):
        create(registry, 'system-skill')
    assert '原始内容' in (system / 'SKILL.md').read_text()


def test_corrupt_preferences_fail_closed(registry):
    create(registry)
    (registry.local / 'preferences.json').write_text('{broken', encoding='utf-8')
    assert not registry.catalog()[0]['authorized']
    assert registry.catalog()[0]['state_error']
    assert registry.read('weekly-review')['isError']
    with pytest.raises(SkillError):
        registry.set_authorized('weekly-review', True)
    assert (registry.local / 'preferences.json').read_text() == '{broken'


def test_atomic_preferences_preserve_concurrent_updates(registry):
    create(registry, 'skill-one')
    create(registry, 'skill-two')
    with ThreadPoolExecutor(max_workers=2) as pool:
        list(pool.map(lambda name: SkillRegistry().set_authorized(name, False), ['skill-one', 'skill-two']))
    assert all(not s['authorized'] for s in SkillRegistry().catalog())
    assert json.loads((registry.local / 'preferences.json').read_text())['disabled'] == ['skill-one', 'skill-two']


def test_local_symlink_and_external_packages_are_rejected(registry, tmp_path):
    registry.root.mkdir()
    outside = tmp_path / 'outside'
    outside.mkdir()
    registry.local.symlink_to(outside, target_is_directory=True)
    with pytest.raises(SkillError):
        create(registry)
    assert list(outside.iterdir()) == []


def test_failed_save_does_not_leave_partial_skill(registry, monkeypatch):
    def fail(*args):
        raise OSError('disk full')
    monkeypatch.setattr(registry, '_write', fail)
    with pytest.raises(OSError):
        create(registry)
    assert registry.catalog() == []
    assert list(registry.local.iterdir()) == []


def test_management_api_persistence_errors_and_origin(registry):
    app = FastAPI()
    app.include_router(router)
    with TestClient(app) as client:
        payload = {'name': 'weekly-review', 'title': '每周复盘', 'description': '用户要求复盘时使用', 'instructions': '检查实际完成事项，不编造结果。'}
        assert client.post('/v1/skills', json=payload, headers={'origin': 'https://other.example'}).status_code == 403
        assert registry.catalog() == []
        assert client.post('/v1/skills', json=payload).status_code == 201
        assert client.post('/v1/skills', json=payload).status_code == 409
        assert client.post('/v1/skills/weekly-review/state', json={'authorized': False}).status_code == 200
        assert client.get('/v1/skills').json()['skills'][0]['authorized'] is False
        assert client.get('/v1/skills/weekly-review').json()['workflow'] == payload['instructions']
        assert client.post('/v1/skills/weekly-review/state', json={'authorized': 'false'}).status_code == 422
        assert client.post('/v1/skills/missing/state', json={'authorized': True}).status_code == 404
        assert client.post('/v1/skills/import', json={'markdown': 'bad'}).status_code == 422
        assert client.post('/v1/skills', json={**payload, 'name': '../escape'}).status_code == 422
