import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/samesoul_providers.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';
import '../me/me_screens.dart';
import '../work/work_screens.dart';
import 'add_to_chat_sheet.dart';
import 'briefing_edit_screen.dart';
import 'doubao_for_you_feed.dart';
import 'doubao_rich_outputs.dart';
import 'media_generation_widgets.dart';
import 'muse_feed_and_drawer.dart';

/// Tab 0：聊天主页（对齐豆包顶部居中悬浮形象胶囊 + 多方案交互式行程地图输出 + 回到底部 `↓` + 云电脑/Muse动态/点子/旁聊）
class ChatHomeTab extends ConsumerStatefulWidget {
  const ChatHomeTab({super.key});

  @override
  ConsumerState<ChatHomeTab> createState() => _ChatHomeTabState();
}

class _ChatHomeTabState extends ConsumerState<ChatHomeTab> {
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

  @override
  Widget build(BuildContext context) {
    final chatSlice = ref.watch(chatSessionProvider);
    final state = SamesoulScope.of(context);
    final theme = state.homeTheme;
    if (chatSlice.isStreamingTurn) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // 顶部导航栏：左 `=` 抽屉 + 正居中悬浮「小同」形象胶囊 + 右侧「旁聊」（无多余演示胶囊条遮挡）
          SizedBox(
            height: 76,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  left: 16,
                  top: 10,
                  child: MuseCircleMenuButton(
                    onTap: () => state.shellScaffoldKey.currentState?.openDrawer(),
                  ),
                ),
                const Positioned(
                  top: 4,
                  child: MuseFloatingAvatarBadge(),
                ),
                Positioned(
                  right: 14,
                  top: 13,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _TopActionPill(
                        label: '动态',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const MuseFeedScreen()),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _TopActionPill(
                        label: '旁聊',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const SideChatScreen()),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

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
    if (state.todayPrimaryView == 0) {
      return DoubaoForYouFeedView(
        onSwitchToBriefing: () => state.setTodayPrimaryView(1),
      );
    }

    final isEvening = state.briefPeriod == 'evening';

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('今日', style: SamesoulText.heroTitle),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => state.setTodayPrimaryView(0),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: const Text(
                              '✨ 猜你想要 ›',
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF0F6CF2)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    const Text('12月2日 星期三 · 上海晴空', style: SamesoulText.rowSubtitle),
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
    // 默认索引 1 使用截图同款豆包亮皇家蓝气泡 (#0F6CF2) + 纯白文字；若在「外观」选了其他色板则实时响应色板
    final isRoyalBlueUser = isUser && state.chatBubbleThemeIndex == 1;
    final userBg = isRoyalBlueUser ? const Color(0xFF0F6CF2) : swatchBg;
    final isLightTextOnUser = isRoyalBlueUser || (isUser && state.chatBubbleThemeIndex == 2);

    return Column(
      crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        if (msg.timeSeparator != null)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 8),
            child: Center(
              child: Text(
                msg.timeSeparator!,
                style: const TextStyle(fontSize: 12, color: Color(0xFF8E95A2), fontWeight: FontWeight.w500),
              ),
            ),
          ),

        // 1:1 复刻独立圆角图片 / 可播放视频气泡 & 折角文件附件气泡（如 `[MP4] 大女主.mp4 · 67 KB ↗`）
        if (msg.standaloneMedia != null)
          Align(
            alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
            child: GeneratedMediaChatCard(item: msg.standaloneMedia!),
          )
        else if (msg.fileAttachment != null && msg.text.isEmpty)
          Align(
            alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
            child: ChatFileAttachmentBubble(attachment: msg.fileAttachment!, isUser: isUser),
          )
        else if (!isUser && msg.isPendingThinking && msg.text.isEmpty)
          const Align(
            alignment: Alignment.centerLeft,
            child: _TypingDotsBubble(),
          )
        else
          Stack(
            clipBehavior: Clip.none,
            children: [
              Align(
                alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: GestureDetector(
            onLongPress: isUser
                ? null
                : () {
                    final preview = msg.text.replaceAll('\n', ' ').trim();
                    state.prepareQuoteChatDraft(
                      displayTitle: preview.length > 26 ? '${preview.substring(0, 26)}…' : preview,
                      fullContext: msg.text,
                      draftPrompt: '',
                    );
                    showSamesoulToast(context, '已引用该消息，可在输入框继续追问');
                  },
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.86),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 15, vertical: isUser ? 10.5 : 13),
                decoration: BoxDecoration(
                  color: isUser ? userBg : SamesoulColors.solidSurface.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(isUser ? 20 : 18),
                    topRight: Radius.circular(isUser ? 20 : 18),
                    bottomLeft: const Radius.circular(20),
                    bottomRight: Radius.circular(isUser ? 6 : 20),
                  ),
                  border: isUser ? null : Border.all(color: Colors.white.withValues(alpha: 0.9)),
                  boxShadow: SamesoulShadow.card,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1:1 复刻截图 3：蓝底用户气泡顶部的半透明竖线引用条（| # 我们的故事，从你的下一件事开始…）
                    if (msg.quotedText != null && msg.quotedText!.isNotEmpty) ...[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 2.2,
                            height: 14,
                            decoration: BoxDecoration(
                              color: isLightTextOnUser
                                  ? Colors.white.withValues(alpha: 0.56)
                                  : const Color(0xFF94A3B8),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              '${msg.quotedEmoji != null ? "${msg.quotedEmoji} " : ""}${msg.quotedText!}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.8,
                                fontWeight: FontWeight.w500,
                                color: isLightTextOnUser
                                    ? Colors.white.withValues(alpha: 0.78)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],

                    // 1:1 复刻截图顶部的「✦ 主动推送」灰字星芒标识（普通助手回复不挂任何工程标签或查看链路按钮）
                  if (msg.isProactivePush) ...[
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.auto_awesome_outlined, size: 14, color: Color(0xFF9CA3AF)),
                        SizedBox(width: 4),
                        Text(
                          '主动推送',
                          style: TextStyle(fontSize: 12.5, color: Color(0xFF9CA3AF), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ] else if (isUser && msg.tag != null) ...[
                    SamesoulBadge(msg.tag!),
                    const SizedBox(height: 6),
                  ],

                  _FormattedChatBodyText(
                    rawText: msg.isProactivePush
                        ? msg.text.replaceFirst('小周', state.userPreferredTitle)
                        : msg.text,
                    baseStyle: SamesoulText.body.copyWith(
                      fontSize: 15,
                      height: 1.52,
                      color: isLightTextOnUser
                          ? Colors.white
                          : (isUser ? theme.userBubbleTextColor : const Color(0xFF111827)),
                    ),
                    isLightOnDark: isLightTextOnUser,
                  ),

                  if (msg.richWidgetType != null)
                    DoubaoRichMessageAttachment(type: msg.richWidgetType!),

                  if (msg.sourceBadges.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final src in msg.sourceBadges)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECEEF2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              src,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF6B7280),
                                height: 1.2,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],

                  // 主动推送闭环反馈按钮（纯中性浅灰底深灰字，无突兀蓝字）
                  if (msg.isProactivePush) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            state.setProactivePushFeedback(msg, true);
                            showSamesoulToast(context, '已记录「有用」反馈 · 偏好记忆权重提升');
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                            decoration: BoxDecoration(
                              color: msg.feedbackState == 'useful' ? const Color(0xFFE5E7EB) : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  msg.feedbackState == 'useful' ? Icons.thumb_up_alt_rounded : Icons.thumb_up_off_alt_rounded,
                                  size: 16,
                                  color: msg.feedbackState == 'useful' ? const Color(0xFF111827) : const Color(0xFF4B5563),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '有用',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: msg.feedbackState == 'useful' ? FontWeight.w700 : FontWeight.w600,
                                    color: msg.feedbackState == 'useful' ? const Color(0xFF111827) : const Color(0xFF4B5563),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            state.setProactivePushFeedback(msg, false);
                            showSamesoulToast(context, '已记录「没用」 · 已写入防打扰观察规则');
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                            decoration: BoxDecoration(
                              color: msg.feedbackState == 'not_useful' ? const Color(0xFFE5E7EB) : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  msg.feedbackState == 'not_useful'
                                      ? Icons.thumb_down_alt_rounded
                                      : Icons.thumb_down_off_alt_rounded,
                                  size: 16,
                                  color: msg.feedbackState == 'not_useful' ? const Color(0xFF111827) : const Color(0xFF4B5563),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '没用',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: msg.feedbackState == 'not_useful' ? FontWeight.w700 : FontWeight.w600,
                                    color: msg.feedbackState == 'not_useful' ? const Color(0xFF111827) : const Color(0xFF4B5563),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  if (msg.actionLabel != null && onActionTap != null) ...[
                    const SizedBox(height: 9),
                    GestureDetector(
                      onTap: onActionTap,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              msg.actionLabel!,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF374151)),
                            ),
                            const SizedBox(width: 3),
                            const Icon(Icons.arrow_forward_rounded, size: 13, color: Color(0xFF374151)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ),
          ),
          ),
              // 1:1 复刻截图 1 & 3：用户气泡右下角悬浮「👍」贴纸反馈徽章
              if (msg.reactionEmoji != null)
                Positioned(
                  right: 2,
                  bottom: -11,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white, width: 1.5),
                      boxShadow: const [
                        BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2)),
                      ],
                    ),
                    child: Text(msg.reactionEmoji!, style: const TextStyle(fontSize: 13.5, height: 1.1)),
                  ),
                ),
            ],
          ),
        if (msg.reactionEmoji != null) const SizedBox(height: 8),
      ],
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
          color: highlight ? SamesoulColors.solidSurface : Colors.white.withValues(alpha: 0.72),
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

