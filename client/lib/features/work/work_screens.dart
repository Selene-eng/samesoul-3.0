import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';
import '../chat/briefing_edit_screen.dart';
import '../chat/chat_screens.dart';

/// Tab 2：任务模板库与定时云端沙盒（11 大类含「家庭」任务模板 + 云端沙盒）
class WorkTab extends StatelessWidget {
  const WorkTab({super.key});

  void _openCustomTaskSheet(BuildContext context, SamesoulAppState state) {
    final ctrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SamesoulColors.solidSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SamesoulRadius.lg)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(18, 16, 18, MediaQuery.viewInsetsOf(ctx).bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('新建任务或长期目标空间', style: SamesoulText.cardTitle),
                const SamesoulBadge.ok('合上手机后台照常跑'),
              ],
            ),
            const SizedBox(height: 6),
            const Text('支持一句话生成低价机票、演出放票、公司动态或回信监控微工具。', style: SamesoulText.rowSubtitle),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: InputDecoration(
                hintText: '例：盯下周上海→深圳低于 600 元机票 / 每周五汇总行业新论文...',
                filled: true,
                fillColor: const Color(0xFFF5F7FB),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(SamesoulRadius.md),
                  borderSide: const BorderSide(color: SamesoulColors.line),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SamesoulButton(
                    label: '加入定时与云端沙盒 (+10分)',
                    primary: true,
                    onTap: () {
                      final text = ctrl.text.trim().isEmpty ? '自建微工具：盯下周上海→深圳 <600 元机票' : ctrl.text.trim();
                      state.addSandboxWatchTask(text);
                      state.setTaskViewMode(1);
                      Navigator.pop(ctx);
                      showSamesoulToast(context, '已启动云端沙盒巡检 · 亲密度 +10');
                    },
                  ),
                ),
                const SizedBox(width: 8),
                SamesoulButton(
                  label: '建目标空间',
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SpaceCreateScreen()));
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 顶部标题栏：任务/目标 + 右上角操作按钮（在「目标」模式下展示 Muse `•••` 视图与排序弹出菜单）
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(state.taskViewMode == 2 ? '目标' : '任务', style: SamesoulText.heroTitle),
                Row(
                  children: [
                    if (state.taskViewMode == 2) ...[
                      _MuseGoalsOverflowMenuButton(state: state),
                      const SizedBox(width: 8),
                    ],
                    GestureDetector(
                      onTap: () => _openCustomTaskSheet(context, state),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(
                          color: SamesoulColors.solidSurface,
                          shape: BoxShape.circle,
                          boxShadow: SamesoulShadow.card,
                        ),
                        child: const Icon(Icons.add_rounded, size: 22, color: SamesoulColors.ink),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 三态大胶囊：☰ 任务 | 🕒 定时 | ✓ 目标（融合 Today 任务库 + Muse 目标追踪与 7 类创建）
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: SamesoulSubTabs(
              labels: const ['☰ 任务', '🕒 定时', '✓ 目标'],
              selectedIndex: state.taskViewMode.clamp(0, 2),
              onSelected: state.setTaskViewMode,
            ),
          ),
          const SizedBox(height: 12),

          Expanded(
            child: switch (state.taskViewMode) {
              0 => _TaskTemplateMarketplaceView(state: state),
              1 => _ScheduledAndSandboxView(
                  state: state,
                  onAddCustom: () => _openCustomTaskSheet(context, state),
                ),
              _ => _MuseGoalsView(state: state),
            },
          ),
        ],
      ),
    );
  }
}

class _TaskTemplateMarketplaceView extends StatelessWidget {
  const _TaskTemplateMarketplaceView({required this.state});
  final SamesoulAppState state;

