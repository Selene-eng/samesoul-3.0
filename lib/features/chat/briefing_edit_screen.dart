import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';

/// 1:1 像素级复刻上传截图 1 & 3：《← 编辑》（早间简报 每天 08:15 + 晚间简报 每天 22:20 + 状态开关 + 设置内容偏好）
class BriefingEditScreen extends StatelessWidget {
  const BriefingEditScreen({super.key});

  Future<void> _openSchedulePickerSheet(
    BuildContext context,
    SamesoulAppState state, {
    required bool isMorning,
  }) async {
    final current = isMorning ? state.morningBriefSchedule : state.eveningBriefSchedule;
    String cycle = current.startsWith('工作日')
        ? '工作日'
        : current.startsWith('周末')
            ? '周末'
            : '每天';
    final timeMatch = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(current);
    int hour = timeMatch != null ? int.parse(timeMatch.group(1)!) : (isMorning ? 8 : 22);
    int minute = timeMatch != null ? int.parse(timeMatch.group(2)!) : (isMorning ? 15 : 20);

    final presets = isMorning
        ? const ['每天 07:30', '每天 08:15', '工作日 08:30', '每天 09:00']
        : const ['每天 21:30', '每天 22:20', '工作日 22:30', '每天 23:00'];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SamesoulColors.solidSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SamesoulRadius.lg)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final formattedTime = '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
          final preview = '$cycle $formattedTime';

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(isMorning ? '设置早间简报执行时间' : '设置晚间简报执行时间', style: SamesoulText.cardTitle),
                    SamesoulBadge.blue(preview),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('快捷时间推荐', style: SamesoulText.rowSubtitle),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in presets)
                      ChoiceChip(
                        label: Text(p),
                        selected: preview == p,
                        onSelected: (_) {
                          final parts = p.split(' ');
                          final hm = parts.last.split(':');
                          setModalState(() {
                            cycle = parts.first;
                            hour = int.parse(hm[0]);
                            minute = int.parse(hm[1]);
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('重复周期', style: SamesoulText.rowSubtitle),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final c in const ['每天', '工作日', '周末'])
                      ChoiceChip(
                        label: Text(c),
                        selected: cycle == c,
                        onSelected: (_) => setModalState(() => cycle = c),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                SamesoulCard(
                  color: const Color(0xFFF5F8FC),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: ctx,
                      initialTime: TimeOfDay(hour: hour, minute: minute),
                    );
                    if (picked != null) {
                      setModalState(() {
                        hour = picked.hour;
                        minute = picked.minute;
                      });
                    }
                  },
                  child: Row(
                    children: [
                      const Icon(Icons.access_time_rounded, color: Color(0xFF0E99EE)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '自定义精确时刻：$formattedTime',
                          style: SamesoulText.rowTitle,
                        ),
                      ),
                      const Text(
                        '拨盘选时 ›',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0E99EE)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: GestureDetector(
                    onTap: () {
                      state.setBriefingSchedule(isMorning: isMorning, scheduleText: preview);
                      Navigator.pop(ctx);
                      showSamesoulToast(context, '已更新${isMorning ? "早间" : "晚间"}简报执行时间：$preview');
                    },
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E99EE),
                        borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                      ),
                      child: const Text(
                        '保存执行时间',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openContentPreferencePage(BuildContext context, {required bool isMorning}) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => BriefingPreferenceScreen(isMorning: isMorning)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);

    return SamesoulGradientScaffold(
      maxWidth: 560,
      appBar: AppBar(
        titleSpacing: 4,
        title: const Text(
          '编辑',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: SamesoulColors.ink),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 36),
        children: [
          // 1. 早间简报大卡片（1:1 对齐截图上半张卡片）
          _BriefingConfigCard(
            banner: const _MorningBriefArtworkBanner(),
            enabled: state.morningBriefEnabled,
            scheduleText: state.morningBriefSchedule,
            onToggleEnabled: (v) {
              state.setBriefingEnabled(isMorning: true, enabled: v);
              showSamesoulToast(context, v ? '早间简报已开启' : '早间简报已暂停');
            },
            onTapSchedule: () => _openSchedulePickerSheet(context, state, isMorning: true),
            onTapPreferences: () => _openContentPreferencePage(context, isMorning: true),
          ),
          const SizedBox(height: 18),

          // 2. 晚间简报大卡片（1:1 对齐截图下半张星空卡片）
          _BriefingConfigCard(
            banner: const _EveningBriefArtworkBanner(),
            enabled: state.eveningBriefEnabled,
            scheduleText: state.eveningBriefSchedule,
            onToggleEnabled: (v) {
              state.setBriefingEnabled(isMorning: false, enabled: v);
              showSamesoulToast(context, v ? '晚间简报已开启' : '晚间简报已暂停');
            },
            onTapSchedule: () => _openSchedulePickerSheet(context, state, isMorning: false),
            onTapPreferences: () => _openContentPreferencePage(context, isMorning: false),
          ),
        ],
      ),
    );
  }
}

