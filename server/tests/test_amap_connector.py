import json

import pytest

from app.core.config import settings
from app.services import agent_extensions as ext
from app.services.amap_connector import AmapConnector, connector_statuses, mcp_business_payload


@pytest.fixture
def connector(monkeypatch):
    monkeypatch.setattr(settings, 'aliyun_mcp_enabled', True)
    monkeypatch.setattr(settings, 'aliyun_mcp_url', 'https://test.aliyuncs.com/mcp')
    monkeypatch.setattr(settings, 'aliyun_mcp_api_key', 'test-token')
    monkeypatch.setattr(settings, 'aliyun_amap_enabled', True)
    monkeypatch.setattr(settings, 'aliyun_mcp_allowed_servers', settings.aliyun_amap_server_code)
    return AmapConnector()


def response(payload):
    return {'isError': False, 'content': [{'type': 'text', 'text': json.dumps(payload)}]}


def test_configuration_is_not_business_authorization(connector):
    assert connector.configured
    assert not connector.status()['connected']
    assert connector.tools() == []


@pytest.mark.parametrize('raw', [
    {'isError': True}, response({'status': '0', 'info': 'INVALID_USER_KEY'}),
    response({'status': '1'}), response({'status': '1', 'data': []}),
    response({'status': '1', 'pois': [None]}), response({'status': '1', 'pois': []}),
    {'content': [{'type': 'text', 'text': 'not json'}]},
    {'content': [None, {'type': 'text'}]},
])
def test_failures_and_empty_verification_never_connect(connector, monkeypatch, raw):
    monkeypatch.setattr(ext.bailian_mcp, 'call', lambda *args: raw)
    assert not connector.verify()['connected']
    assert connector.tools() == []


def test_real_business_result_exposes_only_readonly_tools(connector, monkeypatch):
    seen = []
    def call(name, args):
        seen.append((name, args))
        return response({'status': '1', 'pois': [{'name': '东方明珠', 'location': '121.499718,31.239703'}]})
    monkeypatch.setattr(ext.bailian_mcp, 'call', call)
    result = connector.verify()
    assert result['connected'] and result['verified_at']
    assert seen[0][1]['tool_name'] == 'amap_poi_search'
    assert {t['function']['name'] for t in connector.tools()} == {'amap_search_places', 'amap_plan_route'}
    monkeypatch.setattr(settings, 'aliyun_amap_enabled', False)
    assert not connector.status()['connected']


def test_invalid_coordinates_never_call_remote(connector, monkeypatch):
    def unexpected(*args):
        raise AssertionError('invalid arguments reached remote')
    monkeypatch.setattr(ext.bailian_mcp, 'call', unexpected)
    for coordinate in ('Shanghai', '181,30', '120,91', '120,30;rm'):
        assert connector.call('amap_plan_route', {'origin': coordinate, 'destination': '121,31', 'travel_mode': 'walking'})['isError']


def test_no_route_is_no_result_not_authorization(connector, monkeypatch):
    monkeypatch.setattr(ext.bailian_mcp, 'call', lambda *args: response({'code': 0, 'data': None}))
    result = connector.call('amap_plan_route', {'origin': '121,31', 'destination': '121.1,31.1', 'travel_mode': 'walking'})
    assert result['route'] is None and not result['isError']
    assert not connector.status()['connected']


def test_transport_failure_revokes_connection_claim(connector, monkeypatch):
    connector.verified_at = 123
    monkeypatch.setattr(ext.bailian_mcp, 'call', lambda *args: {'isError': True})
    assert not connector.verify()['connected']


def test_unconfigured_oauth_providers_never_report_authorized():
    from app.api.routes import verify_connector
    for status in connector_statuses():
        if status['id'] == 'cld_amap':
            continue
        result = verify_connector(status['id'])
        assert not result['connected'] and result['status'] in ('setup_required', 'authorization_required')


@pytest.mark.parametrize('code', [0, '0'])
def test_route_accepts_real_provider_string_success_code(connector, monkeypatch, code):
    monkeypatch.setattr(ext.bailian_mcp, 'call', lambda *args: response({'code': code, 'data': {'distance_meters': 798, 'duration_seconds': 638}}))
    result = connector.call('amap_plan_route', {'origin': '121.499718,31.239703', 'destination': '121.501894,31.240777', 'travel_mode': 'walking'})
    assert not result['isError']
    assert result['route']['data']['distance_meters'] == 798
    assert connector.status()['connected']
