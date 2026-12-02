import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';

/// 根据 ChatMessage.richWidgetType 分发豆包同款富交互输出卡片
class DoubaoRichMessageAttachment extends StatelessWidget {
  const DoubaoRichMessageAttachment({super.key, required this.type});
  final String type;

  @override
  Widget build(BuildContext context) {
    return switch (type) {
      'doubao_route_map' => const DoubaoRouteMapCard(),
      'cloud_pc_table' => const CloudPcHeadphoneTableCard(),
      'cloud_pc_gold_doc' => const CloudPcGoldResearchCard(),
      'cloud_pc_snake_game' => const CloudPcSnakeGameCard(),
      _ => const SizedBox.shrink(),
    };
  }
}

/// 1:1 复刻豆包截图 1：《多方案交互式行程地图》富卡片（含「🗺️ 地图」胶囊、总览/方案一/方案二切换、蓝色箭头路线图、编号锚点与底部景点横滑卡）
class DoubaoRouteMapCard extends StatefulWidget {
  const DoubaoRouteMapCard({super.key});

  @override
  State<DoubaoRouteMapCard> createState() => _DoubaoRouteMapCardState();
}

class _DoubaoRouteMapCardState extends State<DoubaoRouteMapCard> {
  int _selectedTab = 1; // 默认选中截图中的「方案一：新密伏羲山一日游」

  static const List<String> _tabs = [
    '总览',
    '方案一：新密伏羲山一日游',
    '方案二：绿博园+黄河风景名胜区',
  ];

