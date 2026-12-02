import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/providers/samesoul_providers.dart';
import '../core/state/app_state.dart';
import '../core/theme/samesoul_theme.dart';
import '../features/chat/agent_trace_and_gateway_screen.dart';
import '../features/chat/chat_screens.dart';
import '../features/chat/doubao_rich_outputs.dart';
import '../features/chat/muse_feed_and_drawer.dart';
import '../features/me/me_screens.dart';
import '../features/memory/memory_screens.dart';
import '../features/work/work_screens.dart';
import '../shared/widgets/samesoul_widgets.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  final TextEditingController _dockInputCtrl = TextEditingController();
  final FocusNode _dockFocusNode = FocusNode();
  bool _hasInputText = false;
  int _lastSeenDraftRev = 0;

  @override
  void initState() {
    super.initState();
    _dockInputCtrl.addListener(() {
      final has = _dockInputCtrl.text.trim().isNotEmpty;
      if (has != _hasInputText) {
        setState(() => _hasInputText = has);
      }
    });
  }

  @override
  void dispose() {
    _dockInputCtrl.dispose();
    _dockFocusNode.dispose();
    super.dispose();
  }

  void _submitDock(SamesoulAppState state) {
    final txt = _dockInputCtrl.text.trim();
    if (txt.isEmpty) return;
    final prevTab = state.activeTab;
    state.submitUniversalInput(txt);
    _dockInputCtrl.clear();
    if (prevTab == 3) {
      showSamesoulToast(context, '已写入记忆文件夹 · 亲密度 +2');
    } else if (prevTab == 2) {
      showSamesoulToast(context, '已创建云端沙盒任务 · 亲密度 +10');
    } else if (prevTab == 4) {
      showSamesoulToast(context, '已同步规则或技能配置');
    }
  }

  void _openPlusFeedSheet(BuildContext context, SamesoulAppState state) {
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
            Text('投喂给${state.agentName}（移动端高频入口）', style: SamesoulText.cardTitle),
            const SizedBox(height: 4),
            const Text('无需手动选分类，截图、微信记录、闪念语音丢进来自动归档', style: SamesoulText.rowSubtitle),
            const SizedBox(height: 14),
            SamesoulGroupedList(
              children: [
                SamesoulRow(
                  leading: const Icon(Icons.desktop_windows_rounded, color: Color(0xFF1D6FE8)),
                  title: '调用 @云电脑（Linux 24h 在线）',
                  subtitle: '做降噪耳机对比表、深度调研文档、写网页小游戏',
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const CloudComputerDetailScreen()),
                    );
                  },
                ),
                SamesoulRow(
                  leading: const Icon(Icons.chat_rounded, color: Color(0xFF16A34A)),
                  title: '模拟微信服务号「转发即记」',
                  subtitle: '群消息合并转发，秒提承诺账本与回复草稿',
                  onTap: () {
                    Navigator.pop(ctx);
                    state.simulateMobileEntry('wechat_forward');
                    showSamesoulToast(context, '已解析微信转发记录 · 承诺 +1');
                  },
                ),
                SamesoulRow(
                  leading: const Icon(Icons.crop_free_rounded, color: SamesoulColors.brandBlue),
                  title: '发送相册截图 / 轻敲手机背面分享',
                  subtitle: '小红书餐厅收藏、机票账单自动核对家人忌口与日程',
                  onTap: () {
                    Navigator.pop(ctx);
                    state.simulateMobileEntry('screenshot_todo');
                    showSamesoulToast(context, '已解析截图并生成今日门禁确认卡');
                  },
                ),
                SamesoulRow(
                  leading: const Icon(Icons.headphones_rounded, color: Color(0xFF4F46E5)),
                  title: '耳机 / 锁屏 5 秒闪念语音',
                  subtitle: '一句话同时派发待办提醒与云端低价机票盯盘',
                  onTap: () {
                    Navigator.pop(ctx);
                    state.simulateMobileEntry('voice_flash');
                    showSamesoulToast(context, '闪念一语双办：待办 + 云端盯盘已启动');
                  },
                ),
                SamesoulRow(
                  leading: const Icon(Icons.palette_outlined, color: Color(0xFFEC4899)),
                  title: 'AI 生成图片 / 治愈插画',
                  subtitle: '多轮追问画风或一句话直出，自动归档至「资料库 · 影音内容」',
                  onTap: () {
                    Navigator.pop(ctx);
                    state.setTab(0);
                    state.sendChatMessage('生成个图片');
                  },
                ),
                SamesoulRow(
                  leading: const Icon(Icons.movie_creation_outlined, color: Color(0xFF7C3AED)),
                  title: 'AI 生成动态短视频',
                  subtitle: '支持大女主古装、街头慢镜头等主题，支持对话流内直接播放',
                  onTap: () {
                    Navigator.pop(ctx);
                    state.setTab(0);
                    state.sendChatMessage('生成个视频');
                  },
                ),
                SamesoulRow(
                  leading: const Icon(Icons.upload_file_rounded, color: Color(0xFFD97706)),
                  title: '上传文档至记忆文件夹',
                  subtitle: '支持 PDF / 表格 / Markdown，自动建立本地索引',
                  onTap: () {
                    Navigator.pop(ctx);
                    state.addNoteToFolder('mf_about', '新上传参考资料.md', '通过底部快捷入口上传的个人参考资料，已挂载记忆范围锁。');
                    state.addUploadedDoc('新上传参考资料.md', '通过底部快捷入口上传的个人参考资料，已挂载记忆范围锁。');
                    state.setMemorySubTab(0);
                    showSamesoulToast(context, '文档已存入记忆文件夹与资料库 · 亲密度 +2');
                  },
                ),
                SamesoulRow(
                  leading: const Icon(Icons.hub_outlined, color: Color(0xFF0F6CF2)),
                  title: 'Agent 模型与输入输出链路配置',
                  subtitle: '${state.hasLiveLlmGateway ? "已接入云端模型网关" : "五维输入 · Tool Calling · 四维输出"}（专属称呼：${state.userPreferredTitle}）',
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AgentModelGatewayScreen()),
                    );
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
    final nav = ref.watch(navigationProvider);
    final state = ref.watch(samesoulRootStateProvider);
    if (_lastSeenDraftRev != nav.inputDraftRevision) {
      _lastSeenDraftRev = nav.inputDraftRevision;
      final draft = nav.pendingInputDraft ?? '';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _dockInputCtrl.value = TextEditingValue(
          text: draft,
          selection: TextSelection.collapsed(offset: draft.length),
        );
        _dockFocusNode.requestFocus();
      });
    }
    final width = MediaQuery.sizeOf(context).width;
    final showDesktopSideRails = width >= 1080;

    final tabViews = IndexedStack(
      index: state.activeTab,
      children: const [
        ChatHomeTab(),
        TodayHubTab(),
        WorkTab(),
        MemoryTab(),
        MeTab(),
      ],
    );

    final centerCanvas = Stack(
      children: [
        // 主内容区（底部预留悬浮底座安全高度 154px）
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 142),
            child: tabViews,
          ),
        ),

        // 悬浮「新消息 >」胶囊 + 底部一体化万用输入五栏底座（1:1 还原截图 #01–#26 精髓）
        Positioned(
          left: 12,
          right: 12,
          bottom: 10,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 悬浮新消息提醒胶囊（点击弹出 #40/#42 半屏吉祥物露头浮窗）
                GestureDetector(
                  onTap: () => showProactiveQuickChatSheet(context, state),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 9),
                    padding: const EdgeInsets.fromLTRB(8, 5, 11, 5),
                    decoration: BoxDecoration(
                      color: SamesoulColors.solidSurface.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                      border: Border.all(color: Colors.white, width: 1.2),
                      boxShadow: const [
                        BoxShadow(color: Color(0x160F172A), blurRadius: 14, offset: Offset(0, 4)),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            const SamesoulMascotAvatar(size: 22),
                            if (state.hasUnreadQuickAlert)
                              Positioned(
                                right: -2,
                                top: -2,
                                child: Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: SamesoulColors.brandBlue,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 6),
                        Text(
                          state.hasUnreadQuickAlert ? '新消息' : '${state.agentName}在线',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: SamesoulColors.ink,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(Icons.chevron_right_rounded, size: 15, color: SamesoulColors.secondaryInk),
                      ],
                    ),
                  ),
                ),

                // 一体化悬浮白色底座（上层动态输入框 + 下层 5 栏导航）
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  decoration: BoxDecoration(
                    color: SamesoulColors.solidSurface.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(SamesoulRadius.dock),
                    border: Border.all(color: Colors.white, width: 1.2),
                    boxShadow: SamesoulShadow.floatingDock,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 上层常驻动态输入框（支持截图 3 引用卡片条 `| 🎁 邀请好友获得更多额度 ✕` + 左 📷 拍照 + 右 ((•)) 实时语音 & ⊕ 加号 & 皇家蓝 ↑ 发送）
                      Container(
                        padding: EdgeInsets.fromLTRB(
                          8,
                          state.pendingChatQuote != null ? 8 : 3,
                          8,
                          3,
                        ),
                        decoration: BoxDecoration(
                          color: state.pendingChatQuote != null ? Colors.white : const Color(0xFFF3F5F9),
                          borderRadius: BorderRadius.circular(state.pendingChatQuote != null ? 20 : SamesoulRadius.pill),
                          border: state.pendingChatQuote != null
                              ? Border.all(color: const Color(0xFFE5E7EB))
                              : null,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (state.pendingChatQuote != null) ...[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(6, 2, 4, 6),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 2.4,
                                      height: 15,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFCBD5E1),
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (state.pendingChatQuote!.emoji != null) ...[
                                      Text(
                                        state.pendingChatQuote!.emoji!,
                                        style: const TextStyle(fontSize: 15),
                                      ),
                                      const SizedBox(width: 5),
                                    ],
                                    Expanded(
                                      child: Text(
                                        state.pendingChatQuote!.displayTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13.2,
                                          color: Color(0xFF64748B),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: state.clearPendingChatQuote,
                                      child: Container(
                                        width: 22,
                                        height: 22,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFF1F5F9),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.close_rounded, size: 14, color: Color(0xFF64748B)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Divider(height: 1, thickness: 0.7, color: Color(0xFFF1F5F9)),
                              const SizedBox(height: 2),
                            ],
                            Row(
                              children: [
                                if (state.pendingChatQuote == null)
                                  InkWell(
                                    borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                                    onTap: () {
                                      state.setTab(0);
                                      state.simulateMobileEntry('screenshot_todo');
                                      showSamesoulToast(context, '📷 已识图提取菜单/账单信息并自动核对家人忌口');
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Icon(Icons.camera_alt_outlined, size: 21, color: Color(0xFF111111)),
                                    ),
                                  )
                                else
                                  const SizedBox(width: 4),
                                Expanded(
                                  child: TextField(
                                    controller: _dockInputCtrl,
                                    focusNode: _dockFocusNode,
                                    textInputAction: TextInputAction.send,
                                    onSubmitted: (_) => _submitDock(state),
                                    style: const TextStyle(fontSize: 14.5, color: SamesoulColors.ink),
                                    decoration: InputDecoration(
                                      hintText: state.dockInputHint,
                                      hintStyle: const TextStyle(fontSize: 14, color: SamesoulColors.mutedInk),
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                                    ),
                                  ),
                                ),
                                if (_hasInputText)
                                  GestureDetector(
                                    onTap: () => _submitDock(state),
                                    child: Container(
                                      width: 30,
                                      height: 30,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF0F6CF2),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.arrow_upward_rounded, size: 17, color: Colors.white),
                                    ),
                                  )
                                else ...[
                                  InkWell(
                                    borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                                    onTap: () {
                                      state.simulateMobileEntry('voice_flash');
                                      showSamesoulToast(context, '🎙 实时语音对话（${state.selectedVoiceName}）：5秒闪念已拆解待办');
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(color: const Color(0xFF111111), width: 1.6),
                                        ),
                                        child: const Icon(Icons.graphic_eq_rounded, size: 14, color: Color(0xFF111111)),
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                                    onTap: () => _openPlusFeedSheet(context, state),
                                    child: const Padding(
                                      padding: EdgeInsets.all(4),
                                      child: Icon(Icons.add_circle_outline_rounded, size: 24, color: Color(0xFF111111)),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),

                      // 下层 5 栏主导航（聊天 · 发现/今日 · 任务 · 记忆 · 小同）
                      Row(
                        children: [
                          _DockTabItem(
                            label: '聊天',
                            icon: Icons.chat_bubble_outline_rounded,
                            activeIcon: Icons.chat_bubble_rounded,
                            selected: state.activeTab == 0,
                            onTap: () => state.setTab(0),
                          ),
                          _DockTabItem(
                            label: state.todayPrimaryView == 0 ? '推荐' : '今日',
                            icon: Icons.article_outlined,
                            activeIcon: Icons.article_rounded,
                            selected: state.activeTab == 1,
                            showBlueDot: !state.briefDone || state.pendingApprovalCount > 0,
                            onTap: () => state.setTab(1),
                          ),
                          _DockTabItem(
                            label: '任务',
                            icon: Icons.checklist_rounded,
                            activeIcon: Icons.checklist_rounded,
                            selected: state.activeTab == 2,
                            onTap: () => state.setTab(2),
                          ),
                          _DockTabItem(
                            label: '记忆',
                            icon: Icons.auto_awesome_outlined,
                            activeIcon: Icons.auto_awesome_rounded,
                            selected: state.activeTab == 3,
                            showBlueDot: state.showMemoryGuideCard,
                            onTap: () => state.setTab(3),
                          ),
                          _DockTabItem(
                            label: state.agentName,
                            customIcon: const SamesoulMascotAvatar(size: 22),
                            selected: state.activeTab == 4,
                            onTap: () => state.setTab(4),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(gradient: state.homeTheme.canvasGradient),
      child: Scaffold(
        key: state.shellScaffoldKey,
        drawer: const SamesoulMuseDrawer(),
        backgroundColor: Colors.transparent,
        body: showDesktopSideRails
            ? Row(
                children: [
                  const Spacer(),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: centerCanvas,
                  ),
                  const SizedBox(width: 20),
                  SizedBox(
                    width: 310,
                    child: _DesktopCompanionRail(state: state),
                  ),
                  const Spacer(),
                ],
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: centerCanvas,
                ),
              ),
      ),
    );
  }
}

class _DockTabItem extends StatelessWidget {
  const _DockTabItem({
    required this.label,
    this.icon,
    this.activeIcon,
    this.customIcon,
    required this.selected,
    required this.onTap,
    this.showBlueDot = false,
  });

  final String label;
  final IconData? icon;
  final IconData? activeIcon;
  final Widget? customIcon;
  final bool selected;
  final VoidCallback onTap;
  final bool showBlueDot;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? SamesoulColors.ink : SamesoulColors.mutedInk;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFEDF2FA) : Colors.transparent,
                borderRadius: BorderRadius.circular(SamesoulRadius.pill),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  customIcon ??
                      Icon(
                        selected ? (activeIcon ?? icon) : icon,
                        size: 21,
                        color: fg,
                      ),
                  if (showBlueDot)
                    Positioned(
                      right: -4,
                      top: -2,
                      child: Container(
                        width: 6.5,
                        height: 6.5,
                        decoration: const BoxDecoration(
                          color: SamesoulColors.brandBlue,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 宽屏桌面伴随侧栏：实时展示亲密度进度、Sentinel 门禁、云端沙盒与高频入口快捷测试
class _DesktopCompanionRail extends StatelessWidget {
  const _DesktopCompanionRail({required this.state});
  final SamesoulAppState state;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: ListView(
          children: [
            SamesoulCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const SamesoulMascotAvatar(size: 28),
                          const SizedBox(width: 8),
                          Text('${state.agentName}实时脉搏', style: SamesoulText.cardTitle),
                        ],
                      ),
                      SamesoulBadge.blue('默契 ${state.intimacyScore} 分'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                    child: LinearProgressIndicator(
                      value: (state.intimacyScore / 1500).clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: SamesoulColors.fill,
                      valueColor: const AlwaysStoppedAnimation(SamesoulColors.brandBlue),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text('距离下一阶「相伴 (1,500分)」还差一步', style: SamesoulText.rowSubtitle),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SamesoulCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SamesoulSectionLabel(
                    'Sentinel 门禁 (${state.pendingApprovalCount})',
                    actionText: '去今日',
                    onAction: () => state.setTab(1),
                  ),
                  if (state.pendingApprovalCount == 0)
                    const Text('✓ 所有对外消息与日历写入均已确认', style: SamesoulText.rowSubtitle)
                  else
                    for (final ap in state.approvals.where((a) => !a.resolved))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('• ${ap.title}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SamesoulCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SamesoulSectionLabel(
                    '云端沙盒运行中 (${state.sandboxTasks.where((t) => t.active).length})',
                    actionText: '看定时',
                    onAction: () => state.setTaskViewMode(1),
                  ),
                  for (final t in state.sandboxTasks.where((e) => e.active).take(3))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('🟢 ${t.title}', style: const TextStyle(fontSize: 12.5)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SamesoulCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SamesoulSectionLabel('快捷预览跳转'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      SamesoulButton(
                        label: '首次注册引导',
                        onTap: () => state.setShowOnboarding(true),
                      ),
                      SamesoulButton(
                        label: '重置演示数据',
                        onTap: () {
                          state.resetDemoData();
                          showSamesoulToast(context, '演示数据已恢复初始态');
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
    );
  }
}
