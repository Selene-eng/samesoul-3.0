import base64
import json
import os
import time
from fastapi import FastAPI
from fastapi.testclient import TestClient
import pytest
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from app.core.database import Base
from app.core.config import settings
from app.services import cloud_pc as service
from app.api.cloud_pc_routes import router

@pytest.fixture
def runner(tmp_path, monkeypatch):
    engine = create_engine(f'sqlite:///{tmp_path}/tasks.db', connect_args={'check_same_thread': False})
    Base.metadata.create_all(engine)
    monkeypatch.setattr(service, 'SessionLocal', sessionmaker(bind=engine, expire_on_commit=False))
    monkeypatch.setattr(settings, 'cloud_pc_store_dir', str(tmp_path / 'artifacts'))
    monkeypatch.setattr(settings, 'cloud_pc_enabled', True)
    monkeypatch.setattr(settings, 'cloud_pc_docker_host', '')
    executor = service.CloudPcService()
    monkeypatch.setattr('app.api.cloud_pc_routes.cloud_pc', executor)
    yield executor
    executor.pool.shutdown(wait=True)
    engine.dispose()

def wait_task(runner, task_id, timeout=20):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        task = runner.get(task_id)
        if task['status'] in service.TERMINAL:
            return task
        time.sleep(0.05)
    pytest.fail('task did not terminate')

def ready(runner, monkeypatch):
    monkeypatch.setattr(runner, 'status', lambda **_: {'connected': True})
    monkeypatch.setattr(runner, '_remove_container', lambda _: None)

def client_for_router():
    app = FastAPI()
    app.include_router(router)
    return TestClient(app)

def test_persisted_task_artifact_and_api(runner, monkeypatch):
    ready(runner, monkeypatch)
    monkeypatch.setattr(runner, '_run_container', lambda *_: {'stdout': 'done', 'artifacts': [
        {'name': 'result.csv', 'data': base64.b64encode(b'value\n42\n').decode()}]})
    task = runner.submit(task_kind='python_script', topic='compute', python_code='print(42)')
    assert task['status'] == 'queued'
    result = wait_task(runner, task['task_id'])
    assert result['status'] == 'succeeded' and result['execution_mode'] == 'local_linux'
    with client_for_router() as client:
        assert client.get('/v1/cloud-pc/tasks/' + task['task_id']).json()['stdout'] == 'done'
        response = client.get(f"/v1/cloud-pc/tasks/{task['task_id']}/artifacts/result.csv")
        assert response.content == b'value\n42\n'
        assert 'attachment' in response.headers['content-disposition']
        assert client.get(f"/v1/cloud-pc/tasks/{task['task_id']}/artifacts/missing.csv").status_code == 404
        assert client.post('/v1/cloud-pc/tasks', json={'task_kind': 'unknown', 'topic': 'test'}).status_code == 422
        assert client.get('/v1/cloud-pc/status', headers={'Origin': 'https://evil.example'}).status_code == 403
        assert client.get('/v1/cloud-pc/status', headers={'Host': 'evil.example'}).status_code == 403
    other = service.CloudPcService()
    assert other.get(task['task_id'])['artifacts'][0]['name'] == 'result.csv'
    other.pool.shutdown()

def test_disabled_or_failure_never_reports_success(runner, monkeypatch):
    monkeypatch.setattr(settings, 'cloud_pc_enabled', False)
    assert not runner.status()['connected']
    with pytest.raises(RuntimeError):
        runner.submit(task_kind='snake_web_game', topic='test')
    ready(runner, monkeypatch)
    def failure(*_):
        raise ValueError('Linux 程序执行失败')
    monkeypatch.setattr(runner, '_run_container', failure)
    task = runner.submit(task_kind='python_script', topic='invalid', python_code='bad code')
    result = wait_task(runner, task['task_id'])
    assert result['status'] == 'failed' and result['artifacts'] == []
    assert runner.artifact_path(task['task_id'], 'report.md') is None

@pytest.mark.parametrize('name', ['../secret.txt', '.env', '/tmp/x.txt', 'bad.exe'])
def test_artifact_escape_is_rejected(runner, name):
    with pytest.raises(ValueError):
        runner._save_artifacts('pc_test', {'artifacts': [{'name': name, 'data': base64.b64encode(b'x').decode()}]})

