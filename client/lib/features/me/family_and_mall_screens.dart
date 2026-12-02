import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';
import 'me_screens.dart';

/// 二级页：《家庭空间》（家庭成员绑定、家人之间捎话与健康/近况逐项授权、家庭共享提醒、客厅声纹音箱联动）
class FamilySpaceScreen extends StatelessWidget {
  const FamilySpaceScreen({super.key});

  void _openInviteMemberDialog(BuildContext context, SamesoulAppState state) {
    final nameCtrl = TextEditingController();
    final relCtrl = TextEditingController(text: '外婆 · 长辈关怀');
    final noteCtrl = TextEditingController(text: '饮食清淡软烂，每天早上 8:30 慢速语音提醒降压药');

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('邀请家人加入家庭空间', style: SamesoulText.cardTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '每位家人拥有完全独立的个人记忆库，仅在双方明确开启的开关范围内支持捎话与健康提醒。',
                style: SamesoulText.rowSubtitle,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: '家人称呼（例：外婆 / 妹妹）',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: relCtrl,
                decoration: const InputDecoration(
                  labelText: '关系标签',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: '饮食忌口与照护备注',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              state.inviteFamilyMember(
                name: nameCtrl.text,
                relation: relCtrl.text,
                careNote: noteCtrl.text,
              );
              Navigator.pop(ctx);
              showSamesoulToast(context, '已生成专属家庭邀请并默认开启隐私隔离 · 亲密度 +15');
            },
            child: const Text('发送邀请'),
          ),
        ],
      ),
    );
  }

  void _openSendRelaySheet(BuildContext context, SamesoulAppState state, {String? initialTarget}) {
    String selectedTarget = initialTarget ?? state.familyMembers.first.name;
    final contentCtrl = TextEditingController();
    String selectedTiming = '今晚 19:30 · 客厅声纹音箱温柔播报';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SamesoulColors.solidSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SamesoulRadius.lg)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('让${state.agentName}帮我给家人捎句话', style: SamesoulText.cardTitle),
                  const SamesoulBadge.ok('温柔择机传达'),
                ],
              ),
              const SizedBox(height: 6),
              const Text('自动把生硬催促转化为温和口吻，并在对方方便或经过客厅音箱时播报。', style: SamesoulText.rowSubtitle),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in state.familyMembers)
                    ChoiceChip(
                      label: Text('${m.avatarEmoji} ${m.name}'),
                      selected: selectedTarget == m.name,
                      onSelected: (_) => setModalState(() => selectedTarget = m.name),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: contentCtrl,
                maxLines: 2,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: '例：提醒妈妈明天降温出门戴围巾，周四上午空腹去查血压...',
                  filled: true,
                  fillColor: const Color(0xFFF5F7FB),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(SamesoulRadius.md),
                    borderSide: const BorderSide(color: SamesoulColors.line),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final t in ['今晚 19:30 · 客厅声纹音箱温柔播报', '明早 08:30 · 微信/早报顺带提醒'])
                    ChoiceChip(
                      label: Text(t, style: const TextStyle(fontSize: 11.5)),
                      selected: selectedTiming == t,
                      onSelected: (_) => setModalState(() => selectedTiming = t),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: SamesoulButton(
                  label: '确认派发家庭捎话 (+10 亲密度)',
                  primary: true,
                  onTap: () {
                    final text = contentCtrl.text.trim().isEmpty
                        ? '天冷降温记得加件外套，周四上午社区医院复查血压别忘啦'
                        : contentCtrl.text.trim();
                    state.addFamilyRelayReminder(
                      targetMember: selectedTarget,
                      content: text,
                      timeTag: selectedTiming,
                    );
                    Navigator.pop(ctx);
                    showSamesoulToast(context, '已安排给「$selectedTarget」温柔捎话 · 亲密度 +10');
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final speakerConnected = state.deviceNodes.any((d) => d.id == 'dev_home_speaker' && d.connected);

    return SamesoulGradientScaffold(
      maxWidth: 720,
      appBar: AppBar(
        title: const Text('家庭空间', style: SamesoulText.sectionHeader),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: GestureDetector(
              onTap: () => _openInviteMemberDialog(context, state),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF181B20),
                  borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.person_add_alt_1_rounded, size: 15, color: Colors.white),
                    SizedBox(width: 5),
                    Text('邀请家人', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
        children: [
          // 1. 顶部家庭空间总览与声纹隔离守护卡
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFF7ED), Color(0xFFFFEDD5), Color(0xFFFEF3C7)],
              ),
              borderRadius: BorderRadius.circular(SamesoulRadius.lg),
              border: Border.all(color: Colors.white, width: 1.5),
              boxShadow: SamesoulShadow.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: const Text('🏡', style: TextStyle(fontSize: 24)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(state.familySpaceName, style: SamesoulText.cardTitle),
                          const SizedBox(height: 3),
                          Text(
                            '已连接 ${state.familyMembers.length} 位家人 · 🔒 个人聊天与私密记忆物理隔离',
                            style: const TextStyle(fontSize: 12.5, color: Color(0xFF9A3412), fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.86),
                    borderRadius: BorderRadius.circular(SamesoulRadius.md),
                  ),
                  child: Row(
                    children: [
                      const Text('🔊', style: TextStyle(fontSize: 18)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          speakerConnected
                              ? '客厅声纹音箱在线 · 声纹认人，一家人各用各的'
                              : '客厅声纹音箱未连接 · 点击前往设备或商城查看',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: SamesoulColors.ink),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _openSendRelaySheet(context, state),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEA580C),
                            borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                          ),
                          child: const Text(
                            '+ 给家人捎话',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 2. 家庭共享提醒与温柔捎话队列
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SamesoulSectionLabel('家庭共享提醒与捎话动态'),
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  state.setTaskCategory('家庭');
                  state.setTaskViewMode(0);
                  state.setTab(2);
                },
                icon: const Icon(Icons.auto_awesome_outlined, size: 15),
                label: const Text('家庭任务模板 ›', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          SamesoulGroupedList(
            children: [
              for (final rem in state.familyReminders)
                SamesoulRow(
                  leading: Icon(
                    rem.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    color: rem.done ? SamesoulColors.memoryGreen : const Color(0xFFEA580C),
                  ),
                  title: rem.title,
                  subtitle: '${rem.timeTag} · ${rem.targetLabel}\n${rem.sourceHint}',
                  trailing: SamesoulBadge(
                    rem.done ? '已传达' : '待触发',
                    bg: rem.done ? SamesoulColors.okBg : const Color(0xFFFFEDD5),
                    fg: rem.done ? SamesoulColors.memoryGreen : const Color(0xFFC2410C),
                  ),
                  onTap: () {
                    state.toggleFamilyReminderDone(rem.id);
                    showSamesoulToast(context, rem.done ? '已标记该家庭提醒完成' : '已恢复待触发状态');
                  },
                ),
            ],
          ),
          const SizedBox(height: 20),

          // 3. 家庭成员绑定与逐项授权卡片
          const SamesoulSectionLabel('家庭成员绑定 · 捎话与健康可见授权'),
          const SizedBox(height: 6),
          for (final member in state.familyMembers) ...[
            SamesoulCard(
              color: Colors.white.withValues(alpha: 0.92),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: member.avatarBg,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        alignment: Alignment.center,
                        child: Text(member.avatarEmoji, style: const TextStyle(fontSize: 22)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(member.name, style: SamesoulText.cardTitle),
                                const SizedBox(width: 8),
                                Text(member.relation, style: SamesoulText.rowSubtitle),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(member.statusSummary, style: const TextStyle(fontSize: 12.5, color: SamesoulColors.secondaryInk)),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          state.toggleFamilyMemberPermission(member.id, 'voiceprint');
                          showSamesoulToast(
                            context,
                            member.voiceprintBound ? '已激活「${member.name}」端侧声纹识别' : '已暂停「${member.name}」声纹识别',
                          );
                        },
                        child: SamesoulBadge(
                          member.voiceprintBound ? '🎙️ 声纹已绑' : '+ 录声纹',
                          bg: member.voiceprintBound ? SamesoulColors.okBg : const Color(0xFFF1F5F9),
                          fg: member.voiceprintBound ? SamesoulColors.memoryGreen : SamesoulColors.secondaryInk,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '📌 忌口与关怀：${member.dietAndCareNote}',
                            style: const TextStyle(fontSize: 12, color: SamesoulColors.secondaryInk),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => _openSendRelaySheet(context, state, initialTarget: member.name),
                          child: const Text(
                            '去捎话 ›',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: SamesoulColors.brandBlue),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _PermissionToggleChip(
                        label: '允许互相捎话',
                        enabled: member.allowRelayMessage,
                        onTap: () => state.toggleFamilyMemberPermission(member.id, 'relay'),
                      ),
                      _PermissionToggleChip(
                        label: '健康/复诊异常可见',
                        enabled: member.shareHealthAlerts,
                        onTap: () => state.toggleFamilyMemberPermission(member.id, 'health'),
                      ),
                      _PermissionToggleChip(
                        label: '共享家庭聚餐/纪念日',
                        enabled: member.shareFamilyCalendar,
                        onTap: () => state.toggleFamilyMemberPermission(member.id, 'calendar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          const SizedBox(height: 8),
          // 4. 我对家人的隐私可见性边界（逐项控制）
          const SamesoulSectionLabel('我的隐私边界 · 对家人的可见性控制'),
          const SizedBox(height: 6),
          SamesoulGroupedList(
            children: [
              for (final entry in state.myFamilyVisibilityRules.entries)
                SamesoulRow(
                  leading: const Icon(Icons.verified_user_outlined, color: SamesoulColors.memoryGreen, size: 20),
                  title: entry.key,
                  trailing: SamesoulSwitch(
                    value: entry.value,
                    onChanged: (_) => state.toggleMyFamilyVisibility(entry.key),
                  ),
                  onTap: () => state.toggleMyFamilyVisibility(entry.key),
                ),
            ],
          ),
          const SizedBox(height: 18),

          // 5. 底部联动硬件商城横幅（为父母或客厅添置硬件）
          SamesoulCard(
            color: Colors.white.withValues(alpha: 0.92),
            onTap: () {
              state.setMallCategory('家庭终端');
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HardwareMallScreen()));
            },
            child: const Row(
              children: [
                Text('🛍️', style: TextStyle(fontSize: 24)),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('为爸妈或客厅添置 Samesoul 智能硬件', style: SamesoulText.rowTitle),
                      SizedBox(height: 2),
                      Text('声纹认人音箱、全天候睡眠戒指、随身录音吊坠 · 支持积分抵扣', style: SamesoulText.rowSubtitle),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: SamesoulColors.mutedInk),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionToggleChip extends StatelessWidget {
  const _PermissionToggleChip({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: enabled ? const Color(0xFFEFF6FF) : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(SamesoulRadius.pill),
          border: Border.all(
            color: enabled ? const Color(0xFF93C5FD) : const Color(0xFFE5E7EB),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              enabled ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 14,
              color: enabled ? SamesoulColors.brandBlue : SamesoulColors.mutedInk,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: enabled ? SamesoulColors.brandBlue : SamesoulColors.secondaryInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 二级页：《Samesoul 官方智能硬件商城》（AI 随身录音吊坠/卡片、智能戒指、AI 耳机、客厅声纹音箱、购物车与订单联动设备）
class HardwareMallScreen extends StatelessWidget {
  const HardwareMallScreen({super.key});

  void _openProductDetailSheet(BuildContext context, SamesoulAppState state, MallProductItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: item.gradientColors),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Text(item.emoji, style: const TextStyle(fontSize: 48)),
                  const SizedBox(height: 8),
                  SamesoulBadge.blue(item.badge),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(item.name, style: SamesoulText.cardTitle),
            const SizedBox(height: 6),
            Text(item.subtitle, style: SamesoulText.body),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final h in item.highlights)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('✓ $h', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: SamesoulColors.ink)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.auto_awesome_rounded, size: 17, color: SamesoulColors.brandBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '与 ${state.agentName} 深度协同：${item.aiLinkageDesc}',
                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF1E40AF), fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '¥${item.price}',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFFDC2626)),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '¥${item.originalPrice}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: SamesoulColors.mutedInk,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ],
                    ),
                    if (state.intimacyScore >= 100)
                      const Text('100 亲密度积分可再减 ¥50', style: TextStyle(fontSize: 11, color: SamesoulColors.memoryGreen, fontWeight: FontWeight.w700)),
                  ],
                ),
                const Spacer(),
                SamesoulButton(
                  label: '加入购物车',
                  onTap: () {
                    state.addToMallCart(item.id);
                    Navigator.pop(ctx);
                    showSamesoulToast(context, '已加入购物车：「${item.name.split(" · ").first}」');
                  },
                ),
                const SizedBox(width: 8),
                SamesoulButton(
                  label: '立即购买',
                  primary: true,
                  onTap: () {
                    final order = state.checkoutMallCart(directBuyProduct: item);
                    Navigator.pop(ctx);
                    if (order != null) {
                      showSamesoulToast(context, '🎉 下单成功（实付 ¥${order.pricePaid}）！设备预配对码已同步至「设备」');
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

  void _openCartAndOrdersSheet(BuildContext context, SamesoulAppState state, {required bool defaultOrdersTab}) {
    bool showOrders = defaultOrdersTab;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SamesoulColors.solidSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SamesoulRadius.lg)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final liveState = SamesoulScope.of(ctx);
          final subtotal = liveState.mallCartSubtotal;
          final discount = liveState.mallPointsDiscountYuan;
          final payable = (subtotal - discount).clamp(0, 999999);

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SamesoulSubTabs(
                  labels: [
                    '🛒 购物车 (${liveState.mallCartTotalCount})',
                    '📦 我的订单 (${liveState.mallOrders.length})',
                  ],
                  selectedIndex: showOrders ? 1 : 0,
                  onSelected: (idx) => setModalState(() => showOrders = idx == 1),
                ),
                const SizedBox(height: 14),
                if (!showOrders) ...[
                  if (liveState.mallCart.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text('购物车空空如也，挑一件随身 AI 硬件吧～', style: SamesoulText.rowSubtitle),
                      ),
                    )
                  else ...[
                    for (final entry in liveState.mallCart.entries)
                      Builder(
                        builder: (_) {
                          final prod = liveState.mallProducts.firstWhere((p) => p.id == entry.key);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(colors: prod.gradientColors),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(prod.emoji, style: const TextStyle(fontSize: 20)),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(prod.name.split(' · ').first, style: SamesoulText.rowTitle),
                                      Text('¥${prod.price} / 件', style: SamesoulText.rowSubtitle),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    liveState.updateMallCartQty(prod.id, -1);
                                    setModalState(() {});
                                  },
                                  icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
                                ),
                                Text('${entry.value}', style: SamesoulText.rowTitle),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    liveState.updateMallCartQty(prod.id, 1);
                                    setModalState(() {});
                                  },
                                  icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    const Divider(),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '使用 100 亲密度积分立减 ¥50（当前 ${liveState.intimacyScore} 分）',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                        SamesoulSwitch(
                          value: liveState.useIntimacyPointsInMall,
                          onChanged: (v) {
                            liveState.toggleUseIntimacyPointsInMall(v);
                            setModalState(() {});
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '合计实付：¥$payable',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFFDC2626)),
                            ),
                            if (discount > 0)
                              Text('已抵扣 ¥$discount · 顺丰包邮次日达', style: const TextStyle(fontSize: 11.5, color: SamesoulColors.memoryGreen)),
                          ],
                        ),
                        const Spacer(),
                        SamesoulButton(
                          label: '立即结算并预绑定设备',
                          primary: true,
                          onTap: () {
                            final order = liveState.checkoutMallCart();
                            setModalState(() => showOrders = true);
                            if (order != null) {
                              showSamesoulToast(context, '🎉 支付成功！新购硬件已预绑定至「设备」列表');
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ] else ...[
                  for (final ord in liveState.mallOrders.take(4))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: SamesoulColors.line),
                        ),
                        child: Row(
                          children: [
                            Text(ord.emoji, style: const TextStyle(fontSize: 24)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(ord.title, style: SamesoulText.rowTitle),
                                  const SizedBox(height: 2),
                                  Text(ord.statusText, style: const TextStyle(fontSize: 12, color: SamesoulColors.memoryGreen, fontWeight: FontWeight.w600)),
                                  Text('${ord.createdTime} · 实付 ¥${ord.pricePaid}', style: SamesoulText.rowSubtitle),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DevicesScreen()));
                              },
                              child: const Text('看设备 ›', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final filtered = state.selectedMallCategory == '全部'
        ? state.mallProducts
        : state.mallProducts.where((p) => p.category == state.selectedMallCategory).toList();

    return SamesoulGradientScaffold(
      maxWidth: 880,
      appBar: AppBar(
        title: const Text('Samesoul 硬件商城', style: SamesoulText.sectionHeader),
        actions: [
          IconButton(
            tooltip: '我的硬件订单',
            onPressed: () => _openCartAndOrdersSheet(context, state, defaultOrdersTab: true),
            icon: const Icon(Icons.receipt_long_outlined),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: GestureDetector(
              onTap: () => _openCartAndOrdersSheet(context, state, defaultOrdersTab: false),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF181B20),
                  borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.shopping_bag_outlined, size: 15, color: Colors.white),
                    const SizedBox(width: 5),
                    Text(
                      '购物车 ${state.mallCartTotalCount}',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
        children: [
          // 1. 官方硬件商城旗舰横幅
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
              ),
              borderRadius: BorderRadius.circular(SamesoulRadius.lg),
              boxShadow: SamesoulShadow.card,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                        ),
                        child: const Text(
                          '✨ 官方自研穿戴与家庭终端 · 到货靠近即连',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF93C5FD)),
                        ),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        '让${state.agentName}全天候陪在你身边',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '端侧 15 秒声纹锁只记你说的 · 当前可用 ${state.intimacyScore} 亲密度积分（满 100 分立减 ¥50）',
                        style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.78), height: 1.4),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const Text('🎙️💍🔊', style: TextStyle(fontSize: 28)),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. 分类胶囊条
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: SamesoulAppState.mallCategories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final cat = SamesoulAppState.mallCategories[idx];
                final selected = state.selectedMallCategory == cat;
                return GestureDetector(
                  onTap: () => state.setMallCategory(cat),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
                    decoration: BoxDecoration(
                      color: selected ? const Color(0xFF181B20) : Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                      border: Border.all(color: selected ? const Color(0xFF181B20) : SamesoulColors.line),
                    ),
                    child: Text(
                      cat,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? Colors.white : SamesoulColors.ink,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),

          // 3. 硬件商品响应式网格
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 680 ? 2 : 1;
              const spacing = 12.0;
              final itemWidth = (constraints.maxWidth - spacing * (cols - 1)) / cols;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final item in filtered)
                    SizedBox(
                      width: itemWidth,
                      child: GestureDetector(
                        onTap: () => _openProductDetailSheet(context, state, item),
                        child: Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: Colors.white, width: 1.4),
                            boxShadow: SamesoulShadow.card,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: item.gradientColors),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    Text(item.emoji, style: const TextStyle(fontSize: 38)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          SamesoulBadge.blue(item.badge),
                                          const SizedBox(height: 6),
                                          Text(
                                            item.highlights.take(2).join(' · '),
                                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: SamesoulColors.ink),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(item.name, style: SamesoulText.cardTitle),
                              const SizedBox(height: 4),
                              Text(
                                item.subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, color: SamesoulColors.secondaryInk, height: 1.38),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  '🔗 ${item.aiLinkageDesc}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11.5, color: SamesoulColors.brandBlue, fontWeight: FontWeight.w600),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Text(
                                    '¥${item.price}',
                                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFFDC2626)),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '¥${item.originalPrice}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: SamesoulColors.mutedInk,
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                                  const Spacer(),
                                  GestureDetector(
                                    onTap: () {
                                      state.addToMallCart(item.id);
                                      showSamesoulToast(context, '已加入购物车：「${item.name.split(" · ").first}」');
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                                      ),
                                      child: const Text(
                                        '+ 加购',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: SamesoulColors.ink),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () => _openProductDetailSheet(context, state, item),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF181B20),
                                        borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                                      ),
                                      child: const Text(
                                        '选购',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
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