class _BriefingConfigCard extends StatelessWidget {
  const _BriefingConfigCard({
    required this.banner,
    required this.enabled,
    required this.scheduleText,
    required this.onToggleEnabled,
    required this.onTapSchedule,
    required this.onTapPreferences,
  });

  final Widget banner;
  final bool enabled;
  final String scheduleText;
  final ValueChanged<bool> onToggleEnabled;
  final VoidCallback onTapSchedule;
  final VoidCallback onTapPreferences;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.92), width: 1.2),
        boxShadow: SamesoulShadow.card,
      ),
      child: Column(
        children: [
          banner,
          const SizedBox(height: 18),

          // 状态行
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '状态',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: SamesoulColors.ink),
                ),
                _TodayLargeBlueSwitch(
                  value: enabled,
                  onChanged: onToggleEnabled,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 执行时间行
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: GestureDetector(
              onTap: onTapSchedule,
              behavior: HitTestBehavior.opaque,
              child: Row(
                children: [
                  const Text(
                    '执行时间',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: SamesoulColors.ink),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8.5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.sync_rounded, size: 17, color: Color(0xFF94A3B8)),
                        const SizedBox(width: 6),
                        Text(
                          scheduleText,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right_rounded, size: 22, color: Color(0xFF475569)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 底部通栏天蓝大胶囊按钮：「设置内容偏好」
          GestureDetector(
            onTap: onTapPreferences,
            child: Container(
              width: double.infinity,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFF0E99EE),
                borderRadius: BorderRadius.circular(SamesoulRadius.pill),
              ),
              child: const Text(
                '设置内容偏好',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 1:1 复刻截图中的亮天蓝色大胶囊开关
class _TodayLargeBlueSwitch extends StatelessWidget {
  const _TodayLargeBlueSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 58,
        height: 32,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value ? const Color(0xFF149BF0) : const Color(0xFFCBD5E1),
          borderRadius: BorderRadius.circular(999),
        ),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 26,
          height: 26,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: Color(0x22000000), blurRadius: 4, offset: Offset(0, 1.5)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 1:1 复刻截图上半部分「早间简报」晴空阳光 + 微倾日程白卡插画
class _MorningBriefArtworkBanner extends StatelessWidget {
  const _MorningBriefArtworkBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 124,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [
            Color(0xFF2E6AA7),
            Color(0xFF538ECA),
            Color(0xFFA8CEEE),
          ],
        ),
      ),
      child: Stack(
        children: [
          // 右上角晴空柔光光晕
          Positioned(
            right: -24,
            top: -32,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.72),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          // 左侧「早间简报」标题
          const Positioned(
            left: 28,
            top: 48,
            child: Text(
              '早间简报',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 0.4,
              ),
            ),
          ),
          // 右侧微倾日程卡片（Today's meetings）
          Positioned(
            right: -8,
            top: 20,
            child: Transform.rotate(
              angle: 0.06,
              child: Container(
                width: 192,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(color: Color(0x1F0F172A), blurRadius: 14, offset: Offset(0, 6)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.event_note_rounded, size: 9, color: Color(0xFF2B7CD3)),
                        SizedBox(width: 3),
                        Text(
                          'MEETING SCHEDULE',
                          style: TextStyle(fontSize: 7, fontWeight: FontWeight.w800, color: Color(0xFF2B7CD3), letterSpacing: 0.4),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      "Today's meetings",
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
                    ),
                    const SizedBox(height: 2),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('TODAY, MON', style: TextStyle(fontSize: 6.8, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
                        Text('18 OCT', style: TextStyle(fontSize: 6.8, fontWeight: FontWeight.w600, color: Color(0xFF94A3B8))),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE6F3FF),
                        borderRadius: BorderRadius.circular(6),
                        border: const Border(left: BorderSide(color: Color(0xFF2584E8), width: 2.5)),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Product Review', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: Color(0xFF1D72CC))),
                              Text('10:00–10:45 AM', style: TextStyle(fontSize: 6.8, color: Color(0xFF3B82F6))),
                            ],
                          ),
                          Text('45m', style: TextStyle(fontSize: 6.8, fontWeight: FontWeight.w700, color: Color(0xFF3B82F6))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 1:1 复刻截图下半部分「晚间简报」深邃星空 + 微倾暗夜蓝月亮卡片插画
class _EveningBriefArtworkBanner extends StatelessWidget {
  const _EveningBriefArtworkBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 124,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF060911),
            Color(0xFF10182B),
          ],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _StarrySkyPainter()),
          ),
          const Positioned(
            left: 28,
            top: 48,
            child: Text(
              '晚间简报',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 0.4,
              ),
            ),
          ),
          Positioned(
            right: -8,
            top: 22,
            child: Transform.rotate(
              angle: 0.06,
              child: Container(
                width: 192,
                padding: const EdgeInsets.fromLTRB(13, 10, 12, 12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF28396B), Color(0xFF384C86)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DAILY MOMENT',
                      style: TextStyle(
                        fontSize: 6.8,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.58),
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Transform.rotate(
                          angle: -0.4,
                          child: const Icon(Icons.nightlight_round, size: 20, color: Colors.white),
                        ),
                        const SizedBox(width: 6),
                        Text('✦', style: TextStyle(fontSize: 8, color: Colors.white.withValues(alpha: 0.75))),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Quiet ideas need space.',
                      style: TextStyle(fontSize: 10.2, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Protect one calm hour for yourself.',
                      style: TextStyle(fontSize: 6.8, color: Colors.white.withValues(alpha: 0.68)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StarrySkyPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(42);
    final paint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 68; i++) {
      final dx = rnd.nextDouble() * size.width * 0.78;
      final dy = rnd.nextDouble() * size.height;
      final r = 0.5 + rnd.nextDouble() * 1.15;
      final alpha = 0.25 + rnd.nextDouble() * 0.7;
      paint.color = Colors.white.withValues(alpha: alpha);
      canvas.drawCircle(Offset(dx, dy), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 二级页：点击「设置内容偏好」进入的《早间 / 晚间简报 · 内容偏好设置》页
class BriefingPreferenceScreen extends StatefulWidget {
  const BriefingPreferenceScreen({super.key, required this.isMorning});

  final bool isMorning;

  @override
  State<BriefingPreferenceScreen> createState() => _BriefingPreferenceScreenState();
}

class _BriefingPreferenceScreenState extends State<BriefingPreferenceScreen> {
  late TextEditingController _noteCtrl;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final state = SamesoulScope.of(context);
      _noteCtrl = TextEditingController(
        text: widget.isMorning ? state.morningBriefCustomNote : state.eveningBriefCustomNote,
      );
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final prefs = widget.isMorning ? state.morningBriefPrefs : state.eveningBriefPrefs;
    final title = widget.isMorning ? '早间简报 · 内容偏好' : '晚间简报 · 内容偏好';

    return SamesoulGradientScaffold(
      maxWidth: 560,
      appBar: AppBar(
        title: Text(title, style: SamesoulText.sectionHeader),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
        children: [
          widget.isMorning ? const _MorningBriefArtworkBanner() : const _EveningBriefArtworkBanner(),
          const SizedBox(height: 18),

          const SamesoulSectionLabel('包含模块（勾选后自动纳入每日简报）'),
          const SizedBox(height: 6),
          SamesoulGroupedList(
            children: [
              for (final entry in prefs.entries)
                SamesoulRow(
                  leading: Icon(
                    entry.value ? Icons.check_circle_rounded : Icons.circle_outlined,
                    color: entry.value ? const Color(0xFF0E99EE) : SamesoulColors.mutedInk,
                  ),
                  title: entry.key,
                  trailing: SamesoulSwitch(
                    value: entry.value,
                    onChanged: (_) => state.toggleBriefingContentPref(
                      isMorning: widget.isMorning,
                      key: entry.key,
                    ),
                  ),
                  onTap: () => state.toggleBriefingContentPref(
                    isMorning: widget.isMorning,
                    key: entry.key,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),

          SamesoulSectionLabel('对${state.agentName}的补充要求（自然语言定制）'),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white),
            ),
            child: TextField(
              controller: _noteCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: widget.isMorning
                    ? '例：早上先告诉我今天最重要的会议和待办，少用套话...'
                    : '例：晚上帮我复盘今天完成了哪些承诺，提醒我早点睡...',
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 20),

          GestureDetector(
            onTap: () {
              state.saveBriefingCustomNote(isMorning: widget.isMorning, note: _noteCtrl.text);
              Navigator.pop(context);
              showSamesoulToast(context, '已保存${widget.isMorning ? "早间" : "晚间"}简报内容偏好 · 亲密度 +5');
            },
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFF0E99EE),
                borderRadius: BorderRadius.circular(SamesoulRadius.pill),
              ),
              child: const Text(
                '保存内容偏好',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