def test_cancel_during_preparation_does_not_start_container(runner, monkeypatch):
    import threading
    ready(runner, monkeypatch)
    entered, release = threading.Event(), threading.Event()
    def build(*_):
        entered.set()
        release.wait(5)
        return 'print(42)'
    monkeypatch.setattr(runner, '_build_code', build)
    executions = []
    monkeypatch.setattr(runner, '_run_container', lambda *args: executions.append(args))
    task = runner.submit(task_kind='snake_web_game', topic='test')
    assert entered.wait(3)
    assert runner.cancel(task['task_id'])['status'] == 'cancelled'
    release.set()
    runner.pool.shutdown(wait=True)
    assert not executions
    assert runner.get(task['task_id'])['status'] == 'cancelled'

def test_missing_sources_fails_without_preset_data(runner, monkeypatch):
    ready(runner, monkeypatch)
    monkeypatch.setattr(service, 'research_sources', lambda _: [])
    task = runner.submit(task_kind='gold_research_doc', topic='gold')
    assert wait_task(runner, task['task_id'])['status'] == 'failed'

def test_report_is_data_with_real_references_and_csv_guard(runner, monkeypatch):
    monkeypatch.setattr(service, 'research_sources', lambda _: [{'title': 'source', 'url': 'https://example.com/report', 'summary': 'verified'}])
    monkeypatch.setattr('app.services.djh2_model_router.complete_djh2_llm', lambda **_: {'content': json.dumps({
        'markdown': '# Research\nThis is a long enough document with verified information.',
        'rows': [['item', 'value'], ['test', '=IMPORTXML("evil")']]})})
    code = runner._build_code({'task_kind': 'comparison_table', 'topic': 'test'}, '')
    assert 'https://example.com/report' in code
    assert "startswith(('=', '+', '-', '@'))" in code
    assert 'exec(' not in code

def test_html_preview_is_sandboxed(runner, monkeypatch):
    ready(runner, monkeypatch)
    monkeypatch.setattr(runner, '_run_container', lambda *_: {'artifacts': [{'name': 'game.html', 'data': base64.b64encode(b'<script>alert(1)</script>').decode()}]})
    task = runner.submit(task_kind='snake_web_game', topic='test')
    wait_task(runner, task['task_id'])
    with client_for_router() as client:
        response = client.get(f"/v1/cloud-pc/tasks/{task['task_id']}/preview/game.html")
        assert response.status_code == 200
        policy = response.headers['content-security-policy']
        assert 'sandbox allow-scripts;' in policy and 'allow-same-origin' not in policy
        assert "connect-src 'none'" in policy

@pytest.mark.skipif(os.getenv('RUN_CLOUD_PC_DOCKER_TESTS') != '1', reason='requires Linux Docker')
def test_real_linux_isolation_timeout_and_cancel(runner, monkeypatch):
    assert runner.status(refresh=True)['connected']
    task = runner.submit(task_kind='python_script', topic='isolation proof', python_code='''
import json, os, platform
from pathlib import Path
assert platform.system() == 'Linux'
assert os.getuid() == 65534
assert not Path('/Users/samesoul').exists()
assert not Path('/var/run/docker.sock').exists()
assert not os.getenv('ARK_API_KEY')
try:
    Path('/etc/host-write-test').write_text('blocked')
    raise AssertionError('root filesystem writable')
except OSError:
    pass
assert not Path('/sys/class/net/eth0').exists()
Path('proof.json').write_text(json.dumps({'os': platform.system(), 'uid': os.getuid(), 'sum': sum(range(101))}))
print('Linux isolation verified')
''')
    result = wait_task(runner, task['task_id'], 30)
    assert result['status'] == 'succeeded', result
    assert json.loads(runner.artifact_path(task['task_id'], 'proof.json').read_text())['sum'] == 5050
    monkeypatch.setattr(settings, 'cloud_pc_timeout_seconds', 1)
    task = runner.submit(task_kind='python_script', topic='timeout', python_code='while True: pass')
    result = wait_task(runner, task['task_id'], 15)
    assert result['status'] == 'failed' and '超时' in result['error_message']
    monkeypatch.setattr(settings, 'cloud_pc_timeout_seconds', 25)
    task = runner.submit(task_kind='python_script', topic='cancel', python_code='import time; time.sleep(20)')
    time.sleep(0.7)
    assert runner.cancel(task['task_id'])['status'] == 'cancelled'