  void _openRouteNavigationSheet(BuildContext context, String stopTitle, String desc) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SamesoulBadge.blue('行程节点详情 · Sentinel 出行核验通过'),
            const SizedBox(height: 8),
            Text(stopTitle, style: SamesoulText.cardTitle),
            const SizedBox(height: 6),
            Text(desc, style: SamesoulText.body),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SamesoulButton(
                    label: '加入周末日程提醒',
                    primary: true,
                    onTap: () {
                      Navigator.pop(ctx);
                      showSamesoulToast(context, '已将「$stopTitle」行程节点加入周末提醒');
                    },
                  ),
                ),
                const SizedBox(width: 8),
                SamesoulButton(label: '关闭', onTap: () => Navigator.pop(ctx)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pois = switch (_selectedTab) {
      1 => const [
          ('郑州市区', '中原区 | 地市级地名', [Color(0xFF38BDF8), Color(0xFF0284C7)], '🏙️', '出发地：建议周六早 07:45 出发走郑少高速，全程约 52 公里（55 分钟）。'),
          ('伏羲山凤泉湖·小马高原', '2.6万条评价 · 高山草甸', [Color(0xFF4ADE80), Color(0xFF16A34A)], '🐎', '海拔约 900 米云上草甸，适合散步拍照与山顶轻徒步，17:30 停止入园。'),
        ],
      2 => const [
          ('郑州绿博园', '中牟县 | 4A 生态园林', [Color(0xFF34D399), Color(0xFF059669)], '🌿', '上午游览约 3 小时，园区面积大，推荐租双人自行车环湖骑行。'),
          ('郑州黄河风景名胜区', '惠济区 | 08:00–18:00', [Color(0xFFFBBF24), Color(0xFFD97706)], '🌊', '下午打卡炎黄二帝塑像与邙山观景台，俯瞰黄河开阔河道。'),
        ],
      _ => const [
          ('方案一：新密伏羲山线', '西南方向 · 单程 52km', [Color(0xFF38BDF8), Color(0xFF2563EB)], '⛰️', '适合喜欢高山草甸与自然风光的轻松自驾一日游。'),
          ('方案二：绿博园+黄河线', '东线转北线 · 环线 68km', [Color(0xFFFBBF24), Color(0xFFD97706)], '🏛️', '兼顾生态园林骑行与黄河人文景观，路况平缓适合带长辈同行。'),
        ],
    };

    return Container(
      margin: const EdgeInsets.only(top: 10),
      height: 292,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFF2F5F8),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Stack(
        children: [
          // 1. 底层高精度手绘路网与蓝色带方向箭头行程曲线
          Positioned.fill(
            child: CustomPaint(
              painter: _DoubaoRoadMapPainter(mode: _selectedTab),
            ),
          ),

          // 2. 地图中悬浮气泡标签与编号圆点（1:1 复刻截图 1 的 ① 郑州市区 → ② 伏羲山凤泉湖·小马高...）
          if (_selectedTab == 1) ...[
            const Positioned(
              right: 54,
              top: 52,
              child: _MapPoiBubble(emoji: '🏙️', label: '郑州市区'),
            ),
            const Positioned(
              right: 78,
              top: 84,
              child: _MapNumberPin(number: '1'),
            ),
            const Positioned(
              left: 16,
              top: 120,
              child: _MapPoiBubble(emoji: '🏞️', label: '伏羲山凤泉湖·小马高...'),
            ),
            const Positioned(
              left: 74,
              top: 154,
              child: _MapNumberPin(number: '2'),
            ),
          ] else if (_selectedTab == 2) ...[
            const Positioned(
              left: 96,
              top: 112,
              child: _MapNumberPin(number: '1'),
            ),
            const Positioned(
              right: 22,
              top: 118,
              child: _MapPoiBubble(emoji: '🌿', label: '郑州绿博园'),
            ),
            const Positioned(
              right: 48,
              top: 148,
              child: _MapNumberPin(number: '2'),
            ),
            const Positioned(
              left: 52,
              top: 52,
              child: _MapPoiBubble(emoji: '🌊', label: '黄河风景名胜区'),
            ),
            const Positioned(
              left: 96,
              top: 82,
              child: _MapNumberPin(number: '3'),
            ),
          ] else ...[
            const Positioned(
              left: 116,
              top: 102,
              child: _MapPoiBubble(emoji: '📍', label: '郑州市区出发'),
            ),
            const Positioned(
              left: 22,
              top: 150,
              child: _MapPoiBubble(emoji: '⛰️', label: '方案一：伏羲山'),
            ),
            const Positioned(
              right: 18,
              top: 66,
              child: _MapPoiBubble(emoji: '🌊', label: '方案二：绿博园+黄河'),
            ),
          ],

          // 3. 顶部「🗺️ 地图」悬浮胶囊 + 方案切换标签栏（带黑色短下划线指示器）
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.95),
                    Colors.white.withValues(alpha: 0.78),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => _openRouteNavigationSheet(
                      context,
                      _tabs[_selectedTab],
                      '当前展示「${_tabs[_selectedTab]}」实时驾车路线，周末早高峰建议 08:00 前出发。',
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.map_rounded, size: 15, color: Color(0xFF1AA0F3)),
                          SizedBox(width: 4),
                          Text('地图', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF374151))),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (int i = 0; i < _tabs.length; i++)
                            GestureDetector(
                              onTap: () => setState(() => _selectedTab = i),
                              child: Padding(
                                padding: const EdgeInsets.only(right: 14),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _tabs[i],
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: _selectedTab == i ? FontWeight.w800 : FontWeight.w500,
                                        color: _selectedTab == i ? const Color(0xFF111111) : const Color(0xFF6B7280),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    AnimatedContainer(
                                      duration: const Duration(milliseconds: 160),
                                      width: _selectedTab == i ? 18 : 0,
                                      height: 2.5,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF111111),
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 4. 左下角地图引擎水印徽标（对齐截图「百度地图 V20」位置）
          Positioned(
            left: 12,
            bottom: 76,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('智能地图 ', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF2563EB))),
                  Text('V20', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Color(0xFF475569))),
                ],
              ),
            ),
          ),

          // 5. 底部横滑景点详情白卡（1:1 复刻截图「郑州市区 | 伏羲山...」）
          Positioned(
            left: 10,
            right: 0,
            bottom: 10,
            height: 60,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 12),
              itemCount: pois.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final poi = pois[idx];
                return GestureDetector(
                  onTap: () => _openRouteNavigationSheet(context, poi.$1, poi.$5),
                  child: Container(
                    width: 215,
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2))],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: poi.$3),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: Text(poi.$4, style: const TextStyle(fontSize: 20)),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                poi.$1,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                poi.$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MapPoiBubble extends StatelessWidget {
  const _MapPoiBubble({required this.emoji, required this.label});
  final String emoji;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [BoxShadow(color: Color(0x18000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 11)),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF1F2937))),
        ],
      ),
    );
  }
}

class _MapNumberPin extends StatelessWidget {
  const _MapNumberPin({required this.number});
  final String number;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF1AA0F3), width: 2.2),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 4)],
      ),
      alignment: Alignment.center,
      child: Text(
        number,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF0369A1)),
      ),
    );
  }
}

class _DoubaoRoadMapPainter extends CustomPainter {
  const _DoubaoRoadMapPainter({required this.mode});
  final int mode;

