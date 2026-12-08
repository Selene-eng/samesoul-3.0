import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:samesoul_3_0/core/models/travel_plan.dart';
import 'package:samesoul_3_0/core/state/app_state.dart';
import 'package:samesoul_3_0/features/chat/travel_plan_card.dart';

Map<String, dynamic> fixture() => {
  'version': 1,
  'city': '上海',
  'source': '高德地图 / 百炼',
  'travel_mode': 'driving',
  'checked_at': '2026-12-04T09:30:00Z',
  'unresolved_places': <String>[],
  'plans': [
    for (final name in ['古镇慢游', '园林休闲'])
      <String, dynamic>{
        'title': name,
        'description': '适合周末放松的建议路线',
        'distance_meters': 35000,
        'duration_seconds': 3800,
        'stops': [
          {
            'name': '上海人民广场',
            'location': [121.475, 31.229],
            'address': '人民大道',
          },
          {
            'name': name == '古镇慢游' ? '朱家角古镇' : '上海植物园',
            'location': [121.054, 31.112],
            'address': '景区入口',
          },
        ],
        'legs': [
          {
            'status': 'verified',
            'distance_meters': 35000,
            'duration_seconds': 3800,
            'polyline': [
              [121.475, 31.229],
              [121.3, 31.2],
              [121.054, 31.112],
            ],
          },
        ],
      },
  ],
};

String descriptor(Map<String, dynamic> data) =>
    'travel_plan:${base64Url.encode(utf8.encode(jsonEncode(data)))}';

Widget host(TravelPlan plan, SamesoulAppState state) => SamesoulScope(
  notifier: state,
  child: MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: TravelPlanCard(plan: plan, loadMapTiles: false),
      ),
    ),
  ),
);

void main() {
  test(
    'descriptor restores complete dynamic itinerary and official navigation',
    () {
      final plan = TravelPlan.fromDescriptor(descriptor(fixture()))!;
      expect(plan.options.length, 2);
      expect(plan.options[1].stops.last.name, '上海植物园');
      expect(plan.options[0].distanceLabel, '35.0 公里');
      expect(plan.options[0].durationLabel, '约 1 小时 4 分钟');
      final uri = plan.options[0].navigationUri(1, plan.travelMode);
      expect(uri.host, 'uri.amap.com');
      expect(uri.queryParameters['coordinate'], 'gaode');
      expect(uri.queryParameters['to'], '121.054,31.112,朱家角古镇');
      expect(uri.queryParameters['mode'], 'car');
    },
  );

  test('malformed or missing geometry never creates a fake plan', () {
    expect(TravelPlan.fromDescriptor('travel_plan:not-json'), isNull);
    expect(TravelPlan.fromDescriptor('doubao_route_map:shanghai'), isNull);
    final data = fixture();
    data['plans'][0]['stops'][0]['location'] = [999, 31];
    expect(TravelPlan.fromDescriptor(descriptor(data)), isNull);
    data['plans'] = [];
    expect(TravelPlan.fromDescriptor(descriptor(data)), isNull);
  });

  test(
    'GCJ coordinates align with WGS map, overseas coordinates stay unchanged',
    () {
      final p = gcj02ToWgs84(121.475, 31.229);
      expect(p.longitude, closeTo(121.4705, 0.0003));
      expect(p.latitude, closeTo(31.2309, 0.0003));
      final london = gcj02ToWgs84(-0.1278, 51.5074);
      expect(london.longitude, -0.1278);
      expect(london.latitude, 51.5074);
      expect(() => gcj02ToWgs84(double.nan, 31), throwsFormatException);
    },
  );

  testWidgets('switch option and continue dining with selected itinerary', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = SamesoulAppState(autoSync: false);
    addTearDown(state.dispose);
    await tester.pumpWidget(host(TravelPlan(fixture()), state));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '园林休闲'));
    await tester.pumpAndSettle();
    expect(find.text('朱家角古镇'), findsNothing);
    expect(find.text('上海植物园'), findsOneWidget);
    // 聊天页面通知刷新时会重新解析同一描述符，不能把已选路线重置到总览。
    await tester.pumpWidget(host(TravelPlan(fixture()), state));
    await tester.pumpAndSettle();
    expect(find.text('朱家角古镇'), findsNothing);
    expect(find.text('上海植物园'), findsOneWidget);
    expect(find.textContaining('¥'), findsNothing);
    await tester.ensureVisible(find.text('找沿途餐厅'));
    await tester.tap(find.text('找沿途餐厅'));
    await tester.pump();
    expect(state.pendingChatQuote!.displayTitle, '园林休闲');
    expect(state.pendingChatQuote!.fullContext, contains('上海植物园'));
    expect(state.pendingChatQuote!.fullContext, isNot(contains('朱家角古镇')));
    expect(state.pendingInputDraft, contains('人数、时间和忌口'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing route stays explicit without fake totals', (
    tester,
  ) async {
    final state = SamesoulAppState(autoSync: false);
    addTearDown(state.dispose);
    final data = fixture();
    data['plans'] = [data['plans'][0]];
    data['plans'][0]['distance_meters'] = null;
    data['plans'][0]['duration_seconds'] = null;
    data['plans'][0]['legs'] = [
      {'status': 'unavailable', 'polyline': []},
    ];
    await tester.pumpWidget(host(TravelPlan(data), state));
    await tester.pumpAndSettle();
    expect(find.text('此段路线暂未查到'), findsOneWidget);
    expect(find.textContaining('距离待核实'), findsOneWidget);
    expect(find.textContaining('35.0'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('offline flow never claims maps or a restaurant reservation', () async {
    final state = SamesoulAppState(autoSync: false)
      ..backendEnabled = false
      ..llmApiKey = '';
    addTearDown(state.dispose);
    state.chatMessages.clear();
    await state.sendChatMessage('规划深圳周边一日游路线');
    expect(state.chatMessages.last.text, contains('无法查询真实地点和路线'));
    expect(state.chatMessages.last.richWidgetType, isNull);
    final approvals = state.approvals.length;
    await state.sendChatMessage('帮我订个餐');
    expect(state.chatMessages.last.text, contains('未接通订座'));
    expect(state.approvals.length, approvals);
  });
}
