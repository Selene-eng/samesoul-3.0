import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';
import '../chat/agent_trace_and_gateway_screen.dart';
import '../chat/doubao_for_you_feed.dart';
import '../chat/doubao_rich_outputs.dart';
import 'agent_control_and_share_screens.dart';
import 'family_and_mall_screens.dart';
import 'muse_settings_screens.dart';
import 'skill_management_widgets.dart';
import '../personal/personal_features_screen.dart';

/// Tab 4：小同主页与配置中枢（完整对齐《设备》《连接应用：本机·7/云端·68/其他设备·24》《亲密度》《连接聊天工具》《技能与专家》《完整设置》）
class MeTab extends StatelessWidget {
  const MeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final activeRulesCount = state.rules.where((r) => r.category != 'observing' && r.enabled).length;
    final observingCount = state.rules.where((r) => r.category == 'observing').length;
    final modeLabel = switch (state.thinkingMode) {
      'fast' => '快速（响应速度优先）',
      'performance' => '性能（旗舰模型 + 云电脑）',
      _ => '平衡（自动选用合适模型）',
    };

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFC3D5EC), Color(0xFFDCE7F5), Color(0xFFF2E2CE)],
          stops: [0.0, 0.50, 1.0],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            // ==================== 1. 沉浸式全出血猫咪头图 + 发光星座亲密度胶囊（1:1 复刻截图 104136） ====================
            Stack(
              children: [
                CompanionHeroHeader(state: state),
                Positioned(
                  top: 8,
                  left: 16,
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const FullSettingsScreen()),
                    ),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.78),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white),
                      ),
                      child: const Icon(Icons.settings_outlined, size: 19, color: Color(0xFF111111)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // ==================== 2. 横向微倾手账式 AI 第一人称观察日记卡片流（1:1 复刻截图 104136） ====================
            SizedBox(
              height: 272,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                itemCount: state.companionDiaries.length,
                itemBuilder: (context, idx) {
                  final d = state.companionDiaries[idx];
                  final tilt = idx.isEven ? -0.022 : 0.020;
                  return Padding(
                    padding: const EdgeInsets.only(right: 14),
                    child: Transform.rotate(
                      angle: tilt,
                      child: GestureDetector(
                        onTap: () => CompanionDiaryListScreen.showDiaryDetailModal(
                          context,
                          weekday: d.weekday,
                          dayNum: d.dayNum,
                          title: d.title,
                          content: d.content,
                        ),
                        child: Container(
                          width: 256,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6F8FB).withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(color: Colors.white, width: 1.2),
                            boxShadow: const [
                              BoxShadow(color: Color(0x100F172A), blurRadius: 16, offset: Offset(0, 6)),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              DiaryCalendarFlipBadge(weekday: d.weekday, dayNum: d.dayNum),
                              const SizedBox(height: 14),
                              Text(
                                d.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF111111),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Expanded(
                                child: Text(
                                  d.content.replaceAll('\n\n', ''),
                                  maxLines: 6,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.8,
                                    height: 1.48,
                                    color: Color(0xFF5E6673),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),

            // ==================== 3. 居中「查看所有日记 ›」入口（推入截图 104135 日记列表页） ====================
            Center(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CompanionDiaryListScreen()),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '查看所有日记',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: Color(0xFF1F2329)),
                      ),
                      SizedBox(width: 2),
                      Icon(Icons.chevron_right_rounded, size: 19, color: Color(0xFF8E939D)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),

            // ==================== 4. 下滑展开的家庭空间 / 硬件商城 / 能力中枢 ====================
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

          // 2.5 对齐 WorkBuddy 左下角「Buddy加油站」：小同加油站 · 每日可领 100 积分
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(SamesoulRadius.md),
              border: Border.all(color: Colors.white, width: 1.2),
              boxShadow: SamesoulShadow.card,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${state.agentName}加油站', style: SamesoulText.rowTitle),
                      const SizedBox(height: 3),
                      RichText(
                        text: TextSpan(
                          style: const TextStyle(fontSize: 12.5, color: SamesoulColors.secondaryInk),
                          children: [
                            const TextSpan(text: '每日可领 '),
                            TextSpan(
                              text: '100',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: state.dailyStationClaimed ? SamesoulColors.mutedInk : const Color(0xFF16A34A),
                              ),
                            ),
                            const TextSpan(text: ' 积分（可抵扣官方硬件商城订单与亲密度成长）'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () {
                    final ok = state.claimDailyStationPoints();
                    showSamesoulToast(
                      context,
                      ok ? '🎉 领取成功！亲密度积分 +100' : '今日 100 积分已领取，明天再来吧',
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                    decoration: BoxDecoration(
                      color: state.dailyStationClaimed ? const Color(0xFFE5E7EB) : const Color(0xFF181B20),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      state.dailyStationClaimed ? '今日已领' : '立即领取',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: state.dailyStationClaimed ? SamesoulColors.mutedInk : Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2.5 核心双子星醒目入口卡：🏡 家庭空间 + 🛍️ 官方硬件商城
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const FamilySpaceScreen()),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFFF7ED), Color(0xFFFFEDD5)],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white, width: 1.4),
                      boxShadow: SamesoulShadow.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.9),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              alignment: Alignment.center,
                              child: const Text('🏡', style: TextStyle(fontSize: 19)),
                            ),
                            SamesoulBadge(
                              '${state.familyMembers.length}位家人',
                              bg: Colors.white.withValues(alpha: 0.9),
                              fg: const Color(0xFFC2410C),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Text('家庭空间', style: SamesoulText.cardTitle),
                        const SizedBox(height: 3),
                        const Text(
                          '家人捎话 · 健康可见授权 · 共享提醒',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: Color(0xFF9A3412), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const HardwareMallScreen()),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white, width: 1.4),
                      boxShadow: SamesoulShadow.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.9),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              alignment: Alignment.center,
                              child: const Text('🛍️', style: TextStyle(fontSize: 19)),
                            ),
                            SamesoulBadge.blue(
                              state.mallCartTotalCount > 0 ? '购物车 ${state.mallCartTotalCount}' : '积分减¥50',
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Text('官方硬件商城', style: SamesoulText.cardTitle),
                        const SizedBox(height: 3),
                        const Text(
                          'AI录音吊坠/卡 · 智能戒指 · 声纹音箱',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: Color(0xFF1E40AF), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          const SamesoulSectionLabel('记忆 · 相册 · 语音'),
          SamesoulGroupedList(children: [
            SamesoulRow(
              leading: const Icon(Icons.auto_stories_outlined, color: SamesoulColors.brandBlue),
              title: 'Samesoul记忆、记忆相册与录音手记',
              subtitle: '管理保存的记忆、照片原件与录音',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PersonalFeaturesScreen(baseUrl: state.backendBaseUrl))),
            ),
            SamesoulRow(
              leading: const Icon(Icons.graphic_eq, color: SamesoulColors.brandBlue),
              title: '声纹识别',
              subtitle: '登记、识别与删除声纹档案',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PersonalFeaturesScreen(baseUrl: state.backendBaseUrl, initialIndex: 2))),
            ),
            SamesoulRow(
              leading: const Icon(Icons.hearing_outlined, color: SamesoulColors.brandBlue),
              title: '唤醒词设置',
              subtitle: '设置唤醒词，测试转写文本匹配',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PersonalFeaturesScreen(baseUrl: state.backendBaseUrl, initialIndex: 1))),
            ),
          ]),
          const SizedBox(height: 16),

          // 3. 家庭、商城、设备、专家·技能·连接器、连接应用、聊天工具、提醒规则
          const SamesoulSectionLabel('家庭空间 · 硬件商城 · 专家生态'),
          SamesoulGroupedList(
            children: [
              SamesoulRow(
                leading: const Icon(Icons.maps_home_work_outlined, color: Color(0xFFEA580C)),
                title: '家庭（成员绑定 & 捎话授权）',
                subtitle: '已绑 ${state.familyMembers.length} 位家人 · 逐项控制健康/近况可见性 · ${state.familyReminders.where((r) => !r.done).length} 条共享提醒',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FamilySpaceScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.storefront_rounded, color: SamesoulColors.brandBlue),
                title: '商城（Samesoul 官方智能硬件）',
                subtitle: 'AI 随身录音卡/水滴吊坠、智能戒指、耳夹耳机、客厅声纹音箱',
                trailing: state.mallCartTotalCount > 0
                    ? SamesoulBadge.blue('待结算 ${state.mallCartTotalCount}')
                    : const SamesoulBadge.ok('积分立减'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const HardwareMallScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.hub_outlined, color: Color(0xFF9333EA)),
                title: '专家 · 技能 · 连接器',
                subtitle: '内置 ${state.experts.length} 位专家与专家团 · 我的专家自建上架 · Skills',
                onTap: () {
                  state.setCapabilityHubTab(0);
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SkillsMarketScreen()),
                  );
                },
              ),
              SamesoulRow(
                leading: const Icon(Icons.badge_outlined, color: Color(0xFF2563EB)),
                title: '我的专家（创建 & 上架）',
                subtitle: '管理我创建的专家/专家团，以及已聘用的常驻专家',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MyExpertsScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.devices_rounded, color: SamesoulColors.ink),
                title: '设备',
                subtitle: '云电脑、手机和其他设备 · 连接状态以后端验证为准',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DevicesScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.apps_rounded, color: SamesoulColors.brandBlue),
                title: '连接应用',
                subtitle: '本机·${state.localConnectorCount} | 云端·${state.cloudConnectorCount} | 其他设备·${state.deviceConnectorCount}（已授权 ${state.connectedTotalCount} 项）',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AppConnectorsScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.forum_outlined, color: Color(0xFF16A34A)),
                title: '连接聊天工具',
                subtitle: '在微信、Telegram、Slack、Discord 中使用 ${state.agentName}',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ChatChannelsScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.tune_rounded, color: Color(0xFFD97706)),
                title: '提醒规则（Dreaming 自进化）',
                subtitle: '$activeRulesCount 条生效，$observingCount 条观察中',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RulesScreen()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 4. 外观、声音虚拟形象、记忆迁移、数据控制与系统设置（对齐 Muse 设置矩阵）
          const SamesoulSectionLabel('外观 · 声音 · 记忆导入与系统设置'),
          SamesoulGroupedList(
            children: [
              SamesoulRow(
                leading: const Icon(Icons.card_giftcard_rounded, color: Color(0xFFF59E0B)),
                title: '邀请好友获得更多额度',
                subtitle: '邀请 1 位好友得 2400 额度 · 我的邀请码 ${state.userInviteCode}',
                onTap: () => showInviteFriendsBonusSheet(context, state),
              ),
              SamesoulRow(
                leading: const Icon(Icons.hub_outlined, color: Color(0xFF0F6CF2)),
                title: 'Agent 模型与输入输出引擎',
                subtitle: '${state.hasLiveLlmGateway ? "已接入云端模型网关" : "本地真实闭环引擎"} · 专属称呼「${state.userPreferredTitle}」',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AgentModelGatewayScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.input_rounded, color: Color(0xFF2557D6)),
                title: '把记忆导入${state.agentName}',
                subtitle: '一键复制提示词从 ChatGPT / Claude / Gemini 迁移记忆或上传 .zip',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MuseImportMemoryScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.palette_outlined, color: Color(0xFFDB2777)),
                title: '外观（聊天主题与虚拟形象）',
                subtitle: '实时手机聊天预览 · 7 色气泡色板 · ${state.appearanceBrightnessMode}模式',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MuseAppearanceScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.record_voice_over_outlined, color: Color(0xFF7C3AED)),
                title: '声音和虚拟形象',
                subtitle: '${state.selectedVoiceName} · 实时虚拟形象${state.liveAvatarEnabled ? "已开启" : "已关闭"}',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MuseVoiceAndAvatarScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.shield_outlined, color: SamesoulColors.ink),
                title: '数据控制与安全凭证库',
                subtitle: '已归档旁聊、下载智能体数据、硬件加密凭证与钱包限额',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MuseDataControlsScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.psychology_alt_outlined, color: SamesoulColors.ink),
                title: '设置（模式 · 用量 · 通知）',
                subtitle: modeLabel,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FullSettingsScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.battery_charging_full_rounded, color: SamesoulColors.memoryGreen),
                title: '后台优化',
                subtitle: '允许无限制电池使用与无限制后台数据',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BackgroundOptScreen()),
                ),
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

