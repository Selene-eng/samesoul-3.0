import base64
import json

import pytest

from app.services import travel_planner as service
from app.services.amap_connector import AmapConnector


@pytest.fixture
def maps(monkeypatch):
    monkeypatch.setattr(AmapConnector, 'configured', property(lambda _: True))
    calls = []
    pois = {
        '上海人民广场': ('121.475,31.229', '人民大道'),
        '朱家角古镇': ('121.054,31.112', '青浦区'),
        '上海植物园': ('121.443,31.144', '徐汇区'),
    }
    def call(name, args):
        calls.append((name, args))
        if name == 'amap_search_places':
            data = pois.get(args['keywords'])
            return {'isError': False, 'pois': [{'name': args['keywords'], 'location': data[0], 'address': data[1]}] if data else []}
        return {'isError': False, 'route': {'code': '0', 'data': {
            'distance_meters': 30000, 'duration_seconds': 2400,
            'polyline_simplified': f"{args['origin']};121.3,31.2;{args['destination']}",
        }}}
    monkeypatch.setattr(service.amap_connector, 'call', call)
    return calls, call


def args():
    return {'city': '上海', 'origin': '上海人民广场', 'travel_mode': 'driving', 'plans': [
        {'title': '古镇慢游', 'stops': ['朱家角古镇', '上海人民广场']},
        {'title': '园林休闲', 'stops': ['上海植物园', '上海人民广场']},
    ]}


def test_two_real_options_return_geometry_and_roundtrip_metrics(maps):
    calls, _ = maps
    result = service.build_travel_plan(args())
    assert not result['isError']
    assert len([c for c in calls if c[0] == 'amap_search_places']) == 3
    plan = result['plan']
    assert len(plan['plans']) == 2
    assert plan['plans'][0]['stops'][1]['name'] == '朱家角古镇'
    assert plan['plans'][0]['distance_meters'] == 60000
    assert plan['plans'][0]['duration_seconds'] == 4800
    assert plan['plans'][0]['legs'][0]['polyline'][0] == [121.475, 31.229]
    assert plan['plans'][0]['stops'][0]['opening_hours'] == ''
    assert plan['plans'][0]['stops'][1]['rating'] == ''
    encoded = service.travel_descriptor(plan).split(':', 1)[1]
    assert json.loads(base64.urlsafe_b64decode(encoded)) == plan


@pytest.mark.parametrize('invalid', [{}, {'destination': '深圳'}, {**args(), 'origin': ''},
                                       {**args(), 'plans': []}, {**args(), 'travel_mode': 'teleport'}])
def test_incomplete_input_never_defaults_to_zhengzhou(maps, invalid):
    calls, _ = maps
    assert service.build_travel_plan(invalid)['isError']
    assert not calls


def test_failed_place_never_draws_fake_route(maps):
    request = args()
    request['origin'] = '不存在的起点'
    result = service.build_travel_plan(request)
    assert result['isError'] and 'plan' not in result
    assert not any(c[0] == 'amap_plan_route' for c in maps[0])


def test_origin_is_not_duplicated_but_return_leg_is_preserved(maps):
    request = args()
    request['plans'] = [{'title': '古镇一日游', 'stops': ['上海人民广场', '朱家角古镇', '上海人民广场']}]
    option = service.build_travel_plan(request)['plan']['plans'][0]
    assert [p['name'] for p in option['stops']] == ['上海人民广场', '朱家角古镇', '上海人民广场']
    assert len(option['legs']) == 2
    assert len([call for call in maps[0] if call[0] == 'amap_plan_route']) == 2


def test_partial_plan_omits_unverified_destinations(maps):
    request = args()
    request['plans'][0]['stops'] = ['不存在的景点']
    result = service.build_travel_plan(request)
    assert not result['isError']
    assert len(result['plan']['plans']) == 1
    assert result['plan']['unresolved_places'] == ['不存在的景点']


@pytest.mark.parametrize('failure', [{'isError': True}, {'isError': False, 'route': None}])
def test_route_failure_keeps_pois_but_no_fake_distance_or_polyline(maps, monkeypatch, failure):
    _, original = maps
    monkeypatch.setattr(service.amap_connector, 'call', lambda name, params: original(name, params) if name == 'amap_search_places' else failure)
    result = service.build_travel_plan(args())
    assert not result['isError']
    for plan in result['plan']['plans']:
        assert plan['status'] == 'partial'
        assert plan['distance_meters'] is None and plan['duration_seconds'] is None
        assert all(leg['polyline'] == [] for leg in plan['legs'])


def test_raw_amap_path_and_invalid_metrics_are_handled(maps, monkeypatch):
    _, original = maps
    monkeypatch.setattr(service.amap_connector, 'call', lambda name, params: original(name, params) if name == 'amap_search_places' else
        {'route': {'route': {'paths': [{'distance': 'NaN', 'duration': '-1', 'steps': [{'polyline': '121.1,31.1;not-a-point;121.2,31.2'}]}]}}})
    result = service.build_travel_plan(args())['plan']['plans'][0]
    assert result['distance_meters'] is None and result['duration_seconds'] is None
    assert result['legs'][0]['polyline'] == [[121.1, 31.1], [121.2, 31.2]]


def test_disabled_service_never_claims_a_map(monkeypatch):
    monkeypatch.setattr(AmapConnector, 'configured', property(lambda _: False))
    result = service.build_travel_plan(args())
    assert result['isError'] and 'plan' not in result