  @override
  Widget build(BuildContext context) {
    final filtered = state.taskTemplates.where((t) => t.category == state.selectedTaskCategory).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 2, 20, 10),
          child: Text('试试这些任务', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: SamesoulColors.ink)),
        ),

        // 11 大分类横向胶囊条（通用 · 健康 · 工作 · 生活 · 信息 · 财务 · 家庭 · 学习 · 人际 · 兴趣 · 出行）
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: SamesoulAppState.taskCategories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final cat = SamesoulAppState.taskCategories[index];
              final selected = state.selectedTaskCategory == cat;
              return GestureDetector(
                onTap: () => state.setTaskCategory(cat),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
                  decoration: BoxDecoration(
                    color: selected ? SamesoulColors.solidSurface : Colors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                    boxShadow: selected
                        ? const [BoxShadow(color: Color(0x10000000), blurRadius: 6, offset: Offset(0, 2))]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    cat,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? SamesoulColors.ink : SamesoulColors.secondaryInk,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        // 毛玻璃任务模板卡片流（右侧带圆形「+」一键启动按钮，对齐截图 #01–#24）
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 20),
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 11),
            itemBuilder: (context, index) {
              final tpl = filtered[index];
              return Container(
                padding: const EdgeInsets.fromLTRB(16, 15, 14, 15),
                decoration: BoxDecoration(
                  color: SamesoulColors.glassCard,
                  borderRadius: BorderRadius.circular(SamesoulRadius.md + 2),
                  border: Border.all(color: SamesoulColors.glassBorder, width: 1.1),
                  boxShadow: SamesoulShadow.card,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(tpl.icon, size: 19, color: SamesoulColors.ink),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(tpl.title, style: SamesoulText.cardTitle),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.only(left: 27),
                            child: Text(tpl.description, style: SamesoulText.rowSubtitle),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () {
                        state.addTaskFromTemplate(tpl);
                        showSamesoulToast(context, '已添加「${tpl.title}」至定时与沙盒 · 亲密度 +10');
                      },
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          color: SamesoulColors.solidSurface,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.add_rounded, size: 20, color: SamesoulColors.ink),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ScheduledAndSandboxView extends StatelessWidget {
  const _ScheduledAndSandboxView({required this.state, required this.onAddCustom});
  final SamesoulAppState state;
  final VoidCallback onAddCustom;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 20),
      children: [
        // 1. 100% 对齐 /Applications/888888888 (124830–124834, 130604–130607)：「为你推荐」定时周期任务卡片流
        const Padding(
          padding: EdgeInsets.only(left: 2, top: 2, bottom: 10),
          child: Text('为你推荐', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: SamesoulColors.ink)),
        ),
        for (final tpl in state.cronRecommendedTemplates) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            decoration: BoxDecoration(
              color: SamesoulColors.glassCard,
              borderRadius: BorderRadius.circular(SamesoulRadius.md + 2),
              border: Border.all(color: SamesoulColors.glassBorder, width: 1.1),
              boxShadow: SamesoulShadow.card,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(tpl.icon, size: 19, color: SamesoulColors.ink),
                          const SizedBox(width: 8),
                          Expanded(child: Text(tpl.title, style: SamesoulText.cardTitle)),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Padding(
                        padding: const EdgeInsets.only(left: 27),
                        child: Text(tpl.description, style: SamesoulText.rowSubtitle),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () {
                    state.addTaskFromTemplate(tpl);
                    showSamesoulToast(context, '已启用定时任务「${tpl.title}」 · 亲密度 +10');
                  },
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                      color: SamesoulColors.solidSurface,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.add_rounded, size: 20, color: SamesoulColors.ink),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),

        // 2. Samesoul 云端安全沙盒运行中看板（差异化能力）
        SamesoulSectionLabel(
          '云端安全沙盒持续运行 (${state.sandboxTasks.length})',
          actionText: '+ 自建盯盘微工具',
          onAction: onAddCustom,
        ),
        for (final task in state.sandboxTasks) ...[
          SamesoulCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (task.isMiniTool) ...[
                      const SamesoulBadge.ok('沙盒盯盘'),
                      const SizedBox(width: 6),
                    ],
                    Expanded(child: Text(task.title, style: SamesoulText.rowTitle)),
                    SamesoulSwitch(
                      value: task.active,
                      onChanged: (_) {
                        state.toggleSandboxTask(task.id);
                        showSamesoulToast(context, task.active ? '已恢复后台巡检' : '已暂停该任务');
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(task.runtimeMeta, style: SamesoulText.rowSubtitle),
                const SizedBox(height: 10),
                SamesoulGroupedList(
                  children: [
                    for (final step in task.steps)
                      SamesoulRow(
                        title: '${step.$3 ? "✓" : "…"} ${step.$1}',
                        subtitle: step.$2,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        const SizedBox(height: 6),
        SamesoulSectionLabel(
          '固定节律定时任务',
          actionText: '编辑早晚简报 ›',
          onAction: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const BriefingEditScreen()),
          ),
        ),
        SamesoulGroupedList(
          children: [
            SamesoulRow(
              title: '早间简报（${state.morningBriefSchedule}）',
              subtitle: '点击编辑执行时间与内容偏好 · 汇总硬日程与预拟草稿',
              trailing: SamesoulSwitch(
                value: state.morningBriefEnabled,
                onChanged: (v) => state.setBriefingEnabled(isMorning: true, enabled: v),
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BriefingEditScreen()),
              ),
            ),
            SamesoulRow(
              title: '晚间简报（${state.eveningBriefSchedule}）',
              subtitle: '点击编辑执行时间与内容偏好 · 复盘当日完成度与睡眠守护',
              trailing: SamesoulSwitch(
                value: state.eveningBriefEnabled,
                onChanged: (v) => state.setBriefingEnabled(isMorning: false, enabled: v),
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BriefingEditScreen()),
              ),
            ),
            SamesoulRow(
              title: '发出邮件退信与 3 天未回信巡检',
              subtitle: '发现退信或逾期未回主动弹「新消息」提醒',
              trailing: SamesoulSwitch(
                value: state.scheduleSwitches['mail_bounce_radar'] ?? true,
                onChanged: (_) => state.toggleSchedule('mail_bounce_radar'),
              ),
            ),
            SamesoulRow(
              title: '每周日晚 自动周报沉淀',
              subtitle: '自动归档至「记忆 → 随身记录与日记」文件夹',
              trailing: SamesoulSwitch(
                value: state.scheduleSwitches['weekly_review'] ?? true,
                onChanged: (_) => state.toggleSchedule('weekly_review'),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),
        SamesoulSectionLabel(
          '长期目标空间（专家植入 + 🔒 记忆隔离锁）',
          actionText: '+ 新建空间',
          onAction: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SpaceCreateScreen()),
          ),
        ),
        for (final space in state.spaces) ...[
          SamesoulCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => SpaceDetailScreen(spaceId: space.id)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${space.emoji} ${space.name} · ${space.goalTitle}', style: SamesoulText.rowTitle),
                    SamesoulBadge.blue('${(space.progress * 100).round()}%'),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                  child: LinearProgressIndicator(
                    value: space.progress,
                    minHeight: 6,
                    backgroundColor: SamesoulColors.fill,
                    valueColor: const AlwaysStoppedAnimation(SamesoulColors.brandBlue),
                  ),
                ),
                const SizedBox(height: 6),
                Text(space.progressMeta, style: SamesoulText.rowSubtitle),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class SpaceCreateScreen extends StatefulWidget {
  const SpaceCreateScreen({super.key});

  @override
  State<SpaceCreateScreen> createState() => _SpaceCreateScreenState();
}

class _SpaceCreateScreenState extends State<SpaceCreateScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _goalController = TextEditingController();
  final Set<String> _picked = {'面试与职业教练'};

  static const _candidates = [
    ('面试与职业教练', '模拟面试、改简历、谈薪准备', '工作经历、职业目标、本空间资料'),
    ('办公助理', '纪要、早晚报、80% 邮件回复草稿', '工作相关人与事'),
    ('健康管家', '解读睡眠、HRV 与作息提醒', '身体健康数据'),
    ('行程管家', '云端沙盒盯机票酒店、出发提醒', '行程与出行偏好'),
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _goalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    return SamesoulGradientScaffold(
      appBar: AppBar(title: const Text('新建目标空间 & 植入专家', style: SamesoulText.cardTitle)),
      body: ListView(
        padding: const EdgeInsets.all(SamesoulSpacing.page),
        children: [
          SamesoulCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('空间名称与阶段目标', style: SamesoulText.groupLabel),
                const SizedBox(height: 8),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(hintText: '例：2026 求职冲刺', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _goalController,
                  decoration: const InputDecoration(hintText: '目标：例 3 个月内拿到心仪 Offer', border: OutlineInputBorder(), isDense: true),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SamesoulSectionLabel('选择值班专家（仅可读取该空间授权范围记忆）'),
          for (final (name, desc, scope) in _candidates) ...[
            Builder(
              builder: (context) {
                final selected = _picked.contains(name);
                return SamesoulCard(
                  color: selected ? SamesoulColors.brandBlueBg : SamesoulColors.surface,
                  onTap: () {
                    setState(() {
                      selected ? _picked.remove(name) : _picked.add(name);
                    });
                  },
                  child: Row(
                    children: [
                      Icon(
                        selected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                        color: selected ? SamesoulColors.brandBlue : SamesoulColors.mutedInk,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: SamesoulText.rowTitle),
                            Text(desc, style: SamesoulText.rowSubtitle),
                            Text('🔒 可见：$scope', style: const TextStyle(fontSize: 11.5, color: SamesoulColors.mutedInk)),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          SamesoulButton(
            label: '创建目标空间',
            primary: true,
            onTap: () {
              state.createSpace(
                name: _nameController.text,
                goal: _goalController.text,
                selectedExperts: _picked.toList(),
              );
              Navigator.pop(context);
              showSamesoulToast(context, '空间已创建，记忆隔离锁已开启');
            },
          ),
        ],
      ),
    );
  }
}

class SpaceDetailScreen extends StatelessWidget {
  const SpaceDetailScreen({super.key, required this.spaceId});
  final String spaceId;

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final space = state.spaces.firstWhere((e) => e.id == spaceId, orElse: () => state.spaces.first);
    return SamesoulGradientScaffold(
      appBar: AppBar(title: Text('${space.emoji} ${space.name}', style: SamesoulText.cardTitle)),
      body: ListView(
        padding: const EdgeInsets.all(SamesoulSpacing.page),
        children: [
          SamesoulCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(space.goalTitle, style: SamesoulText.cardTitle),
                const SizedBox(height: 6),
                Text('值班专家：${space.experts.join("、")}', style: SamesoulText.rowSubtitle),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: space.progress, minHeight: 6),
                const SizedBox(height: 8),
                Text(space.progressMeta, style: SamesoulText.rowSubtitle),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SamesoulGroupedList(
            children: [
              SamesoulRow(title: '待你确认：${space.pendingAction}', onTap: () {
                Navigator.pop(context);
                state.setTab(1);
              }),
              SamesoulRow(title: '关联人物：${space.contactName}', subtitle: space.contactNote),
            ],
          ),
          const SizedBox(height: 16),
          SamesoulButton(
            label: '开启本空间专属对话',
            primary: true,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => SideChatScreen(title: '空间对话：${space.name}')),
            ),
          ),
        ],
      ),
    );
  }
}

/// 1:1 复刻 Muse 截图 #26：右上角 `•••` 目标视图与排序弹出菜单
class _MuseGoalsOverflowMenuButton extends StatelessWidget {
  const _MuseGoalsOverflowMenuButton({required this.state});
  final SamesoulAppState state;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: '目标视图与排序',
      offset: const Offset(0, 44),
      color: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 10,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      onSelected: (val) {
        switch (val) {
          case 'show_sub':
            state.setGoalViewOptions(showSubtitles: true);
          case 'hide_sub':
            state.setGoalViewOptions(showSubtitles: false);
          case 'prio_track':
            state.setGoalViewOptions(priority: '追踪', completedOnly: false);
          case 'prio_goal':
            state.setGoalViewOptions(priority: '目标', completedOnly: false);
          case 'auto_sort':
            state.setGoalViewOptions(autoSort: true);
            showSamesoulToast(context, '已按进行中优先级自动排序');
          case 'completed_only':
            state.setGoalViewOptions(completedOnly: !state.showCompletedGoalsOnly);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'show_sub',
          child: Row(
            children: [
              SizedBox(
                width: 22,
                child: state.goalShowSubtitles ? const Icon(Icons.check_rounded, size: 18) : null,
              ),
              const Text('显示辅助字幕'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'hide_sub',
          child: Row(
            children: [
              SizedBox(
                width: 22,
                child: !state.goalShowSubtitles ? const Icon(Icons.check_rounded, size: 18) : null,
              ),
              const Text('隐藏副标题'),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          enabled: false,
          height: 28,
          child: Text('优先显示', style: TextStyle(fontSize: 12, color: Color(0xFF6E6E73))),
        ),
        PopupMenuItem(
          value: 'prio_track',
          child: Row(
            children: [
              SizedBox(
                width: 22,
                child: state.goalPriorityMode == '追踪' ? const Icon(Icons.check_rounded, size: 18) : null,
              ),
              const Text('追踪'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'prio_goal',
          child: Row(
            children: [
              SizedBox(
                width: 22,
                child: state.goalPriorityMode == '目标' ? const Icon(Icons.check_rounded, size: 18) : null,
              ),
              const Text('目标'),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'auto_sort',
          child: Padding(
            padding: EdgeInsets.only(left: 22),
            child: Text('自动排序'),
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'completed_only',
          child: Row(
            children: [
              const Icon(Icons.track_changes_rounded, size: 18, color: Color(0xFF111111)),
              const SizedBox(width: 8),
              Text(state.showCompletedGoalsOnly ? '返回全部目标' : '已完成目标'),
            ],
          ),
        ),
      ],
      child: Container(
        width: 38,
        height: 38,
        decoration: const BoxDecoration(
          color: SamesoulColors.solidSurface,
          shape: BoxShape.circle,
          boxShadow: SamesoulShadow.card,
        ),
        child: const Icon(Icons.more_horiz_rounded, size: 21, color: SamesoulColors.ink),
      ),
    );
  }
}

/// 1:1 复刻 Muse 截图 #8–#10 & #25–#26：《目标》（`● 追踪` 清单 + `::: 显示更多` + 7 大分类 `创建目标` 引导抽屉）
class _MuseGoalsView extends StatelessWidget {
  const _MuseGoalsView({required this.state});
  final SamesoulAppState state;

  static const List<(IconData icon, String label)> _goalCategories = [
    (Icons.favorite_border_rounded, '健康'),
    (Icons.people_outline_rounded, '人际关系'),
    (Icons.attach_money_rounded, '金融'),
    (Icons.apartment_rounded, '事业'),
    (Icons.palette_outlined, '兴趣'),
    (Icons.laptop_mac_rounded, '效率'),
    (Icons.adjust_rounded, '其他'),
  ];

  void _openCreateCategoryGoalSheet(BuildContext context, String category) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFC7C7CC),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              '创建$category目标',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
            ),
            const SizedBox(height: 12),
            const Text(
              '首先，我们将在聊天中一起完善目标。我会问几个问题，准确了解你的目标。',
              style: TextStyle(fontSize: 16, color: Color(0xFF1F2937), height: 1.45),
            ),
            const SizedBox(height: 8),
            const Text(
              '目标设置后，我会在这里追踪你的进度。',
              style: TextStyle(fontSize: 16, color: Color(0xFF1F2937), height: 1.45),
            ),
            const SizedBox(height: 22),
            GestureDetector(
              onTap: () {
                state.createGoalFromCategory(category);
                Navigator.pop(ctx);
                state.setTab(0);
                state.sendChatMessage('我想创建一个「$category」方向的个人目标，请先问我几个关键问题一起拆解计划');
                showSamesoulToast(context, '已加入「目标 · 追踪」并在聊天中启动共创 · 亲密度 +10');
              },
              child: Container(
                width: double.infinity,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFF1D5BD6),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.chat_bubble_outline_rounded, size: 19, color: Colors.white),
                    SizedBox(width: 8),
                    Text(
                      '立即开始',
                      style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pool = state.showCompletedGoalsOnly
        ? state.museTrackedGoals.where((g) => g.completed).toList()
        : state.museTrackedGoals;
    final visibleGoals = state.showMoreTrackedGoals ? pool : pool.take(4).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
      children: [
        // 1. 绿色小圆点「● 追踪」分区（1:1 复刻截图 #8）
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white),
            boxShadow: SamesoulShadow.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(
                      color: Color(0xFFDCFCE7),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Container(
                      width: 8.5,
                      height: 8.5,
                      decoration: const BoxDecoration(
                        color: Color(0xFF16A34A),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    state.showCompletedGoalsOnly ? '已完成目标' : '追踪',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF16A34A)),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => _openCreateCategoryGoalSheet(context, '效率'),
                    child: const Icon(Icons.add_rounded, size: 22, color: Color(0xFF8E8E93)),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (visibleGoals.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('暂无已完成目标，勾选左侧方框即可归档完成。', style: SamesoulText.rowSubtitle),
                )
              else
                for (final g in visibleGoals)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: () {
                            state.toggleTrackedGoalDone(g.id);
                            showSamesoulToast(context, g.completed ? '🎉 目标已标记完成 · 亲密度 +5' : '已恢复追踪中');
                          },
                          child: Container(
                            width: 22,
                            height: 22,
                            margin: const EdgeInsets.only(top: 1),
                            decoration: BoxDecoration(
                              color: g.completed ? const Color(0xFF111111) : Colors.transparent,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: g.completed ? const Color(0xFF111111) : const Color(0xFFA1A1AA),
                                width: 1.8,
                              ),
                            ),
                            child: g.completed ? const Icon(Icons.check_rounded, size: 15, color: Colors.white) : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                g.title,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF111111),
                                  decoration: g.completed ? TextDecoration.lineThrough : null,
                                ),
                              ),
                              if (state.goalShowSubtitles) ...[
                                const SizedBox(height: 3),
                                Text(
                                  g.subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13.5, color: Color(0xFF71717A), height: 1.38),
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            state.setTab(0);
                            state.sendChatMessage('请汇报目标「${g.title}」的当前进度与下一步建议');
                          },
                          icon: const Icon(Icons.more_vert_rounded, size: 19, color: Color(0xFFA1A1AA)),
                        ),
                      ],
                    ),
                  ),

              if (pool.length > 4)
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => state.setShowMoreTrackedGoals(!state.showMoreTrackedGoals),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.drag_indicator_rounded, size: 18, color: Color(0xFF8E8E93)),
                        const SizedBox(width: 6),
                        Text(
                          state.showMoreTrackedGoals ? '收起部分项' : '显示更多',
                          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF8E8E93)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // 2. 创建目标 7 大分类（1:1 复刻截图 #9：健康 / 人际关系 / 金融 / 事业 / 兴趣 / 效率 / 其他）
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white),
            boxShadow: SamesoulShadow.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '创建目标',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
              ),
              const SizedBox(height: 10),
              for (final cat in _goalCategories)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openCreateCategoryGoalSheet(context, cat.$2),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
                    child: Row(
                      children: [
                        Icon(cat.$1, size: 22, color: const Color(0xFF8E8E93)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            cat.$2,
                            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: Color(0xFF111111)),
                          ),
                        ),
                        const Icon(Icons.add_rounded, size: 22, color: Color(0xFF8E8E93)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
