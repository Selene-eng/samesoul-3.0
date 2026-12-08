import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/models/travel_plan.dart';
import '../../core/state/app_state.dart';
import '../../shared/widgets/samesoul_widgets.dart';

class TravelPlanCard extends StatefulWidget {
  const TravelPlanCard({
    super.key,
    required this.plan,
    this.loadMapTiles = true,
  });
  final TravelPlan plan;
  final bool loadMapTiles;
  @override
  State<TravelPlanCard> createState() => _TravelPlanCardState();
}

class _TravelPlanCardState extends State<TravelPlanCard> {
  int _selected = 0;
  bool _tileFailed = false;
  @override
  void didUpdateWidget(covariant TravelPlanCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.plan.identity != widget.plan.identity) {
      _selected = 0;
      _tileFailed = false;
    }
  }

  static const _colors = [
    Color(0xFF168AF8),
    Color(0xFF20A578),
    Color(0xFF9770DF),
  ];

  Future<void> _open(Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      /* 保留行程卡片并提示重试 */
    }
    if (mounted) showSamesoulToast(context, '地图暂时打不开，请稍后重试');
  }

  void _continuePlan(TravelOption option, {bool restaurant = false}) {
    final plan = widget.plan;
    SamesoulScope.of(context).prepareQuoteChatDraft(
      emoji: restaurant ? '🍽️' : '🗺️',
      displayTitle: option.title,
      fullContext:
          '已选行程：${option.title}。出发城市：${plan.city}；${plan.modeLabel}；'
          '地点顺序：${option.stops.map((s) => '${s.name}（${s.longitude},${s.latitude}）').join(' → ')}。'
          '路段估算：${option.distanceLabel}，${option.durationLabel}，不含游玩停留。',
      draftPrompt: restaurant
          ? '按这条行程帮我找适合午餐的餐厅，先确认人数、时间和忌口。'
          : '按这套方案细化上午、中午、下午的安排和返程。',
    );
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final visible = _selected == 0
        ? plan.options
        : [plan.options[_selected - 1]];
    final points = [
      for (final option in visible) ...[
        ...option.stops.map((s) => s.mapPoint),
        ...option.legs.expand((l) => l.points),
      ],
    ];
    return Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE4EAF1)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: Row(
              children: [
                const Icon(
                  Icons.map_outlined,
                  color: Color(0xFF168AF8),
                  size: 22,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '${plan.city} · ${plan.modeLabel}行程',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${plan.options.length} 套方案',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                for (var i = 0; i <= plan.options.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: ChoiceChip(
                      label: Text(i == 0 ? '总览' : plan.options[i - 1].title),
                      selected: _selected == i,
                      onSelected: (_) => setState(() => _selected = i),
                      showCheckmark: false,
                      selectedColor: const Color(0xFFE6F2FF),
                      labelStyle: TextStyle(
                        color: _selected == i
                            ? const Color(0xFF1269C7)
                            : Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 265,
            child: Stack(
              children: [
                FlutterMap(
                  key: ValueKey((plan.identity, _selected)),
                  options: MapOptions(
                    initialCameraFit: CameraFit.bounds(
                      bounds: LatLngBounds.fromPoints(points),
                      padding: const EdgeInsets.all(44),
                      maxZoom: 14,
                    ),
                    interactionOptions: const InteractionOptions(
                      flags:
                          InteractiveFlag.drag |
                          InteractiveFlag.pinchZoom |
                          InteractiveFlag.doubleTapZoom,
                    ),
                    backgroundColor: const Color(0xFFEBF2F6),
                  ),
                  children: [
                    if (widget.loadMapTiles)
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.samesoul.app',
                        maxZoom: 19,
                        errorTileCallback: (_, _, _) {
                          if (_tileFailed || !mounted) return;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && !_tileFailed) {
                              setState(() => _tileFailed = true);
                            }
                          });
                        },
                      ),
                    PolylineLayer(
                      polylines: [
                        for (final option in visible)
                          for (final leg in option.legs)
                            if (leg.verified && leg.points.length >= 2)
                              Polyline(
                                points: leg.points,
                                color: _colors[plan.options.indexOf(option)],
                                strokeWidth: 5,
                                borderStrokeWidth: 1.5,
                                borderColor: Colors.white,
                              ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        for (final option in visible)
                          for (var i = 0; i < option.stops.length; i++)
                            if (!option.stops
                                .take(i)
                                .any(
                                  (stop) =>
                                      stop.longitude ==
                                          option.stops[i].longitude &&
                                      stop.latitude == option.stops[i].latitude,
                                ))
                              Marker(
                                point: option.stops[i].mapPoint,
                                width: 38,
                                height: 38,
                                child: Tooltip(
                                  message: option.stops[i].name,
                                  child: InkWell(
                                    onTap: () => _open(option.stops[i].mapUri),
                                    child: Container(
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: i == 0
                                            ? Colors.white
                                            : _colors[plan.options.indexOf(
                                                option,
                                              )],
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color:
                                              _colors[plan.options.indexOf(
                                                option,
                                              )],
                                          width: 2,
                                        ),
                                      ),
                                      child: Text(
                                        i == 0 ? '起' : '$i',
                                        style: TextStyle(
                                          color: i == 0
                                              ? _colors[plan.options.indexOf(
                                                  option,
                                                )]
                                              : Colors.white,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      ],
                    ),
                    SimpleAttributionLayer.singleLink(
                      text: '© OpenStreetMap contributors',
                      textStyle: const TextStyle(fontSize: 10),
                      onTap: () => _open(
                        Uri.https('www.openstreetmap.org', '/copyright'),
                      ),
                    ),
                  ],
                ),
                if (_tileFailed)
                  Positioned(
                    top: 8,
                    left: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .95),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '底图暂未加载，可点地点或「此段导航」打开高德地图',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 9, 14, 0),
            child: Text(
              '${plan.source} · ${plan.checkedAt == null ? '查询时间未知' : plan.checkedAt!.toLocal().toString().substring(0, 16)}\n路段耗时为查询时估算，不含游玩和用餐；完整安排可点「按这条细化」。',
              style: const TextStyle(
                fontSize: 10.5,
                color: Colors.black45,
                height: 1.5,
              ),
            ),
          ),
          if (plan.unresolvedPlaces.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                '尚未查到：${plan.unresolvedPlaces.join('、')}，相关方案未展示。',
                style: const TextStyle(color: Colors.deepOrange, fontSize: 12),
              ),
            ),
          for (final option in visible) _optionCard(option, plan),
        ],
      ),
    );
  }

  Widget _optionCard(TravelOption option, TravelPlan plan) => Container(
    padding: const EdgeInsets.all(14),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: Color(0xFFEDF0F3))),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          option.title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        if (option.description.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              option.description,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Text(
            '${option.distanceLabel} · ${plan.modeLabel}${option.durationLabel}',
            style: const TextStyle(color: Color(0xFF1269C7), fontSize: 12),
          ),
        ),
        if (option.legs.any((leg) => leg.verified && leg.points.length < 2))
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              '部分路段未返回道路轨迹，可打开高德查看。',
              style: TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ),
        for (var i = 0; i < option.stops.length; i++) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.only(left: 9, top: 3, bottom: 3),
              child: Row(
                children: [
                  const Icon(Icons.south, size: 14, color: Colors.black38),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _legLabel(option.legs[i - 1]),
                      style: TextStyle(
                        fontSize: 11,
                        color: option.legs[i - 1].verified
                            ? Colors.black54
                            : Colors.deepOrange,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        _open(option.navigationUri(i, plan.travelMode)),
                    child: const Text('此段导航', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ),
          InkWell(
            onTap: () => _open(option.stops[i].mapUri),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: const Color(0xFFEAF3FE),
                    child: Text(
                      i == 0 ? '起' : '$i',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF1269C7),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.stops[i].name,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (option.stops[i].address.isNotEmpty)
                          Text(
                            option.stops[i].address,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.black45,
                            ),
                          ),
                        if (option.stops[i].openingHours.isNotEmpty)
                          Text(
                            '营业参考：${option.stops[i].openingHours}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.black54,
                            ),
                          ),
                        if (option.stops[i].rating.isNotEmpty)
                          Text(
                            '高德评分：${option.stops[i].rating}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.black54,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: Colors.black38,
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton.icon(
              onPressed: () => _continuePlan(option),
              icon: const Icon(Icons.event_note, size: 16),
              label: const Text('按这条细化'),
            ),
            OutlinedButton.icon(
              onPressed: () => _continuePlan(option, restaurant: true),
              icon: const Icon(Icons.restaurant, size: 16),
              label: const Text('找沿途餐厅'),
            ),
          ],
        ),
      ],
    ),
  );

  String _legLabel(TravelLeg leg) {
    if (!leg.verified) return '此段路线暂未查到';
    final distance = leg.distanceMeters == null
        ? '距离待核实'
        : '${(leg.distanceMeters! / 1000).toStringAsFixed(1)} km';
    final time = leg.durationSeconds == null
        ? '耗时待核实'
        : '约 ${(leg.durationSeconds! / 60).ceil()} 分钟';
    return '$distance · $time';
  }
}

class LegacyTravelPlanCard extends StatelessWidget {
  const LegacyTravelPlanCard({super.key, required this.region});
  final String region;
  @override
  Widget build(BuildContext context) {
    final city =
        const {
          'shanghai': '上海',
          'hangzhou': '杭州',
          'beijing': '北京',
          'chengdu': '成都',
          'zhengzhou': '郑州',
        }[region] ??
        '';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('历史示例行程，地点与路线尚未核实。'),
            TextButton(
              onPressed: () => SamesoulScope.of(context).prepareQuoteChatDraft(
                displayTitle: '重新规划行程',
                fullContext: '请使用真实地点与路线，替换历史示例。',
                draftPrompt:
                    '帮我规划${city.isEmpty ? '' : '$city周边'}两套一日游路线，附行程地图。',
              ),
              child: const Text('查询真实路线'),
            ),
          ],
        ),
      ),
    );
  }
}
