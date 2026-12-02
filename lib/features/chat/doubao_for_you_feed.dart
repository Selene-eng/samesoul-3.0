import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';
import 'muse_feed_and_drawer.dart';

/// 1:1 对齐豆包（小豆App）截图 1、2、4、5：《猜你想要 · 关心的事，我会替你留意着》主动推荐流
class DoubaoForYouFeedView extends StatelessWidget {
  const DoubaoForYouFeedView({
    super.key,
    required this.onSwitchToBriefing,
  });

  final VoidCallback onSwitchToBriefing;

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final hasBriefAlert = !state.briefDone || state.pendingApprovalCount > 0;

    return Container(
      color: Colors.white,
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            // 主滚动内容流
            ListView(
              padding: const EdgeInsets.fromLTRB(20, 74, 20, 36),
              children: [
                // 标题区：猜你想要 + 关心的事，我会替你留意着
                const Text(
                  '猜你想要',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111111),
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  '关心的事，我会替你留意着',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF8A9099),
                  ),
                ),
                const SizedBox(height: 18),

                // 推荐流列表项
                for (int i = 0; i < state.forYouFeedItems.length; i++) ...[
                  _ForYouItemTile(item: state.forYouFeedItems[i]),
                  if (i < state.forYouFeedItems.length - 1)
                    const Padding(
                      padding: EdgeInsets.only(left: 38, top: 18, bottom: 18),
                      child: Divider(height: 1, thickness: 0.8, color: Color(0xFFF0F2F5)),
                    ),
                ],

                const SizedBox(height: 28),
                const Center(
                  child: Text(
                    '暂无更多内容',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF9CA3AF),
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),

            // 顶部居中悬浮吉祥物徽章 + 右侧「今日简报」一键切换胶囊
            Positioned(
              top: 6,
              left: 16,
              right: 16,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(width: 88),
                  Expanded(
                    child: Center(
                      child: GestureDetector(
                        onTap: () => showInviteFriendsBonusSheet(context, state),
                        child: const MuseFloatingAvatarBadge(),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 88,
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: GestureDetector(
                          onTap: onSwitchToBriefing,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4F6FA),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: const Color(0xFFE5E7EB)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (hasBriefAlert)
                                  Container(
                                    width: 6,
                                    height: 6,
                                    margin: const EdgeInsets.only(right: 4),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF0F6CF2),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                const Text(
                                  '今日简报',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF374151),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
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

class _ForYouItemTile extends StatelessWidget {
  const _ForYouItemTile({required this.item});
  final ForYouFeedItem item;

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final effectiveTitle = item.title.replaceAll('小同', state.agentName);
    final effectiveBody = item.body.replaceAll('小同', state.agentName);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 左侧 26x26 彩色拟物小图标
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: SizedBox(
            width: 26,
            height: 26,
            child: Center(
              child: Text(
                item.emoji,
                style: const TextStyle(fontSize: 19, height: 1.1),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),

        // 右侧主内容列
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                effectiveTitle,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111111),
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                item.timeAgo,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF9CA3AF),
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 8),

              // 正文段落 + 行内浅灰圆角标签（1:1 复刻截图 5「六步设置 / 手机远程 / 汉化争议」）
              RichText(
                text: TextSpan(
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.56,
                    color: Color(0xFF1F2329),
                  ),
                  children: [
                    TextSpan(text: effectiveBody),
                    if (item.inlineTags.isNotEmpty) const TextSpan(text: '  '),
                    for (final tag in item.inlineTags)
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Container(
                          margin: const EdgeInsets.only(right: 6, top: 2, bottom: 2),
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F3F5),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            tag,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF6B7280),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // 可选 156x156 3D 风格角色姿态插画卡（1:1 复刻截图 1 & 2 四张插画卡片）
              if (item.illustrationPose != null) ...[
                const SizedBox(height: 12),
                ForYouPoseIllustrationCard(
                  pose: item.illustrationPose!,
                  agentName: state.agentName,
                ),
              ],

              const SizedBox(height: 13),

              // 底部操作栏：左侧浅蓝胶囊「💬 推荐追问词」 + 右侧「👍 / 👎」反馈图标
              Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      state.prepareQuoteChatDraft(
                        emoji: item.emoji,
                        displayTitle: effectiveTitle,
                        fullContext: effectiveBody,
                        draftPrompt: item.ctaDraftPrompt,
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF4FF),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 15,
                            color: Color(0xFF0F6CF2),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            item.ctaLabel,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F6CF2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      state.setForYouItemFeedback(item.id, true);
                      showSamesoulToast(context, '已点赞 · 后续在「猜你想要」多为你留意同类内容');
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Icon(
                        item.feedbackState == 'like'
                            ? Icons.thumb_up_alt_rounded
                            : Icons.thumb_up_off_alt_rounded,
                        size: 19,
                        color: item.feedbackState == 'like'
                            ? const Color(0xFF0F6CF2)
                            : const Color(0xFF8E95A2),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      state.setForYouItemFeedback(item.id, false);
                      showSamesoulToast(context, '已记录不感兴趣 · Dreaming 已降低此类推荐权重');
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Icon(
                        item.feedbackState == 'dislike'
                            ? Icons.thumb_down_alt_rounded
                            : Icons.thumb_down_off_alt_rounded,
                        size: 19,
                        color: item.feedbackState == 'dislike'
                            ? SamesoulColors.danger
                            : const Color(0xFF8E95A2),
                      ),
                    ),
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

/// 1:1 复刻截图 1 & 2 四款方形圆角灰底角色插画卡（挥手打招呼 / 调色盘指南针 / 打电话比OK / 手捧黄礼盒）
class ForYouPoseIllustrationCard extends StatelessWidget {
  const ForYouPoseIllustrationCard({
    super.key,
    required this.pose,
    required this.agentName,
  });

  final String pose;
  final String agentName;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 158,
      height: 158,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFF5F6F8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFECEEF2), width: 0.9),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 柔和立体光晕底衬
          Positioned(
            bottom: -18,
            child: Container(
              width: 118,
              height: 82,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF0F6CF2).withValues(alpha: 0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // 核心角色形象（深色圆领T恤 + 灵动虚拟伙伴头部）
          Positioned(
            bottom: -6,
            right: pose == 'gift' ? 18 : 14,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 头部与柔和光感立体外圈
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFFF8F2), Color(0xFFF2E6DC)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: const SamesoulMascotAvatar(size: 54),
                ),
                // 黑色圆领上衣躯干（对齐截图角色黑色 T 恤视觉语言）
                Transform.translate(
                  offset: const Offset(0, -4),
                  child: Container(
                    width: 78,
                    height: 58,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF262930), Color(0xFF14161A)],
                      ),
                      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                    ),
                    alignment: Alignment.topCenter,
                    child: Container(
                      width: 26,
                      height: 7,
                      margin: const EdgeInsets.only(top: 2),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF5EFE8),
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 各姿态专属 3D 悬浮道具层
          if (pose == 'wave') ...[
            const Positioned(left: 22, top: 28, child: _FloatingPropChip('✨', size: 19)),
            const Positioned(left: 16, top: 56, child: _FloatingPropChip('❤️', size: 17)),
            const Positioned(left: 38, top: 36, child: _FloatingPropChip('👋', size: 28)),
            Positioned(
              left: 16,
              bottom: 22,
              child: _DualChatBubbleProp(),
            ),
          ] else if (pose == 'compass') ...[
            const Positioned(left: 14, top: 34, child: _FloatingPropChip('🎨', size: 28)),
            Positioned(left: 44, top: 14, child: _DualChatBubbleProp(compact: true)),
            Positioned(
              left: 22,
              bottom: 14,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFFE5E7EB), Color(0xFFCBD5E1)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: const Text('🧭', style: TextStyle(fontSize: 24)),
              ),
            ),
          ] else if (pose == 'phone_ok') ...[
            const Positioned(right: 12, top: 44, child: _FloatingPropChip('📞', size: 25)),
            Positioned(
              left: 24,
              bottom: 24,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.07),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Text('👌', style: TextStyle(fontSize: 24)),
              ),
            ),
          ] else if (pose == 'gift') ...[
            Positioned(
              left: 16,
              bottom: 18,
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFDF4D), Color(0xFFF59E0B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: const Text('🎁', style: TextStyle(fontSize: 34)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FloatingPropChip extends StatelessWidget {
  const _FloatingPropChip(this.emoji, {required this.size});
  final String emoji;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text(emoji, style: TextStyle(fontSize: size, height: 1.0));
  }
}

class _DualChatBubbleProp extends StatelessWidget {
  const _DualChatBubbleProp({this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: compact ? 42 : 46,
      height: compact ? 28 : 32,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 7, vertical: compact ? 3 : 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.07), blurRadius: 4, offset: const Offset(0, 2)),
                ],
              ),
              child: const Text('•••', style: TextStyle(fontSize: 9, color: Color(0xFF94A3B8), fontWeight: FontWeight.w900)),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 7, vertical: compact ? 3 : 4),
              decoration: BoxDecoration(
                color: const Color(0xFF60A5FA),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(color: const Color(0xFF3B82F6).withValues(alpha: 0.25), blurRadius: 4, offset: const Offset(0, 2)),
                ],
              ),
              child: const Text('••', style: TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w900)),
            ),
          ),
        ],
      ),
    );
  }
}