/// 公共明信片邮戳感 Pro 会员卡组件（同时用于小同主页与设置页顶部，1:1 复刻截图 125721）
class _PostcardMembershipCard extends StatelessWidget {
  const _PostcardMembershipCard({required this.state, required this.onManageTap});
  final SamesoulAppState state;
  final VoidCallback onManageTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(SamesoulRadius.lg),
        border: Border.all(color: Colors.white, width: 1.4),
        boxShadow: SamesoulShadow.card,
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFEEF3FC), Color(0xFFFCF4EA)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                // 右侧邮戳圆章与波浪邮戳线（复刻截图）
                Positioned(
                  right: -12,
                  top: 8,
                  child: Container(
                    width: 118,
                    height: 118,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0x368FAAC8), width: 1.6),
                    ),
                    padding: const EdgeInsets.all(8),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0x288FAAC8), width: 1.1),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'Samesoul is\nyour day',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0x45738CA8)),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 42, 18, 18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    state.userName,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: SamesoulColors.ink),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                                    border: Border.all(color: const Color(0xFFE2E6EE)),
                                  ),
                                  child: Text(
                                    state.vipTier,
                                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: SamesoulColors.ink),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(state.userEmail, style: const TextStyle(fontSize: 12.5, color: SamesoulColors.mutedInk)),
                          ],
                        ),
                      ),
                      const Text('2026.12.1', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: SamesoulColors.ink)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '7 天免费试用',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFFD9822B)),
                      ),
                      SizedBox(height: 2),
                      Text(
                        '全部 Pro 功能已开启。',
                        style: TextStyle(fontSize: 12.5, color: SamesoulColors.mutedInk),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: onManageTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F2329),
                      borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                    ),
                    child: const Text('管理', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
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

/// 1:1 复刻上传图 1：独立二级页《设备》（Vivo V2415A + 云电脑 + 连接你的 Mac / 安卓手机 / 浏览器插件 / iPhone）
class DevicesScreen extends StatelessWidget {
  const DevicesScreen({super.key});

  void _openDeviceSheet(BuildContext context, SamesoulAppState state, DeviceNodeItem dev) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: SamesoulColors.solidSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SamesoulRadius.lg)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _DeviceArtwork(deviceType: dev.deviceType),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(dev.connected ? dev.title : dev.connectTitle, style: SamesoulText.cardTitle),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: dev.connected ? const Color(0xFF34C759) : SamesoulColors.mutedInk,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              dev.connected ? dev.statusText : '尚未配对连接',
                              style: SamesoulText.rowSubtitle,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F7FB),
                borderRadius: BorderRadius.circular(SamesoulRadius.md),
              ),
              child: Text('支持能力：${dev.capabilities}', style: SamesoulText.body),
            ),
            const SizedBox(height: 16),
            if (dev.isPrimaryAlwaysOn)
              SizedBox(
                width: double.infinity,
                child: SamesoulButton(
                  label: '24 小时常驻运行中（关闭）',
                  primary: true,
                  onTap: () => Navigator.pop(ctx),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: SamesoulButton(
                      label: dev.connected ? '断开该设备' : '立即配对连接 (+20分)',
                      primary: !dev.connected,
                      onTap: () {
                        state.toggleDeviceNode(dev.id);
                        Navigator.pop(ctx);
                        if (dev.connected) {
                          showSamesoulToast(
                            context,
                            dev.id == 'dev_mac'
                                ? '已连接你的 Mac · 「其他设备·24」中的 Apple/Mac 应用已解锁！'
                                : '已连接「${dev.title}」 · 亲密度 +20',
                          );
                        } else {
                          showSamesoulToast(context, '已断开「${dev.title}」');
                        }
                      },
                    ),
                  ),
                  if (!dev.connected && dev.id == 'dev_mac') ...[
                    const SizedBox(width: 8),
                    SamesoulButton(
                      label: '连接并看应用',
                      onTap: () {
                        state.toggleDeviceNode(dev.id);
                        state.setConnectorTier('devices');
                        Navigator.pop(ctx);
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AppConnectorsScreen()));
                      },
                    ),
                  ],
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
    final mainDevices = state.deviceNodes.where((d) => d.deviceType != 'wearable').toList();
    final connectedMain = mainDevices.where((d) => d.connected).toList();
    final moreMain = mainDevices.where((d) => !d.connected).toList();
    final wearables = state.deviceNodes.where((d) => d.deviceType == 'wearable').toList();

    return SamesoulGradientScaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Text('设备', style: SamesoulText.heroTitle),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text('让${state.agentName}帮你操作以下设备', style: SamesoulText.rowSubtitle),
          ),
          const SizedBox(height: 18),

          // 已连接主设备（Vivo V2415A + 云电脑，点击「云电脑」直达 1:1 豆包《云电脑》详情页！）
          for (final dev in connectedMain) ...[
            GestureDetector(
              onTap: () {
                if (dev.deviceType == 'cloud_pc') {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CloudComputerDetailScreen()),
                  );
                } else {
                  _openDeviceSheet(context, state, dev);
                }
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.white, width: 1.2),
                  boxShadow: SamesoulShadow.card,
                ),
                child: Row(
                  children: [
                    _DeviceArtwork(deviceType: dev.deviceType),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(dev.title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: SamesoulColors.ink)),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Container(
                                width: 7.5,
                                height: 7.5,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF34C759),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  dev.statusText,
                                  style: const TextStyle(fontSize: 13.5, color: SamesoulColors.secondaryInk),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 24, color: SamesoulColors.secondaryInk),
                  ],
                ),
              ),
            ),
          ],

          // 连接更多设备（4 张独立大圆角白底卡片：Mac / 安卓手机 / 浏览器插件 / iPhone）
          if (moreMain.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 12),
              child: Text('连接更多设备', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: SamesoulColors.secondaryInk)),
            ),
            for (final dev in moreMain)
              GestureDetector(
                onTap: () {
                  if (dev.deviceType == 'cloud_pc') {
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CloudComputerDetailScreen()));
                  } else {
                    _openDeviceSheet(context, state, dev);
                  }
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Colors.white, width: 1.2),
                    boxShadow: SamesoulShadow.card,
                  ),
                  child: Row(
                    children: [
                      _DeviceArtwork(deviceType: dev.deviceType),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          dev.connectTitle,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: SamesoulColors.ink),
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 24, color: SamesoulColors.secondaryInk),
                    ],
                  ),
                ),
              ),
          ],

          // Samesoul 差异化穿戴声纹硬件补充区
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 10),
            child: Text('随身穿戴与端侧声纹硬件（Samesoul 专属）', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: SamesoulColors.secondaryInk)),
          ),
          SamesoulGroupedList(
            children: [
              for (final w in wearables)
                SamesoulRow(
                  leading: Icon(
                    w.id == 'dev_earbuds'
                        ? Icons.headphones_rounded
                        : w.id == 'dev_watch'
                            ? Icons.watch_rounded
                            : w.id == 'dev_home_speaker'
                                ? Icons.speaker_rounded
                                : Icons.visibility_rounded,
                    color: SamesoulColors.brandBlue,
                  ),
                  title: w.title,
                  subtitle: w.connected ? w.statusText : '点击配对连接',
                  trailing: w.connected ? const SamesoulBadge.ok('在线') : const SamesoulBadge('连接'),
                  onTap: () => _openDeviceSheet(context, state, w),
                ),
            ],
          ),
          const SizedBox(height: 14),
          SamesoulCard(
            color: Colors.white.withValues(alpha: 0.9),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const HardwareMallScreen()),
            ),
            child: const Row(
              children: [
                Text('🛍️', style: TextStyle(fontSize: 22)),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('前往 Samesoul 官方硬件商城添置新设备', style: SamesoulText.rowTitle),
                      SizedBox(height: 2),
                      Text('磁吸 AI 录音卡、水滴吊坠、智能戒指、客厅声纹音箱 · 下单自动预绑定', style: SamesoulText.rowSubtitle),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: SamesoulColors.mutedInk),
              ],
            ),
          ),
          const SizedBox(height: 18),
          // 1:1 复刻 Muse 截图 #28：开发者模式 → 允许社群设备
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 8),
            child: Text('开发者模式', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: SamesoulColors.secondaryInk)),
          ),
          SamesoulGroupedList(
            children: [
              SamesoulRow(
                title: '允许社群设备',
                trailing: SamesoulSwitch(
                  value: state.allowCommunityDevices,
                  onChanged: (v) {
                    state.setAllowCommunityDevices(v);
                    showSamesoulToast(context, v ? '已开启社群设备接入模式' : '已关闭社群设备接入');
                  },
                ),
                onTap: () => state.setAllowCommunityDevices(!state.allowCommunityDevices),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              '社群设备未经官方验证，并且有权完全访问你的${state.agentName}智能体。',
              style: const TextStyle(fontSize: 12.5, color: SamesoulColors.secondaryInk),
            ),
          ),
        ],
      ),
    );
  }
}

