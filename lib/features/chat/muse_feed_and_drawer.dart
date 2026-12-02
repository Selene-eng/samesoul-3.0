import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';
import '../me/family_and_mall_screens.dart';
import '../me/me_screens.dart';
import '../work/work_screens.dart';
import 'chat_screens.dart';

/// 1:1 复刻 Muse 截图 #12：左上角 `=` 圆形浮动菜单按钮
class MuseCircleMenuButton extends StatelessWidget {
  const MuseCircleMenuButton({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: SamesoulShadow.card,
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 15, height: 1.9, decoration: BoxDecoration(color: const Color(0xFF111111), borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 4.5),
            Container(width: 15, height: 1.9, decoration: BoxDecoration(color: const Color(0xFF111111), borderRadius: BorderRadius.circular(2))),
          ],
        ),
      ),
    );
  }
}

/// 1:1 复刻 Muse 截图 #1–#6 / #19–#25：顶部居中呼吸动画虚拟形象 + 双态白色胶囊（小同 / 正在连接）
class MuseFloatingAvatarBadge extends StatefulWidget {
  const MuseFloatingAvatarBadge({super.key});

  @override
  State<MuseFloatingAvatarBadge> createState() => _MuseFloatingAvatarBadgeState();
}

class _MuseFloatingAvatarBadgeState extends State<MuseFloatingAvatarBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final sizePx = switch (state.avatarSizeOption) {
      '小' => 36.0,
      '中' => 42.0,
      _ => 48.0,
    };

    return GestureDetector(
      onTap: () {
        state.toggleMuseConnectingState();
      },
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final dy = state.liveAvatarEnabled ? (_ctrl.value - 0.5) * 3.0 : 0.0;
          return Transform.translate(
            offset: Offset(0, dy),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: sizePx,
                  height: sizePx,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFF5EFE8),
                    border: Border.all(color: Colors.white, width: 2.5),
                    boxShadow: SamesoulShadow.card,
                  ),
                  alignment: Alignment.center,
                  child: SamesoulMascotAvatar(size: sizePx - 8),
                ),
                Transform.translate(
                  offset: const Offset(0, -6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                      boxShadow: const [
                        BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2)),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          state.agentName,
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
                        ),
                        if (state.museConnectingState)
                          const Text(
                            '正在连接',
                            style: TextStyle(fontSize: 10, color: Color(0xFF8E8E93), fontWeight: FontWeight.w500),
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
}