  @override
  void paint(Canvas canvas, Size size) {
    // 地图浅灰底与高速网格路网
    final roadPaint = Paint()
      ..color = const Color(0xFFDCE2EA)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    for (double x = 24; x < size.width; x += 46) {
      canvas.drawLine(Offset(x, 0), Offset(x - 18, size.height), roadPaint);
    }
    for (double y = 36; y < size.height; y += 38) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 12), roadPaint);
    }

    // 环城干道椭圆
    final ringPaint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.width * 0.64, size.height * 0.36), width: 110, height: 68),
      ringPaint,
    );

    // 行政区浅色地名水印（荥阳市 / 新密市）
    void drawLabel(String text, Offset pos) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8), fontWeight: FontWeight.w600),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos);
    }

    drawLabel('荥阳市', Offset(size.width * 0.36, 56));
    drawLabel('新密市', Offset(size.width * 0.41, 184));

    // 绘制亮蓝行程导航路线（#1AA0F3）
    final routeBorderPaint = Paint()
      ..color = const Color(0xFF0284C7)
      ..strokeWidth = 9.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final routeFillPaint = Paint()
      ..color = const Color(0xFF22A6F5)
      ..strokeWidth = 7.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    if (mode == 1 || mode == 0) {
      final path1 = Path()
        ..moveTo(size.width * 0.72, 95)
        ..cubicTo(
          size.width * 0.56,
          92,
          size.width * 0.62,
          148,
          size.width * 0.48,
          174,
        )
        ..cubicTo(
          size.width * 0.38,
          190,
          size.width * 0.33,
          155,
          size.width * 0.24,
          164,
        );
      canvas.drawPath(path1, routeBorderPaint);
      canvas.drawPath(path1, routeFillPaint);
    }

    if (mode == 2 || mode == 0) {
      final altPaint = Paint()
        ..color = mode == 0 ? const Color(0xFF10B981) : const Color(0xFF22A6F5)
        ..strokeWidth = 7.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final path2 = Path()
        ..moveTo(size.width * 0.34, 122)
        ..quadraticBezierTo(size.width * 0.62, 136, size.width * 0.82, 156)
        ..quadraticBezierTo(size.width * 0.72, 92, size.width * 0.35, 90);
      canvas.drawPath(path2, altPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DoubaoRoadMapPainter oldDelegate) => oldDelegate.mode != mode;
}

/// `@云电脑` 富输出 1：千元降噪耳机对比表格卡
class CloudPcHeadphoneTableCard extends StatelessWidget {
  const CloudPcHeadphoneTableCard({super.key});

  static const _rows = [
    ('Sony LinkBuds S', '¥899', '40dB 自适应', '4.8g 超轻', '6h / 20h', '通勤久戴无感首选'),
    ('小米 Buds 5 Pro', '¥1,099', '55dB 宽频深降', '5.1g 适中', '8h / 38h', '安卓生态全能旗舰'),
    ('声阔 Liberty 4 NC', '¥599', '50dB 强效隔音', '5.3g 稳固', '10h / 50h', '差旅长续航性价比'),
    ('Bose QC Earbuds II', '¥1,149', '消噪标杆级', '6.2g 贴耳', '6h / 24h', '飞机高铁重度降噪'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 36,
          dataRowMinHeight: 38,
          dataRowMaxHeight: 44,
          columnSpacing: 16,
          horizontalMargin: 6,
          columns: const [
            DataColumn(label: Text('型号', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5))),
            DataColumn(label: Text('参考价', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5))),
            DataColumn(label: Text('降噪能力', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5))),
            DataColumn(label: Text('单耳重', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5))),
            DataColumn(label: Text('续航', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5))),
            DataColumn(label: Text('适合场景', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5))),
          ],
          rows: [
            for (final r in _rows)
              DataRow(
                cells: [
                  DataCell(Text(r.$1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                  DataCell(Text(r.$2, style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w800, fontSize: 12))),
                  DataCell(Text(r.$3, style: const TextStyle(fontSize: 12))),
                  DataCell(Text(r.$4, style: const TextStyle(fontSize: 12))),
                  DataCell(Text(r.$5, style: const TextStyle(fontSize: 12))),
                  DataCell(Text(r.$6, style: const TextStyle(fontSize: 12, color: Color(0xFF1D6FE8), fontWeight: FontWeight.w600))),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// `@云电脑` 富输出 2：黄金市场近一年趋势调研文档卡
class CloudPcGoldResearchCard extends StatelessWidget {
  const CloudPcGoldResearchCard({super.key});

  @override
  Widget build(BuildContext context) {
    const quarters = [
      ('2026 Q1', 0.62, '¥532/g'),
      ('2026 Q2', 0.75, '¥568/g'),
      ('2026 Q3', 0.88, '¥602/g'),
      ('2026 Q4', 0.96, '¥626/g'),
    ];

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.description_rounded, size: 17, color: Color(0xFFD97706)),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  '黄金市场近一年趋势深度调研.md（云电脑已归档）',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF92400E)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final q in quarters)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(width: 58, child: Text(q.$1, style: const TextStyle(fontSize: 11.5, color: Color(0xFF78350F)))),
                  Expanded(
                    child: Container(
                      height: 9,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: q.$2,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFD97706),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(q.$3, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF78350F))),
                ],
              ),
            ),
          const SizedBox(height: 6),
          const Text(
            '核心结论：全球央行持续增持 + 降息周期共振支撑金价中枢；建议采用黄金 ETF 定投替代高工费金饰。',
            style: TextStyle(fontSize: 12, color: Color(0xFF78350F), height: 1.4),
          ),
        ],
      ),
    );
  }
}

