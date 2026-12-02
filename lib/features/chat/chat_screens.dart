import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';
import '../me/me_screens.dart';
import '../work/work_screens.dart';
import 'briefing_edit_screen.dart';
import 'doubao_rich_outputs.dart';
import 'muse_feed_and_drawer.dart';

/// Tab 0：聊天主页（对齐豆包顶部居中悬浮形象胶囊 + 多方案交互式行程地图输出 + 回到底部 `↓` + 云电脑/Muse动态/点子/旁聊）
class ChatHomeTab extends StatefulWidget {
  const ChatHomeTab({super.key});

  @override
  State<ChatHomeTab> createState() => _ChatHomeTabState();
}

class _ChatHomeTabState extends State<ChatHomeTab> {
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (!_scrollCtrl.hasClients) return;
    _scrollCtrl.animateTo(
      _scrollCtrl.position.maxScrollExtent,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleRoute(BuildContext context, SamesoulAppState state, String route) {
    switch (route) {
      case 'today_approval':
      case 'work_today':
        state.setTab(1);
      case 'task_sandbox':
      case 'work_tasks':
        state.setTaskViewMode(1);
      case 'mem_docs':
        state.setMemorySubTab(3);
      case 'mem_rec':
        state.setMemorySubTab(1);
      case 'mem_reports':
        state.setMemorySubTab(2);
      case 'skills_page':
      case 'me_cap':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SkillsMarketScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final theme = state.homeTheme;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // 顶部导航栏：左 `=` 抽屉 + 居中豆包/Muse 悬浮形象胶囊 + 右侧动态/点子/旁聊
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 14, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                MuseCircleMenuButton(
                  onTap: () => state.shellScaffoldKey.currentState?.openDrawer(),
                ),
                const Spacer(),
                const MuseFloatingAvatarBadge(),
                const Spacer(),
                _TopActionPill(
                  label: '📰 动态',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MuseFeedScreen()),
                  ),
                ),
                const SizedBox(width: 5),
                _TopActionPill(
                  label: '💡 点子',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MuseIdeasFullScreen()),
                  ),
                ),
                const SizedBox(width: 5),
                _TopActionPill(
                  label: '旁聊',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SideChatScreen()),
                  ),
                ),
              ],
            ),
          ),

          // 移动端高频入口 + 豆包「@云电脑」与「多方案行程地图」一键体验条
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _EntryQuickChip(
                  label: '💻 @云电脑',
                  highlight: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CloudComputerDetailScreen()),
                  ),
                ),
                const SizedBox(width: 8),
                _EntryQuickChip(
                  label: '🗺️ 行程地图',
                  onTap: () {
                    state.sendChatMessage('帮我生成周末两套周边一日游路线行程地图');
                    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
                  },
                ),
                const SizedBox(width: 8),
                _EntryQuickChip(
                  label: '🐍 云电脑贪吃蛇',
                  onTap: () {
                    state.sendChatMessage('@云电脑 帮我做个贪吃蛇小游戏，打开网页就能玩');
                    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
                  },
                ),
                const SizedBox(width: 8),
                _EntryQuickChip(
                  label: '💬 微信转发即记',
                  onTap: () {
                    state.simulateMobileEntry('wechat_forward');
                    showSamesoulToast(context, '模拟微信合并转发：已提取承诺并拟好草稿');
                    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
                  },
                ),
                const SizedBox(width: 8),
                _EntryQuickChip(
                  label: '🖼 截屏提待办',
                  onTap: () {
                    state.simulateMobileEntry('screenshot_todo');
                    showSamesoulToast(context, '模拟轻敲背面截屏：已核对妈妈忌口生成门禁单');
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),

          Expanded(
            child: Stack(
              children: [
                ListView(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                  children: [
                    for (final msg in state.chatMessages) ...[
                      ChatBubbleItem(
                        msg: msg,
                        theme: theme,
                        onActionTap: msg.actionRoute == null
                            ? null
                            : () => _handleRoute(context, state, msg.actionRoute!),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
                // 1:1 复刻豆包截图 1 底部居中的白色圆形回到底部「↓」悬浮按钮
                Positioned(
                  bottom: 6,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: GestureDetector(
                      onTap: _scrollToBottom,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.96),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                          boxShadow: const [
                            BoxShadow(color: Color(0x18000000), blurRadius: 8, offset: Offset(0, 2)),
                          ],
                        ),
                        child: const Icon(Icons.arrow_downward_rounded, size: 18, color: Color(0xFF111111)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tab 1：今日中枢（对齐 Today 独立日历中枢 + Samesoul 门禁审批 & 承诺账本）
class TodayHubTab extends StatelessWidget {
  const TodayHubTab({super.key});

  void _showDraftSheet(BuildContext context, String title, String draftText) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: SamesoulColors.solidSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SamesoulRadius.lg)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SamesoulBadge.blue('已完成 80% 预拟半成品 · 等你最后过目'),
            const SizedBox(height: 8),
            Text(title, style: SamesoulText.cardTitle),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F7FB),
                borderRadius: BorderRadius.circular(SamesoulRadius.md),
                border: Border.all(color: SamesoulColors.line),
              ),
              child: Text(draftText, style: SamesoulText.body),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SamesoulButton(
                    label: '复制草稿去微信/邮件发送',
                    primary: true,
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: draftText));
                      Navigator.pop(ctx);
                      showSamesoulToast(context, '草稿已复制，可直接去微信或邮箱粘贴');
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
    final state = SamesoulScope.of(context);
    final isEvening = state.briefPeriod == 'evening';

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('今日', style: SamesoulText.heroTitle),
                    SizedBox(height: 2),
                    Text('12月2日 星期三 · 上海晴空', style: SamesoulText.rowSubtitle),
                  ],
                ),
              ),
              SizedBox(
                width: 148,
                child: SamesoulSubTabs(
                  labels: const ['☀️ 早报', '🌙 晚报'],
                  selectedIndex: isEvening ? 1 : 0,
                  onSelected: (i) => state.setBriefPeriod(i == 0 ? 'morning' : 'evening'),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BriefingEditScreen()),
                ),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: SamesoulColors.solidSurface,
                    shape: BoxShape.circle,
                    boxShadow: SamesoulShadow.card,
                  ),
                  child: const Icon(Icons.edit_note_rounded, size: 21, color: SamesoulColors.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 早晚报主卡片（显示当前执行时间与「编辑简报 ›」直达 1:1 编辑页）
          SamesoulCard(
            color: SamesoulColors.brandBlueBg,
            borderColor: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SamesoulBadge.blue(
                      isEvening
                          ? '晚间简报 · ${state.eveningBriefSchedule}'
                          : '早间简报 · ${state.morningBriefSchedule}',
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const BriefingEditScreen()),
                      ),
                      child: const Text(
                        '编辑简报 ›',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: SamesoulColors.brandBlue),
                      ),
                    ),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: state.toggleBriefExpanded,
                      child: Text(
                        state.briefExpanded ? '收起' : '展开',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: SamesoulColors.secondaryInk),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (!state.briefExpanded)
                  Text(
                    isEvening ? '王经理报价草稿已就绪，自动日记已归档（点击展开）' : '把「周三 10:00 面试」写进日历...（点击展开）',
                    style: SamesoulText.description,
                  )
                else if (isEvening) ...[
                  const Text('今日承诺推进顺畅，注意今晚早点休息', style: SamesoulText.cardTitle),
                  const SizedBox(height: 6),
                  const Text(
                    '• 随身记录与微信转发已自动归入记忆文件夹\n• 昨晚睡眠 5 小时 40 分（HRV 42ms），建议 23:00 放下手机',
                    style: SamesoulText.body,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SamesoulButton(
                          label: '去记忆看自动日记',
                          primary: true,
                          onTap: () => state.setMemorySubTab(2),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SamesoulButton(
                          label: '查看云端盯机票',
                          onTap: () => state.setTaskViewMode(1),
                        ),
                      ),
                    ],
                  ),
                ] else if (state.briefDone) ...[
                  const Row(
                    children: [
                      Icon(Icons.check_circle_rounded, size: 18, color: SamesoulColors.memoryGreen),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text('早报核心日程已处理完毕 · 亲密度 +5', style: SamesoulText.rowTitle),
                      ),
                    ],
                  ),
                ] else ...[
                  const Text('把「周三 10:00 面试」写进系统日历，周一晚提醒准备？', style: SamesoulText.cardTitle),
                  const SizedBox(height: 4),
                  const Text('出处：与猎头李姐通话 · Sentinel 门禁已核对无冲突', style: SamesoulText.rowSubtitle),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SamesoulButton(
                          label: '确认写入',
                          primary: true,
                          onTap: () {
                            state.completeBrief();
                            showSamesoulToast(context, '已写入日历 · 亲密度 +5');
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      SamesoulButton(
                        label: '不用',
                        onTap: () {
                          state.completeBrief(dismissed: true);
                          showSamesoulToast(context, '已忽略 · Dreaming 已记入「提醒规则·观察中」');
                        },
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Sentinel 对外动作安全门禁（融合 Meta Muse）
          if (state.approvals.isNotEmpty) ...[
            const SamesoulSectionLabel('需要你点头（Sentinel 门禁 · 附 80% 预拟草稿）'),
            for (final ap in state.approvals) ...[
              SamesoulCard(
                color: ap.resolved ? SamesoulColors.okBg : SamesoulColors.warnBg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        SamesoulBadge.warn(ap.gateTag),
                        if (ap.resolved) const SamesoulBadge.ok('已放行'),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(ap.title, style: SamesoulText.rowTitle),
                    const SizedBox(height: 3),
                    Text(ap.source, style: SamesoulText.rowSubtitle),
                    if (ap.draftPreview != null && !ap.resolved) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(SamesoulRadius.sm),
                        ),
                        child: Text(ap.draftPreview!, style: const TextStyle(fontSize: 12.5, height: 1.45)),
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (ap.resolved)
                      Text(
                        '✓ ${ap.resolutionText}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: SamesoulColors.memoryGreen),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: SamesoulButton(
                              label: ap.gateTag.contains('对外') ? '复制草稿并标记已发' : '批准写入日历',
                              primary: true,
                              onTap: () {
                                if (ap.draftPreview != null && ap.gateTag.contains('对外')) {
                                  Clipboard.setData(ClipboardData(text: ap.draftPreview!));
                                }
                                state.resolveApproval(
                                  ap.id,
                                  ap.gateTag.contains('对外') ? '已复制草稿并放行外发 · 亲密度 +5' : '已通过门禁写入系统日历 · 亲密度 +5',
                                );
                                showSamesoulToast(context, '门禁已放行 · 亲密度 +5');
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          SamesoulButton(
                            label: '我自己改',
                            onTap: () => state.resolveApproval(ap.id, '已转交手动调整'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],

          const SizedBox(height: 6),
          const SamesoulSectionLabel('双向承诺账本（我答应的 / 对方答应的）'),
          SamesoulGroupedList(
            children: [
              for (final p in state.promises)
                SamesoulRow(
                  leading: GestureDetector(
                    onTap: () {
                      state.togglePromiseDone(p.id);
                      showSamesoulToast(context, p.done ? '已兑现承诺 · 亲密度 +5' : '已恢复为待跟进');
                    },
                    child: Icon(
                      p.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      size: 21,
                      color: p.done ? SamesoulColors.memoryGreen : SamesoulColors.mutedInk,
                    ),
                  ),
                  title: p.title,
                  subtitle: p.subtitle,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (p.draftText != null && !p.done) ...[
                        GestureDetector(
                          onTap: () => _showDraftSheet(context, p.title, p.draftText!),
                          child: const SamesoulBadge.blue('看草稿'),
                        ),
                        const SizedBox(width: 6),
                      ],
                      p.done
                          ? const SamesoulBadge.ok('已完成')
                          : (p.isMine ? const SamesoulBadge.warn('待兑现') : const SamesoulBadge('盯回信')),
                    ],
                  ),
                  onTap: p.draftText != null
                      ? () => _showDraftSheet(context, p.title, p.draftText!)
                      : () => state.togglePromiseDone(p.id),
                ),
            ],
          ),

          const SizedBox(height: 16),
          const SamesoulSectionLabel('今日节奏时间轴'),
          SamesoulGroupedList(
            children: [
              for (final slot in state.todayTimeline)
                SamesoulRow(
                  leading: Text(
                    slot.$1,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: SamesoulColors.brand),
                  ),
                  title: slot.$2,
                  trailing: SamesoulBadge(slot.$3),
                ),
            ],
          ),

          const SizedBox(height: 16),
          const SamesoulSectionLabel('后台已悄悄替你做完'),
          SamesoulGroupedList(
            children: [
              for (final c in state.completedItems)
                SamesoulRow(
                  title: c.$1,
                  subtitle: c.$2,
                  onTap: c.$3 == null ? null : () => state.setMemorySubTab(c.$3!),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 还原 Today 截图 #40 / #42：悬浮「新消息」点开后的半屏主动提醒与快捷导入浮窗！
void showProactiveQuickChatSheet(BuildContext context, SamesoulAppState state) {
  state.clearUnreadQuickAlert();
  final ctrl = TextEditingController();

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        void sendText(String val) {
          if (val.trim().isEmpty) return;
          state.sendQuickAlertReply(val);
          ctrl.clear();
          setSheetState(() {});
        }

        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 22),
                height: MediaQuery.sizeOf(ctx).height * 0.62,
                decoration: BoxDecoration(
                  gradient: state.homeTheme.canvasGradient,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border.all(color: Colors.white, width: 1.4),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.pop(ctx),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                              child: const Icon(Icons.close_rounded, size: 19),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              Navigator.pop(ctx);
                              state.setTab(1);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.88),
                                borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                              ),
                              child: Text(
                                '📄 首份简报 · 12月1日 >',
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: SamesoulColors.ink),
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              Navigator.pop(ctx);
                              state.setTab(0);
                            },
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                              child: const Icon(Icons.open_in_full_rounded, size: 17),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                        children: [
                          for (final m in state.quickAlertMessages) ...[
                            ChatBubbleItem(
                              msg: m,
                              theme: state.homeTheme,
                              onActionTap: m.actionRoute == null
                                  ? null
                                  : () {
                                      Navigator.pop(ctx);
                                      if (m.actionRoute == 'skills_page') {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(builder: (_) => const SkillsMarketScreen()),
                                        );
                                      } else {
                                        state.setTab(1);
                                      }
                                    },
                            ),
                            const SizedBox(height: 10),
                          ],
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _EntryQuickChip(
                                label: '✨ 我想导入一个 skill，你能帮我吗？',
                                highlight: true,
                                onTap: () => sendText('我想导入一个 skill，你能帮我吗？'),
                              ),
                              _EntryQuickChip(
                                label: '👍 帮我转成微信草稿发给王经理',
                                onTap: () => sendText('帮我转成微信轻链接草稿发给王经理'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                      padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                        boxShadow: SamesoulShadow.card,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: ctrl,
                              onSubmitted: sendText,
                              decoration: InputDecoration(
                                hintText: '直接回复${state.agentName}，或粘贴技能链接导入...',
                                hintStyle: const TextStyle(fontSize: 13.5, color: SamesoulColors.mutedInk),
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => sendText(ctrl.text),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: const BoxDecoration(color: SamesoulColors.primary, shape: BoxShape.circle),
                              child: const Icon(Icons.arrow_upward_rounded, size: 17, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 顶部露出的吉祥物徽章（复刻截图 #40 / #42 的灵动感）
              Positioned(
                top: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                    boxShadow: SamesoulShadow.card,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SamesoulMascotAvatar(size: 24),
                      const SizedBox(width: 6),
                      Text(
                        '${state.agentName} >',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ],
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

class ChatBubbleItem extends StatelessWidget {
  const ChatBubbleItem({required this.msg, required this.theme, this.onActionTap, super.key});
  final ChatMessage msg;
  final HomeTheme theme;
  final VoidCallback? onActionTap;

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final isUser = msg.isUser;
    final swatchBg = SamesoulAppState.museChatSwatchColors[state.chatBubbleThemeIndex];
    final userBg = state.chatBubbleThemeIndex == 1 ? theme.userBubbleBackgroundColor : swatchBg;
    final isDarkUserBubble = isUser && state.chatBubbleThemeIndex == 2;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.84),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
          decoration: BoxDecoration(
            color: isUser ? userBg : SamesoulColors.solidSurface.withValues(alpha: 0.92),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(isUser ? 18 : 6),
              topRight: Radius.circular(isUser ? 6 : 18),
              bottomLeft: const Radius.circular(18),
              bottomRight: const Radius.circular(18),
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.85)),
            boxShadow: SamesoulShadow.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (msg.tag != null) ...[
                isUser ? SamesoulBadge(msg.tag!) : SamesoulBadge.blue(msg.tag!),
                const SizedBox(height: 6),
              ],
              Text(
                msg.text,
                style: SamesoulText.body.copyWith(
                  color: isDarkUserBubble ? Colors.white : (isUser ? theme.userBubbleTextColor : SamesoulColors.ink),
                ),
              ),
              if (msg.richWidgetType != null)
                DoubaoRichMessageAttachment(type: msg.richWidgetType!),
              if (msg.actionLabel != null && onActionTap != null) ...[
                const SizedBox(height: 9),
                GestureDetector(
                  onTap: onActionTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
                    decoration: BoxDecoration(
                      color: SamesoulColors.brandBlueBg,
                      borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          msg.actionLabel!,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: SamesoulColors.brandBlue),
                        ),
                        const SizedBox(width: 3),
                        const Icon(Icons.arrow_forward_rounded, size: 13, color: SamesoulColors.brandBlue),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TopActionPill extends StatelessWidget {
  const _TopActionPill({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
        decoration: BoxDecoration(
          color: SamesoulColors.solidSurface.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(SamesoulRadius.pill),
          border: Border.all(color: Colors.white),
        ),
        child: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _EntryQuickChip extends StatelessWidget {
  const _EntryQuickChip({required this.label, required this.onTap, this.highlight = false});
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: highlight ? SamesoulColors.solidSurface : Colors.white.withValues(alpha: 0.66),
          borderRadius: BorderRadius.circular(SamesoulRadius.pill),
          border: Border.all(color: Colors.white),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
            color: highlight ? SamesoulColors.brand : SamesoulColors.ink,
          ),
        ),
      ),
    );
  }
}

/// 二级页：无痕旁聊
class SideChatScreen extends StatefulWidget {
  const SideChatScreen({super.key, this.title = '旁聊：帮我挑个周末餐厅'});
  final String title;

  @override
  State<SideChatScreen> createState() => _SideChatScreenState();
}

class _SideChatScreenState extends State<SideChatScreen> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send(SamesoulAppState state) {
    if (_controller.text.trim().isEmpty) return;
    state.sendSideChatMessage(_controller.text);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    return SamesoulGradientScaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: SamesoulText.cardTitle),
            const Text('无痕沙盒 · 随便问琐事不污染你的记忆文件夹', style: TextStyle(fontSize: 11.5, color: SamesoulColors.secondaryInk)),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final msg in state.sideChatMessages) ...[
                  ChatBubbleItem(msg: msg, theme: state.homeTheme),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 12),
                SamesoulCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '💡 替朋友查东西或随口比价时，过程对话不会写入长期记忆，避免 AI 把别人的需求误记成你的习惯。',
                        style: SamesoulText.rowSubtitle,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: SamesoulButton(
                              label: '结束并仅把结论存入记忆',
                              primary: true,
                              onTap: () {
                                Navigator.of(context).pop();
                                showSamesoulToast(context, '旁聊结论已存入「偏好与工具配置」文件夹');
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          SamesoulButton(
                            label: '阅后即焚',
                            onTap: () {
                              Navigator.of(context).pop();
                              showSamesoulToast(context, '已无痕关闭，未写入任何记忆');
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                  boxShadow: SamesoulShadow.card,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        onSubmitted: (_) => _send(state),
                        decoration: const InputDecoration(
                          hintText: '在无痕旁聊里继续说...',
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _send(state),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(color: SamesoulColors.primary, shape: BoxShape.circle),
                        child: const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 17),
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

/// 二级页：主动点子
class IdeasScreen extends StatelessWidget {
  const IdeasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    return SamesoulGradientScaffold(
      appBar: AppBar(title: Text('${state.agentName}想到的点子', style: SamesoulText.cardTitle)),
      body: ListView(
        padding: const EdgeInsets.all(SamesoulSpacing.page),
        children: [
          const Text('零授权门槛排最前 · 点「不用」将自动通过 Dreaming 写入提醒规则', style: SamesoulText.rowSubtitle),
          const SizedBox(height: 14),
          for (final idea in state.ideas) ...[
            SamesoulCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(idea['title']!, style: SamesoulText.rowTitle),
                  const SizedBox(height: 4),
                  Text(idea['meta']!, style: SamesoulText.rowSubtitle),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SamesoulButton(
                          label: idea['cta']!,
                          primary: true,
                          onTap: () {
                            final act = idea['action']!;
                            Navigator.of(context).pop();
                            if (act == 'space') {
                              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SpaceCreateScreen()));
                            } else if (act == 'schedule') {
                              state.toggleSchedule('daily_evening');
                              showSamesoulToast(context, '已开启 23:00 睡眠轻提醒守护');
                            } else {
                              state.simulateMobileEntry(act);
                              showSamesoulToast(context, '已在对话流演示高频投喂效果');
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      SamesoulButton(
                        label: '不用',
                        ghost: true,
                        onTap: () {
                          state.dismissIdea(idea['id']!, idea['title']!);
                          showSamesoulToast(context, '已记住 · 已加入「提醒规则 · 观察中」');
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