/// 1:1 复刻上传图 1 的 5 款拟物硬件微缩插画（Vivo 手机 / 银色云电脑主机 / 彩屏 MacBook / 浏览器插件窗口 / 深蓝 iPhone）
class _DeviceArtwork extends StatelessWidget {
  const _DeviceArtwork({required this.deviceType});
  final String deviceType;

  @override
  Widget build(BuildContext context) {
    switch (deviceType) {
      case 'android_main':
      case 'android_extra':
        return SizedBox(
          width: 48,
          height: 46,
          child: Center(
            child: Container(
              width: 24,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4.5),
                border: Border.all(color: const Color(0xFF1A1D24), width: 1.8),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF3B2667), Color(0xFFBC3B72), Color(0xFF1F122B)],
                ),
              ),
              alignment: Alignment.topCenter,
              child: Container(
                margin: const EdgeInsets.only(top: 2),
                width: 3,
                height: 3,
                decoration: const BoxDecoration(color: Colors.black, shape: BoxShape.circle),
              ),
            ),
          ),
        );
      case 'cloud_pc':
        return SizedBox(
          width: 48,
          height: 46,
          child: Center(
            child: Container(
              width: 42,
              height: 30,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5),
                gradient: const LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [Color(0xFF8E9299), Color(0xFFD5D8DC), Color(0xFF7A7E85)],
                ),
                border: Border.all(color: const Color(0xFF6B7078), width: 0.9),
                boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 4, offset: Offset(0, 2))],
              ),
              alignment: Alignment.bottomCenter,
              padding: const EdgeInsets.only(bottom: 4),
              child: Container(
                width: 28,
                height: 9,
                decoration: BoxDecoration(
                  color: const Color(0xFF555960),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        );
      case 'mac':
        return SizedBox(
          width: 48,
          height: 46,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 27,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(3.5)),
                  border: Border.all(color: const Color(0xFF1E2229), width: 1.8),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF2563EB), Color(0xFFEC4899), Color(0xFFF97316)],
                  ),
                ),
              ),
              Container(
                width: 48,
                height: 3.2,
                decoration: BoxDecoration(
                  color: const Color(0xFF6B7280),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        );
      case 'extension':
        return SizedBox(
          width: 48,
          height: 46,
          child: Center(
            child: Container(
              width: 42,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFFF4F5F7),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0xFFD1D5DB)),
              ),
              child: Column(
                children: [
                  Container(
                    height: 7,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: const BoxDecoration(
                      color: Color(0xFFE5E7EB),
                      borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                    child: const Row(
                      children: [
                        CircleAvatar(radius: 1.6, backgroundColor: Color(0xFFEF4444)),
                        SizedBox(width: 2.5),
                        CircleAvatar(radius: 1.6, backgroundColor: Color(0xFFF59E0B)),
                        SizedBox(width: 2.5),
                        CircleAvatar(radius: 1.6, backgroundColor: Color(0xFF10B981)),
                      ],
                    ),
                  ),
                  const Expanded(
                    child: Center(
                      child: Icon(Icons.near_me_rounded, size: 15, color: Color(0xFFDC2626)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      case 'iphone':
        return SizedBox(
          width: 48,
          height: 46,
          child: Center(
            child: Container(
              width: 23,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0xFF111827), width: 2),
                gradient: const RadialGradient(
                  colors: [Color(0xFF2563EB), Color(0xFF0B172A)],
                ),
              ),
              alignment: Alignment.topCenter,
              child: Container(
                margin: const EdgeInsets.only(top: 2.5),
                width: 8,
                height: 2.5,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
        );
      default:
        return const SizedBox(
          width: 48,
          height: 46,
          child: Icon(Icons.watch_rounded, color: SamesoulColors.brandBlue),
        );
    }
  }
}

/// 二级页：连接应用（1:1 复刻上传图 2/3/4/5：本机·7 | 云端·68 | 其他设备·24 + 已授权右侧 `>` + 可用右侧 `连接` / `需先连接`）
class AppConnectorsScreen extends StatelessWidget {
  const AppConnectorsScreen({super.key});

  void _openAuthorizedSheet(BuildContext context, SamesoulAppState state, AppConnectorEntry item) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: SamesoulColors.solidSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SamesoulRadius.lg)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _ConnectorBrandIcon(entry: item),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: SamesoulText.cardTitle),
                      const SizedBox(height: 2),
                      SamesoulBadge.ok(
                        item.tier == 'cloud' ? '✓ 已通过服务端连接验证' : '✓ 已连接',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(item.statusMessage ?? item.subtitle, style: SamesoulText.body),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SamesoulButton(
                    label: '保持连接',
                    primary: true,
                    onTap: () => Navigator.pop(ctx),
                  ),
                ),
                const SizedBox(width: 10),
                SamesoulButton(
                  label: item.tier == 'cloud' ? '重新验证' : '断开连接',
                  onTap: () async {
                    Navigator.pop(ctx);
                    final message = await state.toggleAppConnector(item.id);
                    if (context.mounted) {
                              showSamesoulToast(context, message);
                            }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _handleLockedDeviceAppTap(BuildContext context, SamesoulAppState state, AppConnectorEntry item) {
    final needMac = item.requiredDeviceId == 'dev_mac';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: SamesoulColors.solidSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SamesoulRadius.lg)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('启用「${item.name}」需先连接对应设备', style: SamesoulText.cardTitle),
            const SizedBox(height: 6),
            Text(
              needMac
                  ? '该应用运行在你的 Mac 上。请先在《设备》页面连接你的 Mac，即可解锁全部 24 项 Apple 与桌面自动化能力。'
                  : '请先在《设备》页面连接浏览器插件，即可读取已打开标签页。',
              style: SamesoulText.body,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SamesoulButton(
                    label: needMac ? '一键连接 Mac 并授权' : '一键连接插件并授权',
                    primary: true,
                    onTap: () {
                      if (item.requiredDeviceId != null) {
                        state.toggleDeviceNode(item.requiredDeviceId!);
                      }
                      state.toggleAppConnector(item.id);
                      Navigator.pop(ctx);
                      showSamesoulToast(context, '已配对设备并成功授权「${item.name}」 · 亲密度 +40');
                    },
                  ),
                ),
                const SizedBox(width: 8),
                SamesoulButton(
                  label: '去设备页',
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DevicesScreen()));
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
    final items = state.appConnectors.where((c) => c.tier == state.connectorTier).toList();
    final connected = items.where((c) => c.connected).toList();
    final available = items.where((c) => !c.connected).toList();

    return SamesoulGradientScaffold(
      appBar: AppBar(actions: [ConnectorRefreshButton(state: state)]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Text('连接应用', style: SamesoulText.heroTitle),
          ),
          const SizedBox(height: 4),
          const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Text('连接服务与数据，让我更好地帮助你', style: SamesoulText.rowSubtitle),
          ),
          const SizedBox(height: 16),

          // 三端分栏胶囊（1:1 对齐上传图 2/3/5：本机 · 7 | 云端 · 68 | 其他设备 · 24）
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _TierPill(
                  label: '本机 · ${state.localConnectorCount}',
                  selected: state.connectorTier == 'local',
                  onTap: () => state.setConnectorTier('local'),
                ),
                const SizedBox(width: 10),
                _TierPill(
                  label: '云端 · ${state.cloudConnectorCount}',
                  selected: state.connectorTier == 'cloud',
                  onTap: () => state.setConnectorTier('cloud'),
                ),
                const SizedBox(width: 10),
                _TierPill(
                  label: '其他设备 · ${state.deviceConnectorCount}',
                  selected: state.connectorTier == 'devices',
                  onTap: () => state.setConnectorTier('devices'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 已授权分区（复刻截图：大圆角白底卡 + 右侧 `>` 箭头）
          if (connected.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 10),
              child: Text('已授权', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: SamesoulColors.ink)),
            ),
            SamesoulGroupedList(
              children: [
                for (final c in connected)
                  SamesoulRow(
                    leading: _ConnectorBrandIcon(entry: c),
                    title: c.name,
                    subtitle: c.statusMessage ?? c.subtitle,
                    trailing: const Icon(Icons.chevron_right_rounded, size: 23, color: SamesoulColors.secondaryInk),
                    onTap: () => _openAuthorizedSheet(context, state, c),
                  ),
              ],
            ),
            const SizedBox(height: 20),
          ],

          // 可用分区（复刻截图：右侧淡灰蓝「连接」胶囊，未连设备时显示灰底「需先连接」）
          if (available.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 10),
              child: Text('可用', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: SamesoulColors.ink)),
            ),
            SamesoulGroupedList(
              children: [
                for (final c in available)
                  Builder(
                    builder: (context) {
                      final unlocked = state.isDeviceUnlocked(c);
                      return SamesoulRow(
                        leading: _ConnectorBrandIcon(entry: c),
                        title: c.name,
                        subtitle: c.statusMessage ?? c.subtitle,
                        onTap: () async {
                          if (!unlocked) {
                            _handleLockedDeviceAppTap(context, state, c);
                          } else {
                            final message = await state.toggleAppConnector(c.id);
                            if (context.mounted) {
                              showSamesoulToast(context, message);
                            }
                          }
                        },
                        trailing: GestureDetector(
                          onTap: () async {
                            if (!unlocked) {
                              _handleLockedDeviceAppTap(context, state, c);
                            } else {
                              final message = await state.toggleAppConnector(c.id);
                              if (context.mounted) {
                                showSamesoulToast(context, message);
                              }
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: unlocked ? const Color(0xFFE3EAF4) : const Color(0xFFE1E5EC),
                              borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                            ),
                            child: Text(
                              unlocked ? '连接' : '需先连接',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: unlocked ? const Color(0xFF2878E5) : const Color(0xFF9AA3B2),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TierPill extends StatelessWidget {
  const _TierPill({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? SamesoulColors.solidSurface : const Color(0x18102542),
          borderRadius: BorderRadius.circular(SamesoulRadius.pill),
          boxShadow: selected ? const [BoxShadow(color: Color(0x0F000000), blurRadius: 6, offset: Offset(0, 2))] : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? SamesoulColors.ink : const Color(0xFF1E293B),
          ),
        ),
      ),
    );
  }
}

/// 1:1 复刻上传图 2/3/5 中的应用圆角品牌图标（Apple Tue 1 日历、备忘录、提醒事项、Gmail、Google 日历 31、M365、Google 云盘、X 等）
class _ConnectorBrandIcon extends StatelessWidget {
  const _ConnectorBrandIcon({required this.entry});
  final AppConnectorEntry entry;

  @override
  Widget build(BuildContext context) {
    Widget box({Color bg = Colors.white, Gradient? gradient, required Widget child}) {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: gradient == null ? bg : null,
          gradient: gradient,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 4, offset: Offset(0, 1))],
        ),
        clipBehavior: Clip.antiAlias,
        alignment: Alignment.center,
        child: child,
      );
    }

    switch (entry.brandKey) {
      case 'health_connect':
        return box(
          child: const Stack(
            alignment: Alignment.center,
            children: [
              Positioned(left: 9, child: Icon(Icons.favorite_rounded, size: 20, color: Color(0xFF0F3D5E))),
              Positioned(right: 8, child: Icon(Icons.favorite_rounded, size: 20, color: Color(0xFF3B82F6))),
            ],
          ),
        );
      case 'gmail':
        return box(
          child: const Text(
            'M',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: Color(0xFFEA4335)),
          ),
        );
      case 'gcal':
        return box(
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: const Color(0xFF4285F4),
              borderRadius: BorderRadius.circular(6),
            ),
            alignment: Alignment.center,
            child: const Text('31', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white)),
          ),
        );
      case 'm365':
        return box(
          child: SizedBox(
            width: 24,
            height: 24,
            child: Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Expanded(child: Container(color: const Color(0xFFF25022))),
                      const SizedBox(width: 2),
                      Expanded(child: Container(color: const Color(0xFF7FBA00))),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(child: Container(color: const Color(0xFF00A4EF))),
                      const SizedBox(width: 2),
                      Expanded(child: Container(color: const Color(0xFFFFB900))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      case 'discord':
        return box(
          child: const Icon(Icons.discord_rounded, size: 27, color: Color(0xFF5865F2)),
        );
      case 'gdrive':
        return box(
          child: const Icon(Icons.change_history_rounded, size: 28, color: Color(0xFF1EA362)),
        );
      case 'x_twitter':
        return box(
          child: const Text('𝕏', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.black)),
        );
      case 'gcontacts':
        return box(
          child: Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(color: Color(0xFF1A73E8), shape: BoxShape.circle),
            child: const Icon(Icons.person_rounded, size: 19, color: Colors.white),
          ),
        );
      case 'notion':
        return box(
          child: Container(
            width: 27,
            height: 27,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.black87, width: 2),
              borderRadius: BorderRadius.circular(5),
            ),
            alignment: Alignment.center,
            child: const Text('N', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.black)),
          ),
        );
      case 'apple_cal':
        return box(
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Tue', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFFEF4444), height: 1.0)),
              SizedBox(height: 1),
              Text('1', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w400, color: Color(0xFF111827), height: 1.05)),
            ],
          ),
        );
      case 'apple_contacts':
        return box(
          bg: const Color(0xFFDDDAD3),
          child: Row(
            children: [
              const Expanded(
                child: Center(
                  child: CircleAvatar(
                    radius: 12,
                    backgroundColor: Color(0xFF9E9A93),
                    child: Icon(Icons.person_rounded, size: 17, color: Colors.white),
                  ),
                ),
              ),
              SizedBox(
                width: 5,
                child: Column(
                  children: [
                    Expanded(child: Container(color: const Color(0xFF34C759))),
                    Expanded(child: Container(color: const Color(0xFFFF9500))),
                    Expanded(child: Container(color: const Color(0xFF32ADE6))),
                  ],
                ),
              ),
            ],
          ),
        );
      case 'apple_mail':
        return box(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1D8EF2), Color(0xFF56B4FC)],
          ),
          child: const Icon(Icons.mail_rounded, color: Colors.white, size: 25),
        );
      case 'apple_notes':
        return box(
          child: Column(
            children: [
              Container(height: 11, color: const Color(0xFFFACC15)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Container(height: 1, color: const Color(0xFFD1D5DB)),
                      Container(height: 1, color: const Color(0xFFD1D5DB)),
                      Container(height: 1, color: const Color(0xFFD1D5DB)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      case 'apple_reminders':
        return box(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final col in [const Color(0xFF3B82F6), const Color(0xFFEF4444), const Color(0xFFF59E0B)])
                  Row(
                    children: [
                      CircleAvatar(radius: 3, backgroundColor: col),
                      const SizedBox(width: 5),
                      Expanded(child: Container(height: 1.5, color: const Color(0xFFD1D5DB))),
                    ],
                  ),
              ],
            ),
          ),
        );
      case 'mac_gui':
        return box(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFA0A4AB), Color(0xFF686C73)],
          ),
          child: const Icon(Icons.ads_click_rounded, color: Colors.white, size: 24),
        );
      case 'mac_desktop':
        return box(
          child: const Icon(Icons.desktop_windows_rounded, color: Color(0xFF374151), size: 24),
        );
      case 'mac_docs':
        return box(
          child: const Icon(Icons.description_rounded, color: Color(0xFF38BDF8), size: 24),
        );
      default:
        return box(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [entry.iconBg.withValues(alpha: 0.88), entry.iconBg],
          ),
          child: Icon(entry.icon, color: Colors.white, size: 23),
        );
    }
  }
}