/// `@云电脑` 富输出 3：网页版《贪吃蛇小游戏》卡片（点击「打开网页直接玩」即可在应用内畅玩！）
class CloudPcSnakeGameCard extends StatelessWidget {
  const CloudPcSnakeGameCard({super.key});

  void _openPlayableSnakeDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => const _PlayableSnakeGameDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF22C55E)),
            ),
            alignment: Alignment.center,
            child: const Text('🐍', style: TextStyle(fontSize: 25)),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'snake_web_game.html',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                SizedBox(height: 3),
                Text(
                  'Linux 云电脑已启动 Web 服务 · 键盘/触屏双操控',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _openPlayableSnakeDialog(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                '▶ 打开网页玩',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF052E16)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayableSnakeGameDialog extends StatefulWidget {
  const _PlayableSnakeGameDialog();

  @override
  State<_PlayableSnakeGameDialog> createState() => _PlayableSnakeGameDialogState();
}

class _PlayableSnakeGameDialogState extends State<_PlayableSnakeGameDialog> {
  static const int _gridSize = 15;
  final math.Random _rnd = math.Random();
  List<math.Point<int>> _snake = [const math.Point(7, 7), const math.Point(6, 7), const math.Point(5, 7)];
  math.Point<int> _dir = const math.Point(1, 0);
  late math.Point<int> _food;
  int _score = 0;
  bool _gameOver = false;
  Timer? _timer;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _spawnFood();
    _startLoop();
  }

  void _startLoop() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 210), (_) => _tick());
  }

  void _spawnFood() {
    while (true) {
      final candidate = math.Point(_rnd.nextInt(_gridSize), _rnd.nextInt(_gridSize));
      if (!_snake.contains(candidate)) {
        _food = candidate;
        break;
      }
    }
  }

  void _changeDir(math.Point<int> next) {
    if (_dir.x + next.x == 0 && _dir.y + next.y == 0) return;
    setState(() => _dir = next);
  }

  void _tick() {
    if (_gameOver || !mounted) return;
    final head = _snake.first;
    final nextHead = math.Point(
      (head.x + _dir.x + _gridSize) % _gridSize,
      (head.y + _dir.y + _gridSize) % _gridSize,
    );
    if (_snake.contains(nextHead)) {
      setState(() => _gameOver = true);
      return;
    }
    setState(() {
      _snake.insert(0, nextHead);
      if (nextHead == _food) {
        _score += 10;
        _spawnFood();
      } else {
        _snake.removeLast();
      }
    });
  }

  void _restart() {
    setState(() {
      _snake = [const math.Point(7, 7), const math.Point(6, 7), const math.Point(5, 7)];
      _dir = const math.Point(1, 0);
      _score = 0;
      _gameOver = false;
      _spawnFood();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: KeyboardListener(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: (ev) {
          if (ev is KeyDownEvent) {
            if (ev.logicalKey == LogicalKeyboardKey.arrowUp) _changeDir(const math.Point(0, -1));
            if (ev.logicalKey == LogicalKeyboardKey.arrowDown) _changeDir(const math.Point(0, 1));
            if (ev.logicalKey == LogicalKeyboardKey.arrowLeft) _changeDir(const math.Point(-1, 0));
            if (ev.logicalKey == LogicalKeyboardKey.arrowRight) _changeDir(const math.Point(1, 0));
          }
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Text('🐍 云电脑 · 贪吃蛇网页版', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                    const Spacer(),
                    Text('得分 $_score', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF4ADE80))),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF334155)),
                    ),
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _gridSize * _gridSize,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: _gridSize),
                      itemBuilder: (_, idx) {
                        final p = math.Point(idx % _gridSize, idx ~/ _gridSize);
                        final isHead = p == _snake.first;
                        final isBody = _snake.contains(p);
                        final isFood = p == _food;
                        return Container(
                          margin: const EdgeInsets.all(1),
                          decoration: BoxDecoration(
                            color: isHead
                                ? const Color(0xFF4ADE80)
                                : isBody
                                    ? const Color(0xFF16A34A)
                                    : isFood
                                        ? const Color(0xFFF97316)
                                        : Colors.transparent,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_gameOver)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GestureDetector(
                      onTap: _restart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                        decoration: BoxDecoration(color: const Color(0xFF22C55E), borderRadius: BorderRadius.circular(999)),
                        child: const Text('游戏结束 · 点击重开', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF052E16))),
                      ),
                    ),
                  ),
                // 触屏十字方向键（兼容手机与电脑鼠标点击）
                Column(
                  children: [
                    _DpadBtn(icon: Icons.keyboard_arrow_up_rounded, onTap: () => _changeDir(const math.Point(0, -1))),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _DpadBtn(icon: Icons.keyboard_arrow_left_rounded, onTap: () => _changeDir(const math.Point(-1, 0))),
                        const SizedBox(width: 34),
                        _DpadBtn(icon: Icons.keyboard_arrow_right_rounded, onTap: () => _changeDir(const math.Point(1, 0))),
                      ],
                    ),
                    _DpadBtn(icon: Icons.keyboard_arrow_down_rounded, onTap: () => _changeDir(const math.Point(0, 1))),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DpadBtn extends StatelessWidget {
  const _DpadBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 36,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: const Color(0xFF334155),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: Colors.white, size: 24),
      ),
    );
  }
}