/// 1:1 复刻 Muse 截图 #12：左侧全局导航抽屉（选项卡 + 创建空间 + 旁聊 + 底部设置/搜索/新对话三联栏）
class SamesoulMuseDrawer extends StatelessWidget {
  const SamesoulMuseDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);

    return Drawer(
      width: 308,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. 顶部品牌名
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 18, 12),
              child: Row(
                children: [
                  Text(
                    state.agentName,
                    style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: Color(0xFF111111)),
                  ),
                  const SizedBox(width: 8),
                  const SamesoulBadge.blue('Samesoul 3.0'),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 8, top: 4),
                    child: Text('选项卡', style: TextStyle(fontSize: 12, color: Color(0xFF8E8E93), fontWeight: FontWeight.w600)),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(left: 8, top: 2, bottom: 8),
                    child: Text('你可以点选快速切换核心工作区', style: TextStyle(fontSize: 13, color: Color(0xFF6E6E73))),
                  ),

                  _DrawerNavItem(
                    icon: Icons.chat_bubble_outline_rounded,
                    activeIcon: Icons.chat_bubble_rounded,
                    label: '主聊天',
                    selected: state.activeTab == 0,
                    onTap: () {
                      Navigator.pop(context);
                      state.setTab(0);
                    },
                  ),
                  _DrawerNavItem(
                    icon: Icons.explore_outlined,
                    activeIcon: Icons.explore_rounded,
                    label: '猜你想要',
                    selected: state.activeTab == 1 && state.todayPrimaryView == 0,
                    onTap: () {
                      Navigator.pop(context);
                      state.setTodayPrimaryView(0);
                      state.setTab(1);
                    },
                  ),
                  _DrawerNavItem(
                    icon: Icons.newspaper_outlined,
                    activeIcon: Icons.newspaper_rounded,
                    label: '动态',
                    selected: false,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MuseFeedScreen()));
                    },
                  ),
                  _DrawerNavItem(
                    icon: Icons.lightbulb_outline_rounded,
                    activeIcon: Icons.lightbulb_rounded,
                    label: '点子',
                    selected: false,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MuseIdeasFullScreen()));
                    },
                  ),
                  _DrawerNavItem(
                    icon: Icons.check_box_outlined,
                    activeIcon: Icons.check_box_rounded,
                    label: '目标',
                    selected: state.activeTab == 2 && state.taskLibraryMode == 2,
                    onTap: () {
                      Navigator.pop(context);
                      state.setTaskViewMode(2);
                    },
                  ),
                  _DrawerNavItem(
                    icon: Icons.widgets_outlined,
                    activeIcon: Icons.widgets_rounded,
                    label: '记忆与资源库',
                    selected: state.activeTab == 3,
                    onTap: () {
                      Navigator.pop(context);
                      state.setTab(3);
                    },
                  ),
                  _DrawerNavItem(
                    icon: Icons.maps_home_work_outlined,
                    activeIcon: Icons.maps_home_work_rounded,
                    label: '家庭空间 & 硬件商城',
                    selected: false,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FamilySpaceScreen()));
                    },
                  ),

                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1, color: Color(0xFFEAECEF)),
                  ),

                  // 2. 创建空间（1:1 复刻截图 #12 蓝色圆角方底 + 图标 + 说明文案）
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SpaceCreateScreen()));
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1D5BD6),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            '创建空间',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF1D5BD6)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(8, 2, 8, 8),
                    child: Text(
                      '打造你的专属应用。为你关注的内容添加新空间，并植入常驻值班专家。',
                      style: TextStyle(fontSize: 13, color: Color(0xFF6E6E73), height: 1.4),
                    ),
                  ),
                  for (final sp in state.spaces)
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      leading: Text(sp.emoji, style: const TextStyle(fontSize: 18)),
                      title: Text(sp.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      subtitle: Text(sp.goalTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => SpaceDetailScreen(spaceId: sp.id)));
                      },
                    ),

                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1, color: Color(0xFFEAECEF)),
                  ),

                  // 3. 旁聊（Side Chats）
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('旁聊', style: TextStyle(fontSize: 12, color: Color(0xFF8E8E93), fontWeight: FontWeight.w600)),
                        GestureDetector(
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SideChatScreen()));
                          },
                          child: const Text('+ 新旁聊', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1D5BD6))),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    leading: const Icon(Icons.forum_outlined, size: 18, color: Color(0xFF6E6E73)),
                    title: const Text('帮我挑个周末安静的本帮菜', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
                    subtitle: const Text('无痕沙盒进行中 · 点击继续', style: TextStyle(fontSize: 11.5, color: Color(0xFF8E8E93))),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SideChatScreen()));
                    },
                  ),
                ],
              ),
            ),

            // 4. 抽屉底部三联栏（1:1 复刻截图 #12：左齿轮设置 + 中胶囊搜索 + 右新建对话）
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FullSettingsScreen()));
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF2F2F7),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.settings_outlined, size: 21, color: Color(0xFF111111)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        Navigator.pop(context);
                        state.setTab(3);
                        showSamesoulToast(context, '已跳转至记忆库，可点击右上角「搜索」检索全量档案');
                      },
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F2F7),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.search_rounded, size: 19, color: Color(0xFF111111)),
                            SizedBox(width: 8),
                            Text('搜索', style: TextStyle(fontSize: 15, color: Color(0xFF8E8E93))),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const SideChatScreen(title: '新发起的旁聊对话')),
                      );
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF2F2F7),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.edit_square, size: 19, color: Color(0xFF111111)),
                    ),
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

class _DrawerNavItem extends StatelessWidget {
  const _DrawerNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFEAECEF) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(selected ? activeIcon : icon, size: 21, color: const Color(0xFF111111)),
              const SizedBox(width: 13),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: const Color(0xFF111111),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 1:1 复刻 Muse 截图 #1–#7：《动态》(Feed) + 右上角滑块《动态版块说明》暗色提示词编辑器 + 内嵌横向柱状图表卡
class MuseFeedScreen extends StatelessWidget {
  const MuseFeedScreen({super.key});