/// 邀请好友获得更多额度半屏弹窗（响应截图 2：「成功邀请1位好友使用App，就能获得2400额度」）
void showInviteFriendsBonusSheet(BuildContext context, SamesoulAppState state) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1D5DB),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text('🎁', style: TextStyle(fontSize: 26)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '邀请好友获得更多额度',
                        style: TextStyle(fontSize: 18.5, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '每成功邀请 1 位好友使用 ${state.agentName}，双方各得 2400 额度',
                        style: SamesoulText.rowSubtitle,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('我的专属邀请码', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                        const SizedBox(height: 4),
                        Text(
                          state.userInviteCode,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF0F6CF2), letterSpacing: 0.8),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '已成功邀请 ${state.invitedFriendsCount} 位好友 · 累计获赠 +${state.bonusQuotaEarned} 额度',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: state.userInviteCode));
                      showSamesoulToast(context, '✓ 邀请码 ${state.userInviteCode} 已复制');
                    },
                    child: const Text('复制邀请码'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SamesoulButton(
                    label: '💬 让${state.agentName}写句邀请文案',
                    primary: true,
                    onTap: () {
                      Navigator.pop(ctx);
                      state.prepareQuoteChatDraft(
                        emoji: '🎁',
                        displayTitle: '邀请好友获得更多额度',
                        fullContext: '成功邀请1位好友使用${state.agentName}App，就能获得2400额度。',
                        draftPrompt: '帮我写句邀请文案',
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                SamesoulButton(
                  label: '模拟好友注册 (+2400)',
                  onTap: () {
                    state.claimSimulateInviteBonus();
                    setModalState(() {});
                    showSamesoulToast(context, '🎉 好友已绑定邀请码，获赠 +2400 额度！');
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