/// 1:1 像素级复刻豆包截图 2：《云电脑》详情页（设备名称 + Linux/2vCPU/4GB/1024GB + 「你可以这样问」3 张 @云电脑 卡片）
class CloudComputerDetailScreen extends StatelessWidget {
  const CloudComputerDetailScreen({super.key});

  static const List<String> _prompts = [
    '想买个一千块左右的降噪耳机，帮我挑几款，做个表格对比',
    '帮我调研下黄金市场近一年的趋势，整理成文档',
    '帮我做个贪吃蛇小游戏，打开网页就能玩',
  ];

  void _runCloudPcPrompt(BuildContext context, SamesoulAppState state, String prompt) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    state.setTab(0);
    state.sendChatMessage('@云电脑 $prompt');
    showSamesoulToast(context, '💻 已调度 Linux 云电脑执行并输出结果');
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F7FA),
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left_rounded, size: 28, color: Color(0xFF111111)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 36),
            children: [
              // 顶部蓝色圆弧装饰条 + 居中大标题「云电脑」
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1D6FE8),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Center(
                child: Text(
                  '云电脑',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
                ),
              ),
              const SizedBox(height: 24),

              // Card 1: 设备名称 — 云电脑
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('设备名称', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF111111))),
                    Text('云电脑', style: TextStyle(fontSize: 16, color: Color(0xFF8C919B))),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Card 2: 系统 Linux / 处理器 2 vCPU / 内存 4 GB / 存储 1024 GB
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Column(
                  children: [
                    _SpecRow(label: '系统', value: 'Linux'),
                    Divider(height: 1, color: Color(0xFFF2F3F6)),
                    _SpecRow(label: '处理器', value: '2 vCPU'),
                    Divider(height: 1, color: Color(0xFFF2F3F6)),
                    _SpecRow(label: '内存', value: '4 GB'),
                    Divider(height: 1, color: Color(0xFFF2F3F6)),
                    _SpecRow(label: '存储', value: '1024 GB'),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Section: 你可以这样问（1:1 复刻冰蓝圆角底框 + 3 张白底 @云电脑 卡片 + 右侧圆形 → 按钮）
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 10),
                child: Text('你可以这样问', style: TextStyle(fontSize: 14, color: Color(0xFF8C919B), fontWeight: FontWeight.w500)),
              ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FB),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    for (int i = 0; i < _prompts.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () => _runCloudPcPrompt(context, state, _prompts[i]),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: RichText(
                                  text: TextSpan(
                                    style: const TextStyle(fontSize: 15.5, height: 1.48, color: Color(0xFF111111), fontWeight: FontWeight.w500),
                                    children: [
                                      const TextSpan(
                                        text: '@云电脑 ',
                                        style: TextStyle(color: Color(0xFF1D6FE8), fontWeight: FontWeight.w700),
                                      ),
                                      TextSpan(text: _prompts[i]),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                width: 32,
                                height: 32,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFF3F4F6),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.arrow_forward_rounded, size: 17, color: Color(0xFF111111)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 17),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF111111))),
          Text(value, style: const TextStyle(fontSize: 16, color: Color(0xFF8C919B))),
        ],
      ),
    );
  }
}