  void _openFeedInstructionDarkModal(BuildContext context, SamesoulAppState state) {
    final ctrl = TextEditingController(text: state.museFeedInstructionPrompt);

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final hasChanged = ctrl.text.trim() != state.museFeedInstructionPrompt.trim() && ctrl.text.trim().isNotEmpty;

          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1C1C1E),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFF2C2C2E)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '动态版块说明',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '你的动态版块由以下指示驱动。你对此提示做出的任何编辑都将应用于今后的动态版块帖子。',
                          style: TextStyle(fontSize: 14, color: Color(0xFF9E9E9E), height: 1.45),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Divider(height: 1, color: Color(0xFF2C2C2E)),
                        ),
                        TextField(
                          controller: ctrl,
                          maxLines: 5,
                          onChanged: (_) => setModalState(() {}),
                          style: const TextStyle(fontSize: 16, color: Colors.white, height: 1.5),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.pop(ctx),
                          child: Container(
                            height: 48,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1C1C1E),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              '取消',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: hasChanged
                              ? () {
                                  state.updateMuseFeedPrompt(ctrl.text);
                                  Navigator.pop(ctx);
                                  showSamesoulToast(context, '动态版块指示已更新，后续帖子将按新偏好生成 · 亲密度 +5');
                                }
                              : null,
                          child: Container(
                            height: 48,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: hasChanged ? const Color(0xFF1D5BD6) : const Color(0xFF1C1C1E),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '保存',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: hasChanged ? Colors.white : const Color(0xFF5A5A5E),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SafeArea(
            child: Column(
              children: [
                // 顶部 Muse 悬浮导航栏（返回 + 居中呼吸虚拟形象胶囊 + 右侧双滑块「动态版块说明」）
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFFE5E7EB)),
                            boxShadow: SamesoulShadow.card,
                          ),
                          child: const Icon(Icons.arrow_back_ios_new_rounded, size: 17, color: Color(0xFF111111)),
                        ),
                      ),
                      const MuseFloatingAvatarBadge(),
                      GestureDetector(
                        onTap: () => _openFeedInstructionDarkModal(context, state),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFFE5E7EB)),
                            boxShadow: SamesoulShadow.card,
                          ),
                          child: const Icon(Icons.tune_rounded, size: 20, color: Color(0xFF111111)),
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
                    children: [
                      const Text(
                        '动态',
                        style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Color(0xFF111111)),
                      ),
                      const SizedBox(height: 16),

                      for (final post in state.museFeedPosts) ...[
                        _MuseFeedPostRow(
                          post: post,
                          onLike: () => state.toggleFeedPostReaction(post.id, isLike: true),
                          onDislike: () => state.toggleFeedPostReaction(post.id, isLike: false),
                          onDiscuss: () {
                            Navigator.pop(context);
                            state.setTab(0);
                            state.sendChatMessage(
                              post.isProactiveAction && post.actionPrompt != null
                                  ? post.actionPrompt!
                                  : '聊聊刚才动态里的「${post.title}」，对我的当前安排有什么建议？',
                            );
                          },
                          onInfo: () => showSamesoulToast(context, '📌 推荐依据：${post.sourceInfo}'),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 18),
                          child: Divider(height: 1, color: Color(0xFFEAECEF)),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MuseFeedPostRow extends StatelessWidget {
  const _MuseFeedPostRow({
    required this.post,
    required this.onLike,
    required this.onDislike,
    required this.onDiscuss,
    required this.onInfo,
  });

  final MuseFeedPost post;
  final VoidCallback onLike;
  final VoidCallback onDislike;
  final VoidCallback onDiscuss;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 左侧 3D 质感圆角微缩图标栏
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: post.iconBg,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(post.iconEmoji, style: const TextStyle(fontSize: 22)),
        ),
        const SizedBox(width: 14),

        // 右侧正文 + 图表/配图 + 互动底栏
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                post.title,
                style: const TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111111),
                  height: 1.32,
                ),
              ),
              const SizedBox(height: 6),
              RichText(
                text: TextSpan(
                  style: const TextStyle(fontSize: 15, color: Color(0xFF1F2937), height: 1.5),
                  children: [
                    if (post.leadText.isNotEmpty) TextSpan(text: post.leadText),
                    if (post.linkText != null)
                      TextSpan(
                        text: post.linkText,
                        style: const TextStyle(
                          color: Color(0xFF1D5BD6),
                          decoration: TextDecoration.underline,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    TextSpan(text: post.tailText),
                  ],
                ),
              ),

              // 配图横幅（如现金管理图片卡）
              if (post.photoBannerTitle != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: post.photoColors ?? const [Color(0xFF1E293B), Color(0xFF334155)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.photoBannerTitle!,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      if (post.photoBannerSubtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          post.photoBannerSubtitle!,
                          style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.85)),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              // 1:1 复刻截图 #4 & #5 内嵌横向柱状对比图表卡
              if (post.chartBars != null && post.chartTitle != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.chartTitle!,
                        style: const TextStyle(fontSize: 12.5, color: Color(0xFF6B7280), fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 10),
                      for (final bar in post.chartBars!) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 78,
                                child: Text(
                                  bar.label,
                                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF6B7280)),
                                ),
                              ),
                              Expanded(
                                child: Container(
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3F4F6),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: bar.ratio.clamp(0.06, 1.0),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: bar.isHighlightBlack ? const Color(0xFF111111) : const Color(0xFFBDBDBD),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 56,
                                child: Text(
                                  bar.valueText,
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: bar.isHighlightBlack ? FontWeight.w800 : FontWeight.w600,
                                    color: const Color(0xFF111111),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),
              // 底部操作栏：👍  👎  💬 讨论 / 🪄 立即开始  |  时间  ⓘ
              Row(
                children: [
                  GestureDetector(
                    onTap: onLike,
                    child: Icon(
                      post.liked ? Icons.thumb_up_alt_rounded : Icons.thumb_up_off_alt_rounded,
                      size: 19,
                      color: post.liked ? const Color(0xFF1D5BD6) : const Color(0xFF111111),
                    ),
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: onDislike,
                    child: Icon(
                      post.disliked ? Icons.thumb_down_alt_rounded : Icons.thumb_down_off_alt_rounded,
                      size: 19,
                      color: post.disliked ? SamesoulColors.danger : const Color(0xFF111111),
                    ),
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: onDiscuss,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          post.isProactiveAction ? Icons.auto_fix_high_rounded : Icons.chat_bubble_outline_rounded,
                          size: 18,
                          color: const Color(0xFF111111),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          post.isProactiveAction ? '立即开始' : '讨论',
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (post.timeLabel.isNotEmpty) ...[
                    Text(post.timeLabel, style: const TextStyle(fontSize: 13, color: Color(0xFF8E8E93))),
                    const SizedBox(width: 8),
                  ],
                  GestureDetector(
                    onTap: onInfo,
                    child: const Icon(Icons.info_outline_rounded, size: 18, color: Color(0xFF111111)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 1:1 复刻 Muse 截图 #19–#24：5 大分区全屏《点子》(Ideas) 页
class MuseIdeasFullScreen extends StatelessWidget {
  const MuseIdeasFullScreen({super.key});

  static const List<(String section, List<(String emoji, Color bg, String title, String subtitle, String prompt)>)> _sections = [
    (
      '点子',
      [
        (
          '✉️',
          Color(0xFFFEF3C7),
          '连上 Gmail，我帮你分出要紧的邮件',
          '连一次 Gmail，立刻跑第一轮分诊，把订阅邮件和提醒静音，只留下一份按轻重排好的短清单。',
          '帮我分诊 Gmail 收件箱，只保留紧急必回邮件清单',
        ),
        (
          '🥗',
          Color(0xFFDCFCE7),
          '今天定下健康目标，第一步我来挑',
          '不用先选减重、运动还是睡眠。说一声开始，我可以把目标定成第一周：规律吃饭、每天散步、七天后给你一份复盘。',
          '帮我制定第一周轻量健康习惯目标：规律吃饭与餐后散步',
        ),
        (
          '📱',
          Color(0xFFE0E7FF),
          '回一句话，我帮你定下外部聊天桥接法',
          '把官方应用直连与云端桥接两条安全方案并排摆出来并给推荐，按官方流程一步步带你走。',
          '帮我对比微信与 Telegram 消息桥接方案并给出安全接入步骤',
        ),
        (
          '💬',
          Color(0xFFDBEAFE),
          '微信桥报错攒起来时，我可以重启它',
          '当轮询报错在 15 分钟内攒到 10 条时自动重启恢复，重启成功不打扰你，只有登录掉了才通知你。',
          '开启微信消息桥接异常自动自愈守护',
        ),
      ],
    ),
    (
      '财务管理',
      [
        (
          '⚡',
          Color(0xFFFEF9C3),
          '核对近期水电阶梯账单，寻找更优惠套餐方案',
          '根据你的真实峰谷用电情况对比套餐细则，找出异常飙升月份与省钱空间。',
          '帮我核对近期水电燃气账单并分析峰谷套餐节省方案',
        ),
        (
          '✂️',
          Color(0xFFF3F4F6),
          '我可以帮你找出并取消那些忘了关掉的订阅',
          '扫描收件箱与扣费记录，查找每项连续包月订阅，在下次自动续费前提醒取消不需要的项目。',
          '帮我排查所有自动续费订阅并挑出近期未使用的项目',
        ),
        (
          '💰',
          Color(0xFFFFEDD5),
          '设置一个储蓄目标，偏离计划时提醒削减哪些开支',
          '结合月度固定支出与冲动消费类别，在不降低生活品质的前提下守住储蓄进度。',
          '帮我设定 3–6 个月应急储蓄目标并开启超支温柔提醒',
        ),
      ],
    ),
    (
      '购物与生活寻宝',
      [
        (
          '🏷️',
          Color(0xFFFCE7F3),
          '如果你购买的商品降价了，我可以帮你盯退差价',
          '持续留意近期大额订单价格波动，发现符合价保条件时第一时间提醒一键申请退差。',
          '帮我监控近期电子产品与家电订单的价格保护退差机会',
        ),
        (
          '🛒',
          Color(0xFFE0F2FE),
          '告诉我要买什么，找到最受好评且价格最优惠的版本',
          '阅读真实长测点评、剔除水军软文并横向对比平台到手价，直接给你最优解。',
          '帮我做一份真实用户口碑与全网历史低价对比报告',
        ),
        (
          '🎁',
          Color(0xFFFEF3C7),
          '为家人与好友准备一份不重样的节日礼物清单',
          '结合人物页里的忌口、爱好与过往送礼记录，按预算生成贴心礼单并追踪物流。',
          '结合妈妈与好友档案帮我生成 12 月生日与节日礼物清单',
        ),
      ],
    ),
    (
      '健康与健身',
      [
        (
          '🔗',
          Color(0xFFFEE2E2),
          '告诉我你想改掉的习惯，我会在触发时机到来前提醒你',
          '比如熬夜刷手机或下午过量咖啡，先找出触发场景，再用温和替代动作提前干预。',
          '帮我改掉晚上 11 点后刷手机熬夜的习惯，制定睡前触发干预',
        ),
        (
          '🥗',
          Color(0xFFDCFCE7),
          '拍下你的餐食，我会帮你记录热量与营养均衡度',
          '拍照发进聊天即可自动估算碳水、蛋白质与油脂比例，不苛求精确克重也能轻松坚持。',
          '开启拍照记饮食营养与热量估算工作流',
        ),
      ],
    ),
    (
      '更多点子',
      [
        (
          '🎸',
          Color(0xFFFFEDD5),
          '告诉我你必看的演出，门票开售第一时间提醒抢购',
          '关注巡演排期与开票倒计时，结合你的日程空档与预算提前锁好场次。',
          '帮我盯盘近期上海演唱会与话剧放票开售时间',
        ),
        (
          '📍',
          Color(0xFFFEE2E2),
          '醒来即可了解附近新开的安静餐厅和周末展览',
          '筛选符合你口味与妈妈免辣偏好的新店、免费看展与周末路线，每条均附真实出处。',
          '推荐本周末上海静安附近新开的安静餐厅与展览',
        ),
        (
          '✈️',
          Color(0xFFE0E7FF),
          '我会追踪你的航班动态，延误或登机口变更立刻提醒',
          '转发航旅确认信息即可后台静默盯盘，无变化绝不打扰，有延误同步备选改签方案。',
          '开启行程航班延误与登机口变更自动追踪',
        ),
        (
          '🧳',
          Color(0xFFCCFBF1),
          '我可以查找、比价并管理你的行程预订：机票、酒店与租车',
          '告诉我目的地与时间窗口，一次排清最优航班衔接与高评分安静酒店。',
          '帮我规划下一次出差/旅行的机票与酒店比价方案',
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFFCFCFC),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFFE5E7EB)),
                            boxShadow: SamesoulShadow.card,
                          ),
                          child: const Icon(Icons.arrow_back_ios_new_rounded, size: 17, color: Color(0xFF111111)),
                        ),
                      ),
                      const MuseFloatingAvatarBadge(),
                      const SizedBox(width: 42),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 36),
                    children: [
                      for (final sec in _sections) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 14),
                          child: Text(
                            sec.$1,
                            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Color(0xFF111111)),
                          ),
                        ),
                        for (final item in sec.$2) ...[
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              Navigator.pop(context);
                              state.setTab(0);
                              state.sendChatMessage(item.$5);
                              showSamesoulToast(context, '💡 已将点子派发给${state.agentName}开始执行');
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: item.$2,
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(item.$1, style: const TextStyle(fontSize: 25)),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.$3,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF111111),
                                            height: 1.32,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          item.$4,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            color: Color(0xFF66686B),
                                            height: 1.45,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Divider(height: 1, color: Color(0xFFE9EAEC)),
                        ],
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
