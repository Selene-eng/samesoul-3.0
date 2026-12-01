import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';

/// Tab 4：小同主页与配置中枢（1:1 融合 Today 截图 #33–#50：邮戳会员卡 + 亲密度 + 三端连接应用 + 连接聊天工具 + 技能市场 + Dreaming 规则 + 思考模式与后台保活）
class MeTab extends StatelessWidget {
  const MeTab({super.key});

  void _editAgentName(BuildContext context, SamesoulAppState state) {
    final ctrl = TextEditingController(text: state.agentName);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('修改个人 Agent 称呼', style: SamesoulText.cardTitle),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: '输入新名字', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              state.setAgentName(ctrl.text);
              Navigator.pop(ctx);
              showSamesoulToast(context, '已改名为「${state.agentName}」');
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final activeRulesCount = state.rules.where((r) => r.category != 'observing' && r.enabled).length;
    final observingCount = state.rules.where((r) => r.category == 'observing').length;
    final modeLabel = switch (state.thinkingMode) {
      'fast' => '快速（端侧响应优先）',
      'performance' => '性能（旗舰模型 + 云端沙盒）',
      _ => '平衡（智能端云路由）',
    };

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        children: [
          Row(
            children: [
              const SamesoulMascotAvatar(size: 32),
              const SizedBox(width: 10),
              Text(state.agentName, style: SamesoulText.heroTitle),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => _editAgentName(context, state),
                child: const Icon(Icons.edit_outlined, size: 18, color: SamesoulColors.secondaryInk),
              ),
              const Spacer(),
              SamesoulButton(
                label: '注册引导',
                onTap: () => state.setShowOnboarding(true),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FullSettingsScreen()),
                ),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: SamesoulColors.solidSurface,
                    shape: BoxShape.circle,
                    boxShadow: SamesoulShadow.card,
                  ),
                  child: const Icon(Icons.settings_outlined, size: 20, color: SamesoulColors.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 1. 明信片邮戳感 Pro 会员卡（复刻截图 #46 / #47 质感）
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF6F8FE), Color(0xFFFCF3E8)],
              ),
              borderRadius: BorderRadius.circular(SamesoulRadius.lg),
              border: Border.all(color: Colors.white, width: 1.4),
              boxShadow: SamesoulShadow.card,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Stack(
                  children: [
                    Positioned(
                      right: -14,
                      top: -14,
                      child: Container(
                        width: 112,
                        height: 112,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0x262F7DE1), width: 1.5),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'SAMESOUL\n3.0 STAMP',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0x382F7DE1)),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 22, 18, 16),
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
                                        style: SamesoulText.cardTitle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    SamesoulBadge(
                                      state.vipTier,
                                      bg: const Color(0xFFEDE9FE),
                                      fg: const Color(0xFF5B21B6),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(state.userEmail, style: SamesoulText.rowSubtitle),
                              ],
                            ),
                          ),
                          const Text('2026.12.1', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: SamesoulColors.secondaryInk)),
                        ],
                      ),
                    ),
                  ],
                ),
                Container(
                  color: Colors.white.withValues(alpha: 0.72),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '7 天免费试用 · 端侧日常感知 0 额度消耗',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: SamesoulColors.vipGold),
                            ),
                            Text(
                              '全部 Pro 沙盒已开启 · 月度余量 ${(state.monthlyQuotaRemain * 100).round()}%',
                              style: const TextStyle(fontSize: 11.5, color: SamesoulColors.secondaryInk),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SamesoulButton(
                        label: '管理',
                        primary: true,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const FullSettingsScreen()),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. 亲密度成长卡片（点击进入截图 #33–#35 亲密度积分任务页）
          SamesoulCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const IntimacyScreen()),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: SamesoulColors.brandBlueBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.hub_rounded, color: SamesoulColors.brandBlue, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text('亲密度 · 默契', style: SamesoulText.rowTitle),
                          const SizedBox(width: 6),
                          SamesoulBadge.blue('${state.intimacyScore} 积分'),
                        ],
                      ),
                      const SizedBox(height: 3),
                      const Text('完成记忆更新、连接应用或定时任务可升至「相伴」', style: SamesoulText.rowSubtitle),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: SamesoulColors.mutedInk),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3. 连接与能力中心（对齐截图 #36–#45, #48–#50）
          const SamesoulSectionLabel('生态连接与能力扩展'),
          SamesoulGroupedList(
            children: [
              SamesoulRow(
                leading: const Icon(Icons.apps_rounded, color: SamesoulColors.brandBlue),
                title: '连接应用',
                subtitle: '本机·${state.localConnectorCount} | 云端·${state.cloudConnectorCount} | 其他设备与 Mac·${state.deviceConnectorCount}（已连 ${state.connectedTotalCount} 项）',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AppConnectorsScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.forum_outlined, color: Color(0xFF16A34A)),
                title: '连接聊天工具',
                subtitle: '在微信、企业微信、飞书、Telegram、Discord 中使用${state.agentName}',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ChatChannelsScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.extension_outlined, color: Color(0xFF9333EA)),
                title: '能力中心（9位专家 & 技能市场）',
                subtitle: '全局管理 ${state.experts.length} 位专家、${state.skillsMarket.length} 项技能与🔒记忆隔离锁',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SkillsMarketScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.tune_rounded, color: Color(0xFFD97706)),
                title: '提醒规则（Dreaming 自进化）',
                subtitle: '$activeRulesCount 条生效，$observingCount 条观察中（点不用自动学习分寸）',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RulesScreen()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 4. 思考模式与系统保活设置（对齐截图 #44–#47）
          const SamesoulSectionLabel('思考方式与后台守护'),
          SamesoulGroupedList(
            children: [
              SamesoulRow(
                leading: const Icon(Icons.psychology_alt_outlined, color: SamesoulColors.ink),
                title: '思考模式',
                subtitle: modeLabel,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FullSettingsScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.battery_charging_full_rounded, color: SamesoulColors.memoryGreen),
                title: '后台优化',
                subtitle: '电池无限制与后台数据保活，确保合上手机不断连',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BackgroundOptScreen()),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.palette_outlined, color: SamesoulColors.brandBlue),
                title: '外观配色与数据主权',
                subtitle: '当前：${state.homeTheme.displayName} · 支持一键导出全部记忆文件夹',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FullSettingsScreen()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 二级页：亲密度（1:1 复刻截图 #33–#35：默契 700 / 相伴 1,500 节点 + 如何积累积分卡片）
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
          // 等级里程碑（对齐截图 #33）
          Row(
            children: [
              Column(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: state.intimacyScore >= 700 ? SamesoulColors.brandBlue : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                  Container(width: 2, height: 52, color: Colors.white.withValues(alpha: 0.7)),
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: state.intimacyScore >= 1500 ? SamesoulColors.brandBlue : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  children: [
                    SamesoulCard(
                      color: SamesoulColors.solidSurface.withValues(alpha: 0.88),
                      child: Row(
                        children: [
                          const Icon(Icons.hub_outlined, color: SamesoulColors.brandBlue),
                          const SizedBox(width: 10),
                          const Expanded(child: Text('默契（已达成）', style: SamesoulText.rowTitle)),
                          Text('当前 ${state.intimacyScore} / 700 积分', style: SamesoulText.rowSubtitle),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SamesoulCard(
                      color: SamesoulColors.glassCard,
                      child: const Row(
                        children: [
                          Icon(Icons.auto_awesome_outlined, color: SamesoulColors.secondaryInk),
                          SizedBox(width: 10),
                          Expanded(child: Text('相伴', style: SamesoulText.rowTitle)),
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
              color: SamesoulColors.solidSurface.withValues(alpha: 0.88),
              onTap: () {
                if (q.actionRoute == 'tasks' || q.actionRoute == 'work_tasks') {
                  Navigator.pop(context);
                  state.setTab(2);
                } else if (q.actionRoute == 'memory' || q.actionRoute == 'mem_wiki') {
                  Navigator.pop(context);
                  state.setMemorySubTab(0);
                } else if (q.actionRoute == 'today' || q.actionRoute == 'work_today') {
                  Navigator.pop(context);
                  state.setTab(1);
                } else if (q.actionRoute == 'connectors_devices' || q.actionRoute == 'conn_devices') {
                  state.setConnectorTier('devices');
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AppConnectorsScreen()));
                } else if (q.actionRoute == 'chat_channels') {
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChatChannelsScreen()));
                }
              },
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(q.title, style: SamesoulText.rowTitle),
                        const SizedBox(height: 4),
                        Text(q.subtitle, style: SamesoulText.rowSubtitle),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                    ),
                    child: Text('+${q.points}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 6),
                  q.completed
                      ? const Icon(Icons.check_circle_rounded, size: 19, color: SamesoulColors.brandBlue)
                      : const Icon(Icons.chevron_right_rounded, size: 19, color: SamesoulColors.mutedInk),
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

/// 二级页：连接应用（1:1 复刻截图 #36, #48–#50：本机·7 | 云端·68 | 其他设备·24 + 已授权 / 可用）
class AppConnectorsScreen extends StatelessWidget {
  const AppConnectorsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final items = state.appConnectors.where((c) => c.tier == state.connectorTier).toList();
    final connected = items.where((c) => c.connected).toList();
    final available = items.where((c) => !c.connected).toList();

    return SamesoulGradientScaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          const Text('连接应用', style: SamesoulText.heroTitle),
          const SizedBox(height: 4),
          const Text('连接服务与数据，让我更好地帮助你（默认最小权限，写入必经门禁）', style: SamesoulText.rowSubtitle),
          const SizedBox(height: 14),

          // 三端分栏胶囊（本机 · 云端 · 其他设备）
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
          const SizedBox(height: 18),

          if (connected.isNotEmpty) ...[
            const SamesoulSectionLabel('已授权'),
            SamesoulGroupedList(
              children: [
                for (final c in connected)
                  SamesoulRow(
                    leading: _AppIconBox(icon: c.icon, bg: c.iconBg),
                    title: c.name,
                    subtitle: c.subtitle,
                    trailing: const SamesoulBadge.ok('已连接'),
                    onTap: () {
                      state.toggleAppConnector(c.id);
                      showSamesoulToast(context, '已断开「${c.name}」授权');
                    },
                  ),
              ],
            ),
            const SizedBox(height: 18),
          ],

          if (available.isNotEmpty) ...[
            const SamesoulSectionLabel('可用'),
            SamesoulGroupedList(
              children: [
                for (final c in available)
                  SamesoulRow(
                    leading: _AppIconBox(icon: c.icon, bg: c.iconBg),
                    title: c.name,
                    subtitle: c.subtitle,
                    trailing: GestureDetector(
                      onTap: () {
                        state.toggleAppConnector(c.id);
                        showSamesoulToast(context, '已授权连接「${c.name}」 · 亲密度 +20');
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                        decoration: BoxDecoration(
                          color: c.requiresParentFirst ? const Color(0xFFE5E7EB) : const Color(0xFFE0ECFB),
                          borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                        ),
                        child: Text(
                          c.requiresParentFirst ? '需先连Mac' : '连接',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.requiresParentFirst ? SamesoulColors.mutedInk : SamesoulColors.brandBlue,
                          ),
                        ),
                      ),
                    ),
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? SamesoulColors.solidSurface : Colors.black.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(SamesoulRadius.pill),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? SamesoulColors.ink : SamesoulColors.secondaryInk,
          ),
        ),
      ),
    );
  }
}

class _AppIconBox extends StatelessWidget {
  const _AppIconBox({required this.icon, required this.bg});
  final IconData icon;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: Colors.white, size: 20),
    );
  }
}

/// 二级页：连接聊天工具（1:1 复刻截图 #43：WeChat / 企业微信 / 飞书 / Telegram / Slack / Discord）
class ChatChannelsScreen extends StatelessWidget {
  const ChatChannelsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final icons = <String, (IconData, Color)>{
      'WeChat（微信服务号转发 & 提醒）': (Icons.chat_rounded, const Color(0xFF22C55E)),
      '企业微信客服号': (Icons.business_center_rounded, const Color(0xFF2563EB)),
      '飞书机器人 (Lark)': (Icons.send_rounded, const Color(0xFF06B6D4)),
      'Telegram': (Icons.near_me_rounded, const Color(0xFF0EA5E9)),
      'Slack': (Icons.tag_rounded, const Color(0xFF7C3AED)),
      'Discord': (Icons.gamepad_rounded, const Color(0xFF4F46E5)),
    };

    return SamesoulGradientScaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          const Text('连接聊天工具', style: SamesoulText.heroTitle),
          const SizedBox(height: 4),
          Text('连接常用消息平台，不打开 App 也能直接把任务转发给${state.agentName}', style: SamesoulText.rowSubtitle),
          const SizedBox(height: 18),
          const SamesoulSectionLabel('可用消息平台'),
          SamesoulGroupedList(
            children: [
              for (final entry in state.chatChannels.entries)
                SamesoulRow(
                  leading: _AppIconBox(
                    icon: icons[entry.key]?.$1 ?? Icons.chat_bubble_rounded,
                    bg: icons[entry.key]?.$2 ?? SamesoulColors.brandBlue,
                  ),
                  title: entry.key,
                  subtitle: entry.value ? '已绑定 · 支持转发即记与主动消息送达' : '点击一键授权机器人接入',
                  trailing: GestureDetector(
                    onTap: () {
                      state.toggleChatChannel(entry.key);
                      showSamesoulToast(
                        context,
                        (state.chatChannels[entry.key] ?? false) ? '已连接 ${entry.key} · 亲密度 +20' : '已断开连接',
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: entry.value ? SamesoulColors.okBg : const Color(0xFFE0ECFB),
                        borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                      ),
                      child: Text(
                        entry.value ? '已连接' : '连接',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: entry.value ? SamesoulColors.memoryGreen : SamesoulColors.brandBlue,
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

/// 二级页：技能市场（1:1 复刻截图 #37–#39, #41：官方/未授权标签 + 右上角「创建你的技能 / 安装社区技能」菜单 + Samesoul 记忆可见锁）
class SkillsMarketScreen extends StatelessWidget {
  const SkillsMarketScreen({super.key});

  void _openCreateSkillModal(BuildContext context, SamesoulAppState state, {required bool isCommunity}) {
    final slugCtrl = TextEditingController(text: isCommunity ? 'arxiv-daily-digest' : 'client-visit-brief');
    final titleCtrl = TextEditingController(text: isCommunity ? '社区精选：arXiv 论文精读简报' : '客户拜访前 10 分钟速览');
    final descCtrl = TextEditingController(
      text: isCommunity
          ? '每天早上从最新论文中筛出与你研究主题最相关的 3 篇，说明创新点与局限。'
          : '检测到拜访日程前 10 分钟，自动调取客户人物页与过往报价承诺播报到耳机。',
    );
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isCommunity ? '安装社区技能' : '创建你的专属技能', style: SamesoulText.cardTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: slugCtrl,
              decoration: const InputDecoration(labelText: '技能标识 (Slug)', border: OutlineInputBorder(), isDense: true),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: '技能名称', border: OutlineInputBorder(), isDense: true),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: '触发条件与工作流说明', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              state.addNewSkill(slug: slugCtrl.text, title: titleCtrl.text, desc: descCtrl.text);
              Navigator.pop(ctx);
              showSamesoulToast(context, '技能已安装并自动开启最小记忆隔离锁');
            },
            child: Text(isCommunity ? '安装启用' : '创建'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    return SamesoulGradientScaffold(
      appBar: AppBar(
        title: const Text('能力中心（专家与技能）', style: SamesoulText.sectionHeader),
        actions: [
          // 复刻截图 #39 右上角「+」弹出菜单：创建你的技能 / 安装社区技能
          PopupMenuButton<String>(
            icon: const Icon(Icons.add_rounded, size: 24),
            onSelected: (v) => _openCreateSkillModal(context, state, isCommunity: v == 'community'),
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
                value: 'community',
                child: Row(
                  children: [
                    Icon(Icons.download_for_offline_outlined, size: 20),
                    SizedBox(width: 10),
                    Text('安装社区技能'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
        children: [
          const Text('全局控制 9 位专家开关、🔒记忆可见范围，以及一键/定时触发的领域技能库', style: SamesoulText.rowSubtitle),
          const SizedBox(height: 14),
          const SamesoulSectionLabel('9 位专家总控台（空间植入 & 全局常驻）'),
          SamesoulGroupedList(
            children: [
              for (int i = 0; i < state.experts.length; i++)
                SamesoulRow(
                  title: state.experts[i].name,
                  subtitle: '${state.experts[i].desc}\n🔒 可见：${state.experts[i].scope}${state.experts[i].spaceName != null ? " · 已植入「${state.experts[i].spaceName}」空间" : ""}',
                  trailing: SamesoulSwitch(
                    value: state.experts[i].enabled,
                    onChanged: (_) => state.toggleExpert(i),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          const SamesoulSectionLabel('技能市场 (Skills · 受最小记忆隔离锁保护)'),
          for (final sk in state.skillsMarket) ...[
            SamesoulCard(
              color: SamesoulColors.solidSurface.withValues(alpha: 0.88),
              onTap: () {
                state.toggleSkillAuthorized(sk.id);
                showSamesoulToast(context, sk.authorized ? '已启用技能「${sk.slug}」' : '已停用技能「${sk.slug}」');
              },
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: SamesoulColors.line),
                    ),
                    child: Icon(sk.icon, size: 20, color: sk.iconColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(sk.slug, style: SamesoulText.rowTitle)),
                            SamesoulSwitch(
                              value: sk.authorized,
                              onChanged: (_) => state.toggleSkillAuthorized(sk.id),
                            ),
                          ],
                        ),
                        Text(sk.title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: SamesoulColors.ink)),
                        const SizedBox(height: 3),
                        Text(sk.triggerDesc, style: SamesoulText.rowSubtitle),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              sk.isOfficial ? '官方' : '社区导入',
                              style: const TextStyle(fontSize: 11.5, color: SamesoulColors.mutedInk, fontWeight: FontWeight.w600),
                            ),
                            if (!sk.authorized)
                              const Text('未授权', style: TextStyle(fontSize: 11.5, color: SamesoulColors.danger, fontWeight: FontWeight.w700)),
                            Text('🔒 可见：${sk.scopeLock}', style: const TextStyle(fontSize: 11.5, color: SamesoulColors.brand)),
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

/// 二级页：完整设置（1:1 复刻截图 #45–#47：快速/平衡/性能三档思考模式 + 月度用量 + 通知开关 + 主题配色）
class FullSettingsScreen extends StatelessWidget {
  const FullSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final modes = [
      ('fast', '快速', '端侧轻量响应优先 · 日常闪念与分类 0 额度消耗', 'Free 可用'),
      ('balanced', '平衡', '根据场景自动选用最合适的端云混合模型', 'Free 与 Pro 可用'),
      ('performance', '性能', '始终启用最强深度推理模型 + 多并发云端沙盒', 'Pro 与 Ultra 可用'),
    ];

    return SamesoulGradientScaffold(
      appBar: AppBar(title: const Text('设置', style: SamesoulText.sectionHeader)),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text('模式', style: SamesoulText.cardTitle),
          const SizedBox(height: 2),
          Text('选择 ${state.agentName} 的思考方式', style: SamesoulText.rowSubtitle),
          const SizedBox(height: 10),
          for (final m in modes) ...[
            SamesoulCard(
              color: SamesoulColors.solidSurface.withValues(alpha: 0.9),
              onTap: () {
                state.setThinkingMode(m.$1);
                showSamesoulToast(context, '已切换至「${m.$2}」思考模式');
              },
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.$2, style: SamesoulText.rowTitle),
                        const SizedBox(height: 3),
                        Text(m.$3, style: SamesoulText.rowSubtitle),
                        const SizedBox(height: 2),
                        Text(m.$4, style: const TextStyle(fontSize: 11.5, color: SamesoulColors.mutedInk)),
                      ],
                    ),
                  ),
                  Icon(
                    state.thinkingMode == m.$1 ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: state.thinkingMode == m.$1 ? SamesoulColors.ink : SamesoulColors.mutedInk,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],

          const SizedBox(height: 10),
          SamesoulGroupedList(
            children: [
              SamesoulRow(
                title: '月度用量',
                subtitle: '2027年1月1日 00:00 重置',
                trailing: Text('剩余 ${(state.monthlyQuotaRemain * 100).round()}%', style: SamesoulText.rowSubtitle),
              ),
              SamesoulRow(
                title: '会员档位切换体验',
                subtitle: '当前：${state.vipTier}（点击切换 Pro / Ultra）',
                onTap: () {
                  final next = state.vipTier == 'Pro' ? 'Ultra' : 'Pro';
                  state.setVipTier(next);
                  showSamesoulToast(context, '已切换至 $next 档位');
                },
              ),
            ],
          ),

          const SizedBox(height: 18),
          const SamesoulSectionLabel('通知与后台服务（对齐截图 #45）'),
          SamesoulGroupedList(
            children: [
              SamesoulRow(
                title: '接收消息通知',
                subtitle: '关闭通知可能会导致主动跟进送达延迟',
                trailing: SamesoulSwitch(
                  value: state.notifyMaster,
                  onChanged: (_) => state.toggleNotifySetting('master'),
                ),
              ),
              SamesoulRow(
                title: '早晚报与退信异常通知',
                trailing: SamesoulSwitch(
                  value: state.notifyMessages,
                  onChanged: (_) => state.toggleNotifySetting('messages'),
                ),
              ),
              SamesoulRow(
                title: '即将开始的会议（耳机悄悄播报）',
                trailing: SamesoulSwitch(
                  value: state.notifyMeetings,
                  onChanged: (_) => state.toggleNotifySetting('meetings'),
                ),
              ),
              SamesoulRow(
                title: '后台服务保活',
                subtitle: '应用在后台时保持与云端沙盒连接',
                trailing: SamesoulSwitch(
                  value: state.backgroundKeepAlive,
                  onChanged: (_) => state.toggleNotifySetting('keepalive'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),
          const SamesoulSectionLabel('画布渐变主题配色'),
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

          const SizedBox(height: 16),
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

/// 二级页：后台优化（1:1 复刻截图 #44：电池优化 + 数据使用）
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
                subtitle: '允许无限制电池使用，保障随身声纹与提醒准时送达',
                trailing: SamesoulSwitch(
                  value: state.batteryUnrestricted,
                  onChanged: (_) => state.toggleNotifySetting('battery'),
                ),
              ),
              SamesoulRow(
                leading: const Icon(Icons.data_usage_rounded, color: SamesoulColors.ink),
                title: '数据使用',
                subtitle: '允许无限制后台数据同步云端沙盒结果',
                trailing: SamesoulSwitch(
                  value: state.bgDataUnrestricted,
                  onChanged: (_) => state.toggleNotifySetting('bgdata'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '为确保 ${state.agentName} 在合上手机后稳定运行，建议关闭系统电池限制并允许后台网络同步。',
            style: SamesoulText.rowSubtitle,
          ),
        ],
      ),
    );
  }
}