/// 1:1 复刻参考图左下角三圆点呼吸加载气泡（`• • •`）
class _TypingDotsBubble extends StatefulWidget {
  const _TypingDotsBubble();

  @override
  State<_TypingDotsBubble> createState() => _TypingDotsBubbleState();
}

class _TypingDotsBubbleState extends State<_TypingDotsBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1050))..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        color: SamesoulColors.solidSurface.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
        boxShadow: SamesoulShadow.card,
      ),
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) {
              final phase = ((_ctrl.value - i * 0.2) % 1.0 + 1.0) % 1.0;
              final active = phase < 0.5 ? (phase * 2) : ((1.0 - phase) * 2);
              final opacity = 0.32 + 0.62 * active;
              return Padding(
                padding: EdgeInsets.only(right: i == 2 ? 0 : 5.5),
                child: Opacity(
                  opacity: opacity.clamp(0.25, 1.0),
                  child: Container(
                    width: 6.8,
                    height: 6.8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF9CA3AF),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

/// 轻量内联富文本渲染：自动将 `**加粗**` 与 `` `行内代码` `` 渲染为真实排版样式，彻底消除裸露星号
class _FormattedChatBodyText extends StatelessWidget {
  const _FormattedChatBodyText({
    required this.rawText,
    required this.baseStyle,
    required this.isLightOnDark,
  });

  final String rawText;
  final TextStyle baseStyle;
  final bool isLightOnDark;

  @override
  Widget build(BuildContext context) {
    // 清理围栏代码块标记，保留可读正文
    final cleaned = rawText.replaceAll(RegExp(r'```[a-zA-Z]*\n?'), '').replaceAll('```', '');
    final spans = <InlineSpan>[];
    final tokenReg = RegExp(r'\*\*(.+?)\*\*|`([^`\n]+)`');
    int cursor = 0;

    for (final m in tokenReg.allMatches(cleaned)) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: cleaned.substring(cursor, m.start)));
      }
      if (m.group(1) != null) {
        spans.add(
          TextSpan(
            text: m.group(1),
            style: baseStyle.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (m.group(2) != null) {
        spans.add(
          TextSpan(
            text: m.group(2),
            style: baseStyle.copyWith(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
              backgroundColor: isLightOnDark
                  ? Colors.white.withValues(alpha: 0.18)
                  : const Color(0xFFF3F4F6),
            ),
          ),
        );
      }
      cursor = m.end;
    }
    if (cursor < cleaned.length) {
      spans.add(TextSpan(text: cleaned.substring(cursor)));
    }
    if (spans.isEmpty) {
      return Text(cleaned, style: baseStyle);
    }
    return RichText(
      text: TextSpan(style: baseStyle, children: spans),
    );
  }
}