/// 二级页：亲密度（1:1 复刻截图 125055 & 125624：默契 700 / 相伴 1,500 + 完整 11 项积分任务）
class IntimacyScreen extends StatelessWidget {
  const IntimacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    return SamesoulGradientScaffold(
      appBar: AppBar(title: const Text('亲密度', style: SamesoulText.sectionHeader)),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Row(
            children: [
              Column(
                children: [
                  Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      color: state.intimacyScore >= 700 ? SamesoulColors.brandBlue : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.2),
                    ),
                  ),
                  Container(width: 2, height: 58, color: Colors.white.withValues(alpha: 0.7)),
                  Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      color: state.intimacyScore >= 1500 ? SamesoulColors.brandBlue : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.2),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  children: [
                    SamesoulCard(
                      color: Colors.white.withValues(alpha: 0.78),
                      child: Row(
                        children: [
                          const Icon(Icons.hub_outlined, color: SamesoulColors.brandBlue, size: 26),
                          const SizedBox(width: 12),
                          const Expanded(child: Text('默契', style: SamesoulText.cardTitle)),
                          Text('700 积分（当前 ${state.intimacyScore}）', style: SamesoulText.rowSubtitle),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SamesoulCard(
                      color: Colors.white.withValues(alpha: 0.68),
                      child: const Row(
                        children: [
                          Icon(Icons.auto_awesome_outlined, color: SamesoulColors.secondaryInk, size: 26),
                          SizedBox(width: 12),
                          Expanded(child: Text('相伴', style: SamesoulText.cardTitle)),
                          Text('1,500 积分', style: SamesoulText.rowSubtitle),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Text('如何积累', style: SamesoulText.sectionHeader),
          const SizedBox(height: 12),
          for (final q in state.intimacyQuests) ...[
            SamesoulCard(
              color: Colors.white.withValues(alpha: 0.84),
              onTap: () {
                switch (q.actionRoute) {
                  case 'work_tasks':
                    Navigator.pop(context);
                    state.setTaskViewMode(1);
                  case 'mem_wiki':
                    Navigator.pop(context);
                    state.setMemorySubTab(0);
                  case 'work_today':
                    Navigator.pop(context);
                    state.setTab(1);
                  case 'devices_screen':
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DevicesScreen()));
                  case 'app_connectors':
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AppConnectorsScreen()));
                  case 'chat_channels':
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChatChannelsScreen()));
                  case 'settings_notify':
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FullSettingsScreen()));
                }
              },
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(q.title, style: SamesoulText.cardTitle),
                        const SizedBox(height: 5),
                        Text(q.subtitle, style: SamesoulText.rowSubtitle),
                        if (q.capNote != null) ...[
                          const SizedBox(height: 5),
                          Text(q.capNote!, style: const TextStyle(fontSize: 12, color: SamesoulColors.mutedInk)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE9EDF3),
                      borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                    ),
                    child: Text('+${q.points}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 8),
                  q.completed
                      ? const Icon(Icons.check_circle_rounded, size: 21, color: Color(0xFF3898EC))
                      : const Icon(Icons.chevron_right_rounded, size: 20, color: SamesoulColors.mutedInk),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

/// 二级页：连接聊天工具（1:1 复刻截图 125703：Telegram / WeChat / Slack / Discord + 右侧蓝字胶囊「连接」）
class ChatChannelsScreen extends StatelessWidget {
  const ChatChannelsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final icons = <String, (IconData, Color, Color)>{
      'Telegram': (Icons.send_rounded, Colors.white, const Color(0xFF2AABEE)),
      'WeChat': (Icons.wechat_rounded, Colors.white, const Color(0xFF2DC100)),
      'Slack': (Icons.tag_rounded, const Color(0xFF4A154B), Colors.white),
      'Discord': (Icons.discord_rounded, Colors.white, const Color(0xFF5865F2)),
      '企业微信 (WeCom)': (Icons.business_center_rounded, Colors.white, const Color(0xFF2563EB)),
      '飞书 (Lark)': (Icons.near_me_rounded, Colors.white, const Color(0xFF06B6D4)),
    };

    return SamesoulGradientScaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Text('连接聊天工具', style: SamesoulText.heroTitle),
          ),
          const SizedBox(height: 4),
          const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Text('连接消息平台，与你的助理聊天', style: SamesoulText.rowSubtitle),
          ),
          const SizedBox(height: 20),
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 10),
            child: Text('可用', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: SamesoulColors.ink)),
          ),
          SamesoulGroupedList(
            children: [
              for (final entry in state.chatChannels.entries)
                SamesoulRow(
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: icons[entry.key]?.$3 ?? SamesoulColors.brandBlue,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 4, offset: Offset(0, 1))],
                    ),
                    child: Icon(
                      icons[entry.key]?.$1 ?? Icons.chat_bubble_rounded,
                      color: icons[entry.key]?.$2 ?? Colors.white,
                      size: 24,
                    ),
                  ),
                  title: entry.key,
                  trailing: GestureDetector(
                    onTap: () {
                      state.toggleChatChannel(entry.key);
                      showSamesoulToast(
                        context,
                        (state.chatChannels[entry.key] ?? false) ? '已连接 ${entry.key} · 亲密度 +20' : '已断开 ${entry.key}',
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
                      decoration: BoxDecoration(
                        color: entry.value ? SamesoulColors.okBg : const Color(0xFFE3EAF4),
                        borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                      ),
                      child: Text(
                        entry.value ? '已连接' : '连接',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: entry.value ? SamesoulColors.memoryGreen : const Color(0xFF2878E5),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 二级页：对齐 WorkBuddy《专家 · 技能 · 连接器》三合一能力工作台（纯个人专家库、技能与连接器配置）
class SkillsMarketScreen extends StatelessWidget {
  const SkillsMarketScreen({super.key});

  Future<void> _openCreateSkillModal(
    BuildContext context,
    SamesoulAppState state, {
    required bool isLocalImport,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SkillEditorDialog(state: state, isImport: isLocalImport),
    );
    if (saved == true && context.mounted) {
      showSamesoulToast(context, '技能已保存并启用，助理可在对话中按需使用');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final hubTab = state.capabilityHubTab;

    return SamesoulGradientScaffold(
      maxWidth: 980,
      appBar: AppBar(
        titleSpacing: 4,
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _WorkBuddyTopNavTab(
                icon: Icons.sentiment_satisfied_alt_rounded,
                label: '专家',
                selected: hubTab == 0,
                onTap: () => state.setCapabilityHubTab(0),
              ),
              const SizedBox(width: 16),
              _WorkBuddyTopNavTab(
                icon: Icons.auto_fix_high_rounded,
                label: '技能',
                selected: hubTab == 1,
                onTap: () => state.setCapabilityHubTab(1),
              ),
              const SizedBox(width: 16),
              _WorkBuddyTopNavTab(
                icon: Icons.link_rounded,
                label: '连接器',
                selected: hubTab == 2,
                onTap: () => state.setCapabilityHubTab(2),
              ),
            ],
          ),
        ),
        actions: [
          if (hubTab == 2) ConnectorRefreshButton(state: state),
          if (hubTab == 0)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MyExpertsScreen()),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: const Color(0xFFD8DCE3)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.assignment_ind_outlined, size: 16, color: SamesoulColors.ink),
                      SizedBox(width: 5),
                      Text('我的专家', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: SamesoulColors.ink)),
                    ],
                  ),
                ),
              ),
            )
          else if (hubTab == 1)
            PopupMenuButton<String>(
              icon: const Icon(Icons.add_rounded, size: 24),
              onSelected: (v) => _openCreateSkillModal(context, state, isLocalImport: v == 'local_import'),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'create',
                  child: Row(
                    children: [
                      Icon(Icons.edit_note_rounded, size: 20),
                      SizedBox(width: 10),
                      Text('创建你的技能'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'local_import',
                  child: Row(
                    children: [
                      Icon(Icons.folder_open_rounded, size: 20),
                      SizedBox(width: 10),
                      Text('导入 SKILL.md'),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: switch (hubTab) {
        0 => _WorkBuddyExpertPlazaView(state: state),
        1 => _WorkBuddySkillsTabView(state: state),
        _ => _WorkBuddyConnectorsInlineView(state: state),
      },
    );
  }
}

class _WorkBuddyTopNavTab extends StatelessWidget {
  const _WorkBuddyTopNavTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? SamesoulColors.ink : SamesoulColors.mutedInk;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// WorkBuddy「专家」能力库主视图（4 张领域专题卡 + 专家/专家团 + 综合/最热/最新 + 14 类胶囊 + 响应式专家网格）
class _WorkBuddyExpertPlazaView extends StatelessWidget {
  const _WorkBuddyExpertPlazaView({required this.state});
  final SamesoulAppState state;

  void _openExpertDetailSheet(BuildContext context, ExpertItem exp) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: SamesoulColors.solidSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SamesoulRadius.lg)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: exp.avatarBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(exp.avatarEmoji, style: const TextStyle(fontSize: 24)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(child: Text(exp.name, style: SamesoulText.cardTitle)),
                          const SizedBox(width: 6),
                          SamesoulBadge.blue(exp.isTeam ? '专家团' : exp.category),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('⚡ 调用 ${exp.heatText} · 🔒 记忆范围：${exp.scope}', style: SamesoulText.rowSubtitle),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(exp.desc, style: SamesoulText.body),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in exp.tags)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(t, style: const TextStyle(fontSize: 11.5, color: SamesoulColors.secondaryInk)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SamesoulButton(
                    label: exp.enabled ? '✓ 已启用（点击停用）' : '+ 立即启用并加入我的专家',
                    primary: !exp.enabled,
                    onTap: () {
                      state.toggleExpertById(exp.id);
                      Navigator.pop(ctx);
                      showSamesoulToast(
                        context,
                        exp.enabled ? '已启用「${exp.name}」，可在《我的专家 → 已启用的》查看' : '已停用「${exp.name}」',
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                SamesoulButton(
                  label: '派活对话',
                  onTap: () {
                    if (!exp.enabled) state.toggleExpertById(exp.id);
                    Navigator.pop(ctx);
                    Navigator.pop(context);
                    state.setTab(0);
                    state.sendChatMessage('请调度「${exp.name}」帮我分析当前任务并给出执行方案');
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
    final q = state.expertSearchQuery.trim().toLowerCase();
    final filtered = state.experts.where((e) {
      if (e.isTeam != state.showExpertTeams) return false;
      if (state.selectedExpertCategory != '全部' && e.category != state.selectedExpertCategory) return false;
      if (q.isNotEmpty) {
        return e.name.toLowerCase().contains(q) ||
            e.desc.toLowerCase().contains(q) ||
            e.tags.any((t) => t.toLowerCase().contains(q));
      }
      return true;
    }).toList();

    if (state.expertSortBy == 'hottest') {
      filtered.sort((a, b) => b.heatScore.compareTo(a.heatScore));
    } else if (state.expertSortBy == 'newest') {
      filtered.sort((a, b) => b.createdOrder.compareTo(a.createdOrder));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
      children: [
        // 1. 搜索框（复刻右上「🔍 搜索专家」）
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: TextField(
            onChanged: state.setExpertSearch,
            decoration: const InputDecoration(
              icon: Icon(Icons.search_rounded, size: 18, color: SamesoulColors.mutedInk),
              hintText: '搜索专家、专家团或擅长标签（如：全栈、PPT、研报、面试）...',
              hintStyle: TextStyle(fontSize: 13, color: SamesoulColors.mutedInk),
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 10),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 2. 顶部 4 大精选专题横滑卡片（电商运营 / 内容创作 / 投资分析 / 法律咨询）
        SizedBox(
          height: 188,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: SamesoulAppState.expertTopicBanners.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, idx) {
              final banner = SamesoulAppState.expertTopicBanners[idx];
              return GestureDetector(
                onTap: () {
                  final hasTeam = banner.subItems.any((s) => s.contains('团') || s.contains('队'));
                  state.setShowExpertTeams(false);
                  state.setExpertCategory(banner.categoryTarget);
                  showSamesoulToast(
                    context,
                    '已筛选「${banner.title}」专题${hasTeam ? "（切至专家团可看团队）" : ""}',
                  );
                },
                child: Container(
                  width: 216,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFEAECEF)),
                    boxShadow: SamesoulShadow.card,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 顶部渐变头图
                      Container(
                        height: 68,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: banner.topGradient,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              banner.title,
                              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: SamesoulColors.ink),
                            ),
                            Text(banner.emoji, style: const TextStyle(fontSize: 30)),
                          ],
                        ),
                      ),
                      // 下半部 3 条精选子项
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final sub in banner.subItems)
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        sub,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12.5, color: Color(0xFF4B5563)),
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    const Icon(Icons.chevron_right_rounded, size: 14, color: SamesoulColors.mutedInk),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 18),

        // 3. 中部栏：左侧「专家 | 专家团」，右侧「综合 | 最热 | 最新」
        Row(
          children: [
            GestureDetector(
              onTap: () => state.setShowExpertTeams(false),
              child: Text(
                '专家',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: !state.showExpertTeams ? FontWeight.w800 : FontWeight.w500,
                  color: !state.showExpertTeams ? SamesoulColors.ink : SamesoulColors.mutedInk,
                ),
              ),
            ),
            const SizedBox(width: 16),
            GestureDetector(
              onTap: () => state.setShowExpertTeams(true),
              child: Text(
                '专家团',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: state.showExpertTeams ? FontWeight.w800 : FontWeight.w500,
                  color: state.showExpertTeams ? SamesoulColors.ink : SamesoulColors.mutedInk,
                ),
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF1F5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (key, label) in [
                    ('comprehensive', '综合'),
                    ('hottest', '最热'),
                    ('newest', '最新'),
                  ])
                    GestureDetector(
                      onTap: () => state.setExpertSortBy(key),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                        decoration: BoxDecoration(
                          color: state.expertSortBy == key ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: state.expertSortBy == key
                              ? const [BoxShadow(color: Color(0x0D000000), blurRadius: 3)]
                              : null,
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: state.expertSortBy == key ? FontWeight.w700 : FontWeight.w500,
                            color: state.expertSortBy == key ? SamesoulColors.ink : SamesoulColors.secondaryInk,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 4. 14 类横向领域胶囊条（全部 · 个人守护 · OPC·一人公司 · 腾讯专家 · 产品设计 · 技术工程...）
        SizedBox(
          height: 32,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: SamesoulAppState.expertCategories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, idx) {
              final cat = SamesoulAppState.expertCategories[idx];
              final selected = state.selectedExpertCategory == cat;
              return GestureDetector(
                onTap: () => state.setExpertCategory(cat),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                    border: selected ? Border.all(color: const Color(0xFFE5E7EB)) : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    cat,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? SamesoulColors.ink : SamesoulColors.secondaryInk,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),

        // 5. 响应式专家卡片网格（窄屏单列，中屏双列，宽屏三列，1:1 还原 WorkBuddy 卡片视觉）
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                const Text('该分类下暂无匹配项', style: SamesoulText.rowSubtitle),
                const SizedBox(height: 10),
                SamesoulButton(
                  label: '查看全部',
                  onTap: () {
                    state.setExpertCategory('全部');
                    state.setExpertSearch('');
                  },
                ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 820
                  ? 3
                  : constraints.maxWidth >= 540
                      ? 2
                      : 1;
              final spacing = 12.0;
              final itemWidth = (constraints.maxWidth - spacing * (cols - 1)) / cols;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final exp in filtered)
                    SizedBox(
                      width: itemWidth,
                      child: _WorkBuddyExpertCard(
                        exp: exp,
                        onTap: () => _openExpertDetailSheet(context, exp),
                        onToggle: () {
                          state.toggleExpertById(exp.id);
                          showSamesoulToast(
                            context,
                            exp.enabled ? '已启用「${exp.name}」' : '已停用「${exp.name}」',
                          );
                        },
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _WorkBuddyExpertCard extends StatelessWidget {
  const _WorkBuddyExpertCard({
    required this.exp,
    required this.onTap,
    required this.onToggle,
  });

  final ExpertItem exp;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFECEEF2)),
          boxShadow: SamesoulShadow.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: exp.avatarBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(exp.avatarEmoji, style: const TextStyle(fontSize: 22)),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              exp.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: SamesoulColors.ink),
                            ),
                          ),
                          if (exp.spaceName != null)
                            SamesoulBadge.blue(exp.spaceName!)
                          else if (exp.isPublished)
                            const SamesoulBadge.ok('已上架')
                          else if (exp.isCreatedByMe)
                            const SamesoulBadge.ok('自建'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        exp.desc,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: SamesoulColors.secondaryInk),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in exp.tags.take(3))
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      t,
                      style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280), fontWeight: FontWeight.w500),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 11),
            Row(
              children: [
                const Icon(Icons.bolt_rounded, size: 15, color: SamesoulColors.mutedInk),
                const SizedBox(width: 2),
                Text(
                  exp.heatText,
                  style: const TextStyle(fontSize: 12, color: SamesoulColors.mutedInk, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: onToggle,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: exp.enabled ? SamesoulColors.okBg : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                    ),
                    child: Text(
                      exp.enabled ? '已启用' : '+ 启用',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: exp.enabled ? SamesoulColors.memoryGreen : SamesoulColors.ink,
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
  }
}

/// WorkBuddy「技能」子视图
class _WorkBuddySkillsTabView extends StatelessWidget {
  const _WorkBuddySkillsTabView({required this.state});
  final SamesoulAppState state;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: state.refreshSkills,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '已保存的知识与工作流，开启后可由助理按需读取',
                  style: SamesoulText.rowSubtitle,
                ),
              ),
              if (state.skillsLoading)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                IconButton(
                  tooltip: '刷新技能',
                  onPressed: state.refreshSkills,
                  icon: const Icon(Icons.refresh_rounded),
                ),
            ],
          ),
          Text(
            '共 ${state.skillsMarket.length} 个 · 已启用 ${state.skillsMarket.where((s) => s.authorized).length} 个',
            style: SamesoulText.rowSubtitle,
          ),
          if (state.skillsError != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                state.skillsError!,
                style: const TextStyle(color: SamesoulColors.danger),
              ),
            ),
          if (state.skillsMarket.isEmpty && !state.skillsLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Text(
                '还没有读取到已安装技能。\n可点击刷新，或通过右上角 + 创建和导入技能。',
                textAlign: TextAlign.center,
                style: SamesoulText.rowSubtitle,
              ),
            ),
          const SizedBox(height: 14),
          for (final sk in state.skillsMarket) ...[
            SamesoulCard(
              color: SamesoulColors.solidSurface.withValues(alpha: 0.92),
              onTap: () => showDialog<void>(
                context: context,
                builder: (_) => SkillDetailDialog(state: state, skill: sk),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: SamesoulColors.line),
                    ),
                    child: Icon(sk.icon, size: 21, color: sk.iconColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                sk.slug,
                                style: SamesoulText.rowTitle,
                              ),
                            ),
                            if (state.isSkillSaving(sk.id))
                              const Padding(
                                padding: EdgeInsets.all(10),
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            else
                              SamesoulSwitch(
                                value: sk.authorized,
                                onChanged: (_) async {
                                  final message = await state
                                      .toggleSkillAuthorized(sk.id);
                                  if (context.mounted) {
                                    showSamesoulToast(context, message);
                                  }
                                },
                              ),
                          ],
                        ),
                        Text(
                          sk.title,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: SamesoulColors.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(sk.triggerDesc, style: SamesoulText.rowSubtitle),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              sk.originLabel,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: SamesoulColors.mutedInk,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (!sk.authorized)
                              const Text(
                                '已停用',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: SamesoulColors.danger,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            Text(
                              '范围：${sk.scopeLock}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: SamesoulColors.brand,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

/// WorkBuddy「连接器」内嵌总览子视图（直接切换 本机·7 | 云端·68 | 其他设备·24）

class _WorkBuddyConnectorsInlineView extends StatelessWidget {
  const _WorkBuddyConnectorsInlineView({required this.state});
  final SamesoulAppState state;

  @override
  Widget build(BuildContext context) {
    final items = state.appConnectors.where((c) => c.tier == state.connectorTier).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
      children: [
        Row(
          children: [
            _TierPill(
              label: '本机 · ${state.localConnectorCount}',
              selected: state.connectorTier == 'local',
              onTap: () => state.setConnectorTier('local'),
            ),
            const SizedBox(width: 8),
            _TierPill(
              label: '云端 · ${state.cloudConnectorCount}',
              selected: state.connectorTier == 'cloud',
              onTap: () => state.setConnectorTier('cloud'),
            ),
            const SizedBox(width: 8),
            _TierPill(
              label: '其他设备 · ${state.deviceConnectorCount}',
              selected: state.connectorTier == 'devices',
              onTap: () => state.setConnectorTier('devices'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SamesoulGroupedList(
          children: [
            for (final c in items)
              Builder(
                builder: (context) {
                  final unlocked = state.isDeviceUnlocked(c);
                  return SamesoulRow(
                    leading: _ConnectorBrandIcon(entry: c),
                    title: c.name,
                    subtitle: c.statusMessage ?? c.subtitle,
                    trailing: c.connected
                        ? const SamesoulBadge.ok('已授权')
                        : Container(
                            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                            decoration: BoxDecoration(
                              color: unlocked ? const Color(0xFFE3EAF4) : const Color(0xFFE1E5EC),
                              borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                            ),
                            child: Text(
                              unlocked ? '连接' : '需先连接',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: unlocked ? const Color(0xFF2878E5) : const Color(0xFF9AA3B2),
                              ),
                            ),
                          ),
                    onTap: () async {
                      if (!unlocked && c.requiredDeviceId != null) {
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DevicesScreen()));
                        showSamesoulToast(context, '请先连接对应设备即可解锁该连接器');
                      } else {
                        final message = await state.toggleAppConnector(c.id);
                        if (context.mounted) {
                          showSamesoulToast(context, message);
                        }
                      }
                    },
                  );
                },
              ),
          ],
        ),
      ],
    );
  }
}

/// 二级页：《我的专家》（保留「+ 创建专家」与「我创建的 | 已启用的」个人专家管理）
class MyExpertsScreen extends StatelessWidget {
  const MyExpertsScreen({super.key});

  void _openCreateExpertDialog(BuildContext context, SamesoulAppState state) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final tagsCtrl = TextEditingController(text: '需求拆解, 竞品追踪, 数据归因');
    final scopeCtrl = TextEditingController(text: '仅限当前授权空间与上传文档');
    bool isTeam = state.myExpertsFilterTeams;
    String category = '产品设计';

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('创建专属专家 / 专家团', style: SamesoulText.cardTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('单人专家'),
                      selected: !isTeam,
                      onSelected: (_) => setModalState(() => isTeam = false),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('多Agent专家团'),
                      selected: isTeam,
                      onSelected: (_) => setModalState(() => isTeam = true),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: isTeam ? '专家团名称（例：出海增长三人团）' : '专家名称（例：AI产品竞品拆解师）',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: '人设与擅长职责描述',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tagsCtrl,
                  decoration: const InputDecoration(
                    labelText: '能力标签（逗号分隔）',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: scopeCtrl,
                  decoration: const InputDecoration(
                    labelText: '🔒 记忆可见范围锁（Samesoul 隐私保护）',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            FilledButton(
              onPressed: () {
                final tagList = tagsCtrl.text
                    .split(RegExp(r'[,，]'))
                    .map((e) => e.trim())
                    .where((e) => e.isNotEmpty)
                    .toList();
                state.createCustomExpert(
                  name: nameCtrl.text,
                  desc: descCtrl.text,
                  category: category,
                  tags: tagList,
                  scope: scopeCtrl.text,
                  isTeam: isTeam,
                );
                Navigator.pop(ctx);
                showSamesoulToast(context, '创建成功！点击右上角「↗ 去上架」即可发布至专家广场 · 亲密度 +15');
              },
              child: const Text('立即创建'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final sourcePool = state.experts.where((e) {
      return state.myExpertsShowPurchased ? e.enabled : e.isCreatedByMe;
    }).toList();

    final q = state.myExpertsSearchQuery.trim().toLowerCase();
    final searchedPool = q.isEmpty
        ? sourcePool
        : sourcePool.where((e) => e.name.toLowerCase().contains(q) || e.desc.toLowerCase().contains(q)).toList();

    final singleCount = searchedPool.where((e) => !e.isTeam).length;
    final teamCount = searchedPool.where((e) => e.isTeam).length;
    final visibleList = searchedPool.where((e) => e.isTeam == state.myExpertsFilterTeams).toList();

    return SamesoulGradientScaffold(
      maxWidth: 960,
      appBar: AppBar(
        title: const Text('我的专家', style: SamesoulText.sectionHeader),
        actions: [
          GestureDetector(
            onTap: () {
              final count = state.publishMyExperts();
              if (count > 0) {
                showSamesoulToast(context, '🚀 已成功将 $count 位自建专家上架至专家广场 · 亲密度 +20');
              } else {
                showSamesoulToast(context, '请先点击右侧「+ 创建专家」，创建后即可一键上架分享');
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFD8DCE3)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.north_east_rounded, size: 15, color: SamesoulColors.ink),
                  SizedBox(width: 4),
                  Text('去上架', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: SamesoulColors.ink)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: GestureDetector(
              onTap: () => _openCreateExpertDialog(context, state),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
                decoration: BoxDecoration(
                  color: const Color(0xFF181B20),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 16, color: Colors.white),
                    SizedBox(width: 4),
                    Text('创建专家', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
        children: [
          // 搜索框：「🔍 搜索我创建的专家」
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: TextField(
              onChanged: state.setMyExpertsSearch,
              decoration: InputDecoration(
                icon: const Icon(Icons.search_rounded, size: 18, color: SamesoulColors.mutedInk),
                hintText: state.myExpertsShowPurchased ? '搜索我已购买 / 启用的专家...' : '搜索我创建的专家...',
                hintStyle: const TextStyle(fontSize: 13, color: SamesoulColors.mutedInk),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 二级状态栏：左侧 `专家 0  专家团 0` + 右侧 `我创建的 | 我购买的`
          Row(
            children: [
              _CountTabButton(
                label: '专家',
                count: singleCount,
                selected: !state.myExpertsFilterTeams,
                onTap: () => state.setMyExpertsFilterTeams(false),
              ),
              const SizedBox(width: 16),
              _CountTabButton(
                label: '专家团',
                count: teamCount,
                selected: state.myExpertsFilterTeams,
                onTap: () => state.setMyExpertsFilterTeams(true),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF1F5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () => state.setMyExpertsPurchasedTab(false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(
                          color: !state.myExpertsShowPurchased ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '我创建的',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: !state.myExpertsShowPurchased ? FontWeight.w700 : FontWeight.w500,
                            color: !state.myExpertsShowPurchased ? SamesoulColors.ink : SamesoulColors.secondaryInk,
                          ),
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => state.setMyExpertsPurchasedTab(true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(
                          color: state.myExpertsShowPurchased ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '我购买的',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: state.myExpertsShowPurchased ? FontWeight.w700 : FontWeight.w500,
                            color: state.myExpertsShowPurchased ? SamesoulColors.ink : SamesoulColors.secondaryInk,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          if (visibleList.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white),
              ),
              child: Column(
                children: [
                  Icon(
                    state.myExpertsFilterTeams ? Icons.groups_2_outlined : Icons.person_add_alt_1_outlined,
                    size: 42,
                    color: SamesoulColors.mutedInk,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    state.myExpertsShowPurchased
                        ? '暂未购买 / 启用${state.myExpertsFilterTeams ? "专家团" : "专家"}'
                        : '你还没有创建过专属${state.myExpertsFilterTeams ? "专家团" : "专家"}',
                    style: SamesoulText.cardTitle,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '可以把你的工作流 SOP 封装为专属专家，挂载 🔒 最小记忆隔离锁，或上架分享',
                    textAlign: TextAlign.center,
                    style: SamesoulText.rowSubtitle,
                  ),
                  const SizedBox(height: 16),
                  SamesoulButton(
                    label: state.myExpertsShowPurchased ? '去专家库挑选' : '+ 立即创建第一个专家',
                    primary: true,
                    onTap: () {
                      if (state.myExpertsShowPurchased) {
                        Navigator.pop(context);
                      } else {
                        _openCreateExpertDialog(context, state);
                      }
                    },
                  ),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 760 ? 2 : 1;
                final spacing = 12.0;
                final itemWidth = (constraints.maxWidth - spacing * (cols - 1)) / cols;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    for (final exp in visibleList)
                      SizedBox(
                        width: itemWidth,
                        child: _WorkBuddyExpertCard(
                          exp: exp,
                          onTap: () {},
                          onToggle: () {
                            state.toggleExpertById(exp.id);
                            showSamesoulToast(context, exp.enabled ? '已启用「${exp.name}」' : '已停用「${exp.name}」');
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _CountTabButton extends StatelessWidget {
  const _CountTabButton({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              color: selected ? SamesoulColors.ink : SamesoulColors.mutedInk,
            ),
          ),
          const SizedBox(width: 5),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 1.5),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF1F5),
              borderRadius: BorderRadius.circular(SamesoulRadius.pill),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: selected ? SamesoulColors.ink : SamesoulColors.mutedInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 二级页：Dreaming 提醒规则自进化
class RulesScreen extends StatefulWidget {
  const RulesScreen({super.key});

  @override
  State<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends State<RulesScreen> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final observing = <int>[];
    final active = <int>[];
    for (int i = 0; i < state.rules.length; i++) {
      state.rules[i].category == 'observing' ? observing.add(i) : active.add(i);
    }

    return SamesoulGradientScaffold(
      appBar: AppBar(title: const Text('提醒规则 (Dreaming 自进化)', style: SamesoulText.cardTitle)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                const Text('你在早报或点子卡片上点「不用」，系统会在夜间自动提炼免打扰分寸规则', style: SamesoulText.rowSubtitle),
                const SizedBox(height: 14),
                if (observing.isNotEmpty) ...[
                  const SamesoulSectionLabel('还在观察（近期从你的反应捕获）'),
                  for (final i in observing) ...[
                    SamesoulCard(
                      color: SamesoulColors.warnBg,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(state.rules[i].title, style: SamesoulText.rowTitle),
                          const SizedBox(height: 4),
                          Text(state.rules[i].source, style: SamesoulText.rowSubtitle),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: SamesoulButton(
                                  label: '转正为正式规则',
                                  primary: true,
                                  onTap: () {
                                    state.promoteObservingRule(i);
                                    showSamesoulToast(context, '已转正生效');
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              SamesoulButton(label: '移除', onTap: () => state.removeRule(i)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
                const SamesoulSectionLabel('已生效规则'),
                SamesoulGroupedList(
                  children: [
                    for (final i in active)
                      SamesoulRow(
                        title: state.rules[i].title,
                        subtitle: state.rules[i].source,
                        trailing: SamesoulSwitch(
                          value: state.rules[i].enabled,
                          onChanged: (_) => state.toggleRule(i),
                        ),
                      ),
                  ],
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
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        decoration: const InputDecoration(
                          hintText: '用一句话立新规矩（例：周末工作消息留到周一早报）...',
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        onSubmitted: (v) {
                          state.addCustomRule(v);
                          _ctrl.clear();
                        },
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        state.addCustomRule(_ctrl.text);
                        _ctrl.clear();
                      },
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(color: SamesoulColors.primary, shape: BoxShape.circle),
                        child: const Icon(Icons.add_rounded, color: Colors.white, size: 19),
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

/// 二级页：完整设置（1:1 复刻截图 125716 & 125721：顶部明信片会员卡 + 模式折叠选择 + 月度用量进度条 + 账单 + 设备/连接应用/技能/聊天工具分组 + 通用 + 通知）
class FullSettingsScreen extends StatefulWidget {
  const FullSettingsScreen({super.key});

  @override
  State<FullSettingsScreen> createState() => _FullSettingsScreenState();
}

class _FullSettingsScreenState extends State<FullSettingsScreen> {
  bool _modeExpanded = true;

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final modes = [
      ('fast', '快速', '响应速度优先', 'Free 可用'),
      ('balanced', '平衡', '根据使用场景，自动选用合适的模型。', 'Free 可用'),
      ('performance', '性能', '始终使用旗舰深度推理模型 + 云电脑并发。', 'Pro 与 Ultra 可用'),
    ];
    final currentModeName = modes.firstWhere((m) => m.$1 == state.thinkingMode, orElse: () => modes[1]).$2;

    return SamesoulGradientScaffold(
      appBar: AppBar(title: const Text('设置', style: SamesoulText.sectionHeader)),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          // 1. 顶部会员卡 + 模式 + 月度用量 + 账单大白卡（1:1 对齐截图 125721）
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(SamesoulRadius.lg),
              border: Border.all(color: Colors.white, width: 1.3),
              boxShadow: SamesoulShadow.card,
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _PostcardMembershipCard(
                  state: state,
                  onManageTap: () {
                    final next = state.vipTier == 'Pro' ? 'Ultra' : 'Pro';
                    state.setVipTier(next);
                    showSamesoulToast(context, '已切换会员预览档位至 $next');
                  },
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1),
                ),

                // 模式标题行（右侧可点击「平衡 ⌄」）
                GestureDetector(
                  onTap: () => setState(() => _modeExpanded = !_modeExpanded),
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('模式', style: SamesoulText.cardTitle),
                            const SizedBox(height: 2),
                            Text('选择 ${state.agentName} 的思考方式。', style: SamesoulText.rowSubtitle),
                          ],
                        ),
                      ),
                      Text(currentModeName, style: SamesoulText.rowSubtitle),
                      const SizedBox(width: 4),
                      Icon(
                        _modeExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: SamesoulColors.secondaryInk,
                      ),
                    ],
                  ),
                ),
                if (_modeExpanded) ...[
                  const SizedBox(height: 12),
                  for (final m in modes) ...[
                    GestureDetector(
                      onTap: () {
                        state.setThinkingMode(m.$1);
                        showSamesoulToast(context, '已切换至「${m.$2}」思考模式');
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F4F8),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(m.$2, style: SamesoulText.cardTitle),
                                  const SizedBox(height: 3),
                                  Text(m.$3, style: SamesoulText.rowSubtitle),
                                  const SizedBox(height: 2),
                                  Text(m.$4, style: const TextStyle(fontSize: 12, color: SamesoulColors.mutedInk)),
                                ],
                              ),
                            ),
                            Icon(
                              state.thinkingMode == m.$1 ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                              color: state.thinkingMode == m.$1 ? const Color(0xFF1F2329) : SamesoulColors.mutedInk,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 8),

                // 月度用量（带进度条与剩余百分比）
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('月度用量', style: SamesoulText.rowTitle),
                          SizedBox(height: 2),
                          Text('2027年1月8日 09:57 重置', style: SamesoulText.rowSubtitle),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('剩余 ${(state.monthlyQuotaRemain * 100).round()}%', style: SamesoulText.rowSubtitle),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: 96,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: state.monthlyQuotaRemain,
                              minHeight: 4.5,
                              backgroundColor: const Color(0xFFE5E7EB),
                              valueColor: const AlwaysStoppedAnimation(SamesoulColors.brandBlue),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right_rounded, size: 20, color: SamesoulColors.mutedInk),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(height: 1),
                ),

                // 账单
                InkWell(
                  onTap: () => showSamesoulToast(context, '当前处于 7 天免费 Pro 试用期，暂无扣费账单'),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('账单', style: SamesoulText.rowTitle),
                      Icon(Icons.chevron_right_rounded, size: 20, color: SamesoulColors.mutedInk),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. 设备 / 连接应用 / 技能 / 连接聊天工具分组（对齐截图 125716 上半部分！）
          SamesoulGroupedList(
            children: [
              SamesoulRow(
                leading: const Icon(Icons.card_giftcard_rounded, color: Color(0xFFF59E0B)),
                title: '邀请好友获得更多额度',
                subtitle: '邀请 1 位好友得 2400 额度 · 我的邀请码 ${state.userInviteCode}',
                onTap: () => showInviteFriendsBonusSheet(context, state),
              ),
              SamesoulRow(
                leading: const Icon(Icons.hub_outlined, color: Color(0xFF0F6CF2)),
                title: 'Agent 模型与输入输出引擎',
                subtitle: '五维输入 → Tool Calling → 四维输出 · ${state.hasLiveLlmGateway ? "已连接真实大模型" : "配置豆包/DeepSeek/OpenAI API Key"}',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AgentModelGatewayScreen())),
              ),
              SamesoulRow(
                title: '家庭空间与捎话授权',
                subtitle: '逐项控制健康/近况对家人的可见性，管理 ${state.familyMembers.length} 位家人',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FamilySpaceScreen())),
              ),
              SamesoulRow(
                title: '官方硬件商城',
                subtitle: 'AI 随身录音吊坠/卡片、智能戒指、耳夹耳机、客厅声纹音箱',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HardwareMallScreen())),
              ),
              SamesoulRow(
                title: '设备',
                subtitle: '云电脑、手机和其他设备',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DevicesScreen())),
              ),
              SamesoulRow(
                title: '连接应用',
                subtitle: '本机 · ${state.localConnectorCount} | 云端 · ${state.cloudConnectorCount} | 其他设备 · ${state.deviceConnectorCount}',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AppConnectorsScreen())),
              ),
              SamesoulRow(
                title: '技能',
                subtitle: '管理 ${state.agentName} 可使用的技能',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SkillsMarketScreen())),
              ),
              SamesoulRow(
                title: '连接聊天工具',
                subtitle: '在微信、Discord、Telegram 中使用 ${state.agentName}',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChatChannelsScreen())),
              ),
              SamesoulRow(
                leading: const Icon(Icons.account_balance_wallet_outlined, color: SamesoulColors.ink),
                title: '钱包与安全凭证存储库',
                subtitle: '单笔 ¥${state.walletSingleLimit.toInt()} 门禁限额 · ${state.credentialVaultItems.length} 项加密托管凭证',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MuseVaultAndWalletScreen())),
              ),
              SamesoulRow(
                leading: const Icon(Icons.palette_outlined, color: SamesoulColors.ink),
                title: '外观',
                subtitle: '聊天主题色板、虚拟形象大小与${state.appearanceBrightnessMode}模式',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MuseAppearanceScreen())),
              ),
              SamesoulRow(
                leading: const Icon(Icons.phone_in_talk_outlined, color: SamesoulColors.ink),
                title: '声音和虚拟形象',
                subtitle: '${state.selectedVoiceName} · 实时虚拟形象与后台对话',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MuseVoiceAndAvatarScreen())),
              ),
              SamesoulRow(
                leading: const Icon(Icons.security_rounded, color: SamesoulColors.ink),
                title: '数据控制（把记忆导入 / 导出 / 重置）',
                subtitle: '跨 AI 便携记忆迁移、已归档旁聊与全量数据下载',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MuseDataControlsScreen())),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 3. 通用（账号设置 / 语言 简体中文）
          const SamesoulSectionLabel('通用'),
          SamesoulGroupedList(
            children: [
              SamesoulRow(
                title: '账号设置',
                onTap: () => showSamesoulToast(context, '当前登录账号：${state.userEmail} · 支持数据全量导出'),
              ),
              SamesoulRow(
                title: '语言',
                trailing: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('简体中文', style: SamesoulText.rowSubtitle),
                    SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, size: 18, color: SamesoulColors.mutedInk),
                  ],
                ),
                onTap: () => showSamesoulToast(context, '当前界面语言：简体中文'),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 4. 通知（接收消息通知 / 消息通知 / 即将开始的会议 / 后台服务）
          const SamesoulSectionLabel('通知'),
          SamesoulGroupedList(
            children: [
              SamesoulRow(
                title: '接收消息通知',
                subtitle: '关闭通知可能会导致连接中断。',
                trailing: SamesoulSwitch(
                  value: state.notifyMaster,
                  onChanged: (_) => state.toggleNotifySetting('master'),
                ),
              ),
              SamesoulRow(
                title: '消息通知',
                trailing: SamesoulSwitch(
                  value: state.notifyMessages,
                  onChanged: (_) => state.toggleNotifySetting('messages'),
                ),
              ),
              SamesoulRow(
                title: '即将开始的会议',
                trailing: SamesoulSwitch(
                  value: state.notifyMeetings,
                  onChanged: (_) => state.toggleNotifySetting('meetings'),
                ),
              ),
              SamesoulRow(
                title: '后台服务',
                subtitle: '应用在后台时保持连接。',
                trailing: SamesoulSwitch(
                  value: state.backgroundKeepAlive,
                  onChanged: (_) => state.toggleNotifySetting('keepalive'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 5. 关于 & 主题配色
          const SamesoulSectionLabel('关于与外观'),
          SamesoulCard(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in HomeTheme.values)
                  GestureDetector(
                    onTap: () => state.setHomeTheme(t),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: state.homeTheme == t ? SamesoulColors.primary : Colors.white,
                        borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                      ),
                      child: Text(
                        t.displayName,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: state.homeTheme == t ? Colors.white : SamesoulColors.ink,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SamesoulButton(
            label: '恢复初始演示状态',
            onTap: () {
              state.resetDemoData();
              Navigator.pop(context);
              showSamesoulToast(context, '已恢复初始演示数据');
            },
          ),
        ],
      ),
    );
  }
}

/// 二级页：后台优化（1:1 复刻截图 125709：电池优化 + 数据使用）
class BackgroundOptScreen extends StatelessWidget {
  const BackgroundOptScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    return SamesoulGradientScaffold(
      appBar: AppBar(title: const Text('后台优化', style: SamesoulText.sectionHeader)),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          SamesoulGroupedList(
            children: [
              SamesoulRow(
                leading: const Icon(Icons.battery_charging_full_rounded, color: SamesoulColors.ink),
                title: '电池优化',
                subtitle: '允许无限制电池使用',
                onTap: () {
                  state.toggleNotifySetting('battery');
                  showSamesoulToast(context, '电池优化无限制已确认开启');
                },
              ),
              SamesoulRow(
                leading: const Icon(Icons.donut_large_rounded, color: SamesoulColors.ink),
                title: '数据使用',
                subtitle: '允许无限制后台数据',
                onTap: () {
                  state.toggleNotifySetting('bgdata');
                  showSamesoulToast(context, '无限制后台数据已确认开启');
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '为确保 ${state.agentName} 在后台稳定运行，请关闭电池优化，并允许此应用无限制使用。',
              style: SamesoulText.rowSubtitle,
            ),
          ),
        ],
      ),
    );
  }
}
