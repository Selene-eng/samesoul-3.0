import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';
import '../chat/doubao_rich_outputs.dart';
import '../memory/muse_resource_library_screen.dart';

/// 1:1 像素级复刻截图 104049 / 104503 / 104511 / 104547：
/// 《智能体个人中心 / 控制面板》（左上 `✕` · 居中大头像+`✎` 三项浮动气泡菜单 · 右上 `[↑]` 分享虚拟形象 · 5 图标胶囊分段器 · 可折叠预定任务与昨天执行流）
class AgentControlCenterScreen extends StatefulWidget {
  const AgentControlCenterScreen({super.key});

  @override
  State<AgentControlCenterScreen> createState() => _AgentControlCenterScreenState();
}

class _AgentControlCenterScreenState extends State<AgentControlCenterScreen> {
  int _activeTab = 0; // 0: 活动与预定任务, 1: 安全门禁, 2: 云电脑设备, 3: 记忆指纹, 4: 邮件与桥接
  bool _showAvatarPopover = false;
  bool _expandScheduled = false;
  bool _expandYesterday = true;

  static const _avatarPoses = [
    ('plush_classic', '经典毛绒正面像', '米白长绒连体精灵 · 温柔日常'),
    ('plush_working', '戴耳机敲电脑办公', '专注处理文档与比价任务'),
    ('plush_orb', '手捧星云发光球', '灵感共创与深度思考姿态'),
    ('plush_star_cape', '紫绒披风金星勋章', '专属装扮 · 守护模式'),
    ('black_cat', '金瞳蓬松小黑猫', '安静陪伴 · 灵动猫系形象'),
  ];

  static const _voiceOptions = [
    'Wry Noodle · 清朗',
    'Morning Mist · 温柔晨曦',
    'Velvet Star · 知性沉稳',
    'Breeze · 治愈轻语',
  ];

  void _openAvatarPickerSheet(BuildContext context, SamesoulAppState state) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4.5,
                  decoration: BoxDecoration(color: const Color(0xFFD1D5DB), borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 16),
              const Text('更换虚拟形象', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Color(0xFF111111))),
              const SizedBox(height: 12),
              for (final item in _avatarPoses)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  leading: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: state.selectedAvatarPose == item.$1 ? const Color(0xFF1D6FE8) : const Color(0xFFE5E7EB),
                        width: state.selectedAvatarPose == item.$1 ? 2.2 : 1,
                      ),
                    ),
                    child: SamesoulMascotAvatar(size: 46, overridePose: item.$1),
                  ),
                  title: Text(item.$2, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                  subtitle: Text(item.$3, style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280))),
                  trailing: state.selectedAvatarPose == item.$1
                      ? const Icon(Icons.check_circle_rounded, color: Color(0xFF1D6FE8))
                      : null,
                  onTap: () {
                    state.setAvatarPose(item.$1);
                    Navigator.pop(ctx);
                    showSamesoulToast(context, '✓ 已切换为「${item.$2}」');
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openEditNameDialog(BuildContext context, SamesoulAppState state) {
    final ctrl = TextEditingController(text: state.agentName);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('编辑名称', style: SamesoulText.cardTitle),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '输入智能体名称',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              state.setAgentName(ctrl.text);
              Navigator.pop(ctx);
              showSamesoulToast(context, '✓ 名称已更新为「${state.agentName}」');
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  void _openVoicePickerSheet(BuildContext context, SamesoulAppState state) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4.5,
                  decoration: BoxDecoration(color: const Color(0xFFD1D5DB), borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 16),
              const Text('切换声音', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              for (final v in _voiceOptions)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.graphic_eq_rounded, color: Color(0xFF111111)),
                  title: Text(v, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                  trailing: state.selectedVoiceName == v
                      ? const Icon(Icons.check_rounded, color: Color(0xFF1D6FE8))
                      : null,
                  onTap: () {
                    state.setVoiceAndAvatarConfig(voiceName: v);
                    Navigator.pop(ctx);
                    showSamesoulToast(context, '🎙 已切换音色：$v');
                  },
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
    final scheduledCount = state.sandboxTasks.length;

    return Scaffold(
      backgroundColor: Colors.white,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          if (_showAvatarPopover) {
            setState(() => _showAvatarPopover = false);
          }
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: SafeArea(
              child: Stack(
                children: [
                  Column(
                    children: [
                      // ==================== 1. 顶部操作栏（左 `✕` · 居中 88px 头像+`✎` · 右 `[↑]` 分享） ====================
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            GestureDetector(
                              onTap: () => Navigator.pop(context),
                              child: Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: const Color(0xFFE6E8EC)),
                                  boxShadow: const [
                                    BoxShadow(color: Color(0x08000000), blurRadius: 8, offset: Offset(0, 2)),
                                  ],
                                ),
                                child: const Icon(Icons.close_rounded, size: 22, color: Color(0xFF111111)),
                              ),
                            ),

                            // 居中大头像 + 右下角铅笔角标
                            GestureDetector(
                              onTap: () => setState(() => _showAvatarPopover = !_showAvatarPopover),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    width: 88,
                                    height: 88,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: const Color(0xFFFAFAFC),
                                      border: Border.all(color: const Color(0xFFECEEF2), width: 1.4),
                                    ),
                                    child: SamesoulMascotAvatar(size: 86, overridePose: state.selectedAvatarPose),
                                  ),
                                  Positioned(
                                    right: -2,
                                    bottom: 0,
                                    child: Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF2F2F7),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 2.2),
                                      ),
                                      child: const Icon(Icons.edit_outlined, size: 15, color: Color(0xFF111111)),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            GestureDetector(
                              onTap: () {
                                setState(() => _showAvatarPopover = false);
                                showShareMyAvatarSheet(context, state);
                              },
                              child: Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: const Color(0xFFE6E8EC)),
                                  boxShadow: const [
                                    BoxShadow(color: Color(0x08000000), blurRadius: 8, offset: Offset(0, 2)),
                                  ],
                                ),
                                child: const Icon(Icons.ios_share_rounded, size: 20, color: Color(0xFF111111)),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),
                      Text(
                        state.agentName,
                        style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        '在线',
                        style: TextStyle(fontSize: 15, color: Color(0xFF8E8E93), fontWeight: FontWeight.w400),
                      ),
                      const SizedBox(height: 18),

                      // ==================== 2. 五栏图标胶囊分段切换器（1:1 复刻截图 104049） ====================
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Container(
                          height: 54,
                          padding: const EdgeInsets.all(4.5),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: const Color(0xFFE5E6EB), width: 1.1),
                          ),
                          child: Row(
                            children: [
                              _SegmentIconBtn(
                                icon: Icons.format_list_bulleted_rounded,
                                selected: _activeTab == 0,
                                onTap: () => setState(() => _activeTab = 0),
                              ),
                              _SegmentIconBtn(
                                icon: Icons.verified_user_outlined,
                                selected: _activeTab == 1,
                                onTap: () => setState(() => _activeTab = 1),
                              ),
                              _SegmentIconBtn(
                                icon: Icons.desktop_windows_outlined,
                                selected: _activeTab == 2,
                                onTap: () => setState(() => _activeTab = 2),
                              ),
                              _SegmentIconBtn(
                                icon: Icons.fingerprint_rounded,
                                selected: _activeTab == 3,
                                onTap: () => setState(() => _activeTab = 3),
                              ),
                              _SegmentIconBtn(
                                icon: Icons.mail_outline_rounded,
                                selected: _activeTab == 4,
                                onTap: () => setState(() => _activeTab = 4),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // ==================== 3. 子面板内容区 ====================
                      Expanded(
                        child: switch (_activeTab) {
                          0 => _buildActivityTab(context, state, scheduledCount),
                          1 => _buildSecurityTab(context, state),
                          2 => _buildTerminalTab(context, state),
                          3 => _buildIdentityMemoryTab(context, state),
                          _ => _buildMailChannelTab(context, state),
                        },
                      ),
                    ],
                  ),

                  // ==================== 4. 1:1 复刻截图 104511 / 104547：点击头像 `✎` 弹出的纯白三项浮动气泡菜单 ====================
                  if (_showAvatarPopover)
                    Positioned(
                      top: 108,
                      left: MediaQuery.sizeOf(context).width > 600
                          ? 235
                          : (MediaQuery.sizeOf(context).width * 0.40).clamp(110.0, 220.0),
                      right: 26,
                      child: Material(
                        color: Colors.transparent,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: const Color(0xFFECEEF2)),
                            boxShadow: const [
                              BoxShadow(color: Color(0x18000000), blurRadius: 24, offset: Offset(0, 10)),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _PopoverMenuRow(
                                icon: const Icon(Icons.account_circle_outlined, size: 22, color: Color(0xFF111111)),
                                label: '更换虚拟形象',
                                onTap: () {
                                  setState(() => _showAvatarPopover = false);
                                  _openAvatarPickerSheet(context, state);
                                },
                              ),
                              _PopoverMenuRow(
                                icon: const Text(
                                  'Aa',
                                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Color(0xFF111111)),
                                ),
                                label: '编辑名称',
                                onTap: () {
                                  setState(() => _showAvatarPopover = false);
                                  _openEditNameDialog(context, state);
                                },
                              ),
                              _PopoverMenuRow(
                                icon: const Icon(Icons.graphic_eq_rounded, size: 22, color: Color(0xFF111111)),
                                label: '切换声音',
                                onTap: () {
                                  setState(() => _showAvatarPopover = false);
                                  _openVoicePickerSheet(context, state);
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActivityTab(BuildContext context, SamesoulAppState state, int scheduledCount) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        // 折叠栏 1：`N项预定任务 ^`
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _expandScheduled = !_expandScheduled),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$scheduledCount项预定任务',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
                ),
                Icon(
                  _expandScheduled ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_up_rounded,
                  size: 22,
                  color: const Color(0xFF6B7280),
                ),
              ],
            ),
          ),
        ),
        if (_expandScheduled) ...[
          const SizedBox(height: 6),
          for (final t in state.sandboxTasks)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _AutomationCircleIcon(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111111))),
                        const SizedBox(height: 3),
                        Text(t.runtimeMeta, style: const TextStyle(fontSize: 14, color: Color(0xFF68686E), height: 1.4)),
                        const SizedBox(height: 3),
                        Text(t.statusBadge, style: const TextStyle(fontSize: 13, color: Color(0xFF8E8E93))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],

        const SizedBox(height: 8),

        // 折叠栏 2：`昨天 v`
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _expandYesterday = !_expandYesterday),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '昨天',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
                ),
                Icon(
                  _expandYesterday ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_up_rounded,
                  size: 22,
                  color: const Color(0xFF6B7280),
                ),
              ],
            ),
          ),
        ),
        if (_expandYesterday) ...[
          const SizedBox(height: 8),
          for (final log in state.agentActivityLogs)
            Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _AutomationCircleIcon(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          log.title,
                          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          log.summary,
                          style: const TextStyle(fontSize: 14.5, color: Color(0xFF68686E), height: 1.42),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          log.time,
                          style: const TextStyle(fontSize: 13.5, color: Color(0xFF8E8E93)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildSecurityTab(BuildContext context, SamesoulAppState state) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        const Text('安全门禁与权限边界', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text('涉及对外发消息、拨打电话、下单扣费的操作均由 Sentinel 门禁先行拦截待你点头。',
            style: TextStyle(fontSize: 13.5, color: Color(0xFF68686E))),
        const SizedBox(height: 16),
        for (final ap in state.approvals)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F9FB),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFECEEF2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ap.title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(ap.source, style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280))),
                const SizedBox(height: 10),
                if (ap.resolved)
                  Text('✓ ${ap.resolutionText ?? "已确认放行"}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF059669)))
                else
                  SamesoulButton(
                    label: '确认放行执行',
                    primary: true,
                    onTap: () {
                      state.resolveApproval(ap.id, '已在智能体控制中心确认放行');
                      showSamesoulToast(context, '✓ 已放行该对外动作');
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildTerminalTab(BuildContext context, SamesoulAppState state) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        const Text('电脑环境与终端设备', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFECEEF2)),
          ),
          leading: const CircleAvatar(
            backgroundColor: Color(0xFFEFF6FF),
            child: Icon(Icons.desktop_windows_rounded, color: Color(0xFF1D6FE8)),
          ),
          title: Text('${state.agentName}的云电脑 (Linux)', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(state.cloudPcStatus['message']?.toString() ?? '尚未验证 Linux 执行环境'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const CloudComputerDetailScreen()),
          ),
        ),
      ],
    );
  }

  Widget _buildIdentityMemoryTab(BuildContext context, SamesoulAppState state) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        const Text('核心记忆与身份指纹', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F9FB),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFECEEF2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('专属称呼：${state.userPreferredTitle}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(state.wikiAbout, style: const TextStyle(fontSize: 14, color: Color(0xFF4B5563), height: 1.5)),
              const SizedBox(height: 14),
              SamesoulButton(
                label: '查看底层系统记忆文件 (MEMORY.md)',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MuseSystemFilesScreen()),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMailChannelTab(BuildContext context, SamesoulAppState state) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        const Text('邮件与外部消息通道', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F9FB),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFECEEF2)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF16A34A)),
                  SizedBox(width: 8),
                  Text('消息桥接服务已登录 · 运行稳定', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ],
              ),
              SizedBox(height: 6),
              Text('今日累计处理：11 条收件箱分诊 · 11 条发件箱同步', style: TextStyle(fontSize: 13.5, color: Color(0xFF6B7280))),
            ],
          ),
        ),
      ],
    );
  }
}

class _SegmentIconBtn extends StatelessWidget {
  const _SegmentIconBtn({
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFEFEFF4) : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Icon(icon, size: 22, color: const Color(0xFF111111)),
        ),
      ),
    );
  }
}

class _PopoverMenuRow extends StatelessWidget {
  const _PopoverMenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Widget icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        child: Row(
          children: [
            SizedBox(width: 26, child: Center(child: icon)),
            const SizedBox(width: 14),
            Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Color(0xFF111111)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 1:1 复刻截图 104049 左侧 44px 灰蓝紫实心圆 `#7C7F93` + 白色四角圆点斜向连线节点图标
class _AutomationCircleIcon extends StatelessWidget {
  const _AutomationCircleIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: const BoxDecoration(
        color: Color(0xFF7C7F93),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: CustomPaint(
        size: const Size(20, 20),
        painter: _FourNodeGlyphPainter(),
      ),
    );
  }
}

class _FourNodeGlyphPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;

    final w = size.width;
    final h = size.height;
    final tl = Offset(w * 0.25, h * 0.25);
    final tr = Offset(w * 0.75, h * 0.25);
    final bl = Offset(w * 0.25, h * 0.75);
    final br = Offset(w * 0.75, h * 0.75);

    canvas.drawCircle(tl, 2.7, p);
    canvas.drawCircle(tr, 2.7, p);
    canvas.drawCircle(bl, 2.7, p);
    canvas.drawCircle(br, 2.7, p);
    canvas.drawLine(Offset(w * 0.42, h * 0.42), Offset(w * 0.58, h * 0.58), p);
    canvas.drawLine(Offset(w * 0.58, h * 0.42), Offset(w * 0.42, h * 0.58), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 1:1 像素级复刻截图 103846 / 104106 / 104108 / 104109 / 104114 / 104116 / 104117：
/// 《分享我的虚拟形象》底部全高模态抽屉（4 款主题渐变海报轮播 + 云朵圆点微倾气泡 + 10 项横向滚动分享渠道栏）
Future<void> showShareMyAvatarSheet(BuildContext context, SamesoulAppState state) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ShareAvatarSheetContent(state: state),
  );
}

class _ShareAvatarSheetContent extends StatefulWidget {
  const _ShareAvatarSheetContent({required this.state});
  final SamesoulAppState state;

  @override
  State<_ShareAvatarSheetContent> createState() => _ShareAvatarSheetContentState();
}

class _ShareAvatarSheetContentState extends State<_ShareAvatarSheetContent> {
  late final PageController _pageCtrl;
  late int _pageIndex;

  static const _cards = [
    (
      topColor: Color(0xFFF6CEE8),
      bottomColor: Color(0xFFFBE7F5),
      inkColor: Color(0xFF6B1D3F),
      pose: 'plush_classic',
    ),
    (
      topColor: Color(0xFFCEDDFB),
      bottomColor: Color(0xFFDCF2F4),
      inkColor: Color(0xFF1E466E),
      pose: 'plush_working',
    ),
    (
      topColor: Color(0xFFF6DFCE),
      bottomColor: Color(0xFFFBF2D1),
      inkColor: Color(0xFF66461E),
      pose: 'plush_orb',
    ),
    (
      topColor: Color(0xFFD9CEFA),
      bottomColor: Color(0xFFEDE6FC),
      inkColor: Color(0xFF44267A),
      pose: 'plush_star_cape',
    ),
    (
      topColor: Color(0xFFD3DFEE),
      bottomColor: Color(0xFFE5EEF9),
      inkColor: Color(0xFF1E293B),
      pose: 'black_cat',
    ),
  ];

  @override
  void initState() {
    super.initState();
    final idx = _cards.indexWhere((c) => c.pose == widget.state.selectedAvatarPose);
    _pageIndex = idx >= 0 ? idx : 0;
    _pageCtrl = PageController(viewportFraction: 0.82, initialPage: _pageIndex);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _triggerShareChannel(String channelName) {
    final text = '你好，我是${widget.state.userName}的个人 AI 智能体${widget.state.agentName}（邀请码 ${widget.state.userInviteCode}）。立即创建你的专属智能体吧！';
    Clipboard.setData(ClipboardData(text: text));
    Navigator.pop(context);
    showSamesoulToast(
      context,
      channelName == '保存' ? '✓ 已将当前虚拟形象海报保存至相册' : '✓ 已复制海报邀请卡片并唤起「$channelName」',
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    final quoteText =
        '你好，我是${widget.state.userName}的个人 AI 智能体${widget.state.agentName}。加入${widget.state.agentName}，立即创建你的专属智能体吧。';

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Container(
          height: screenH * 0.90,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFB8B8BC),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '分享我的虚拟形象',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Color(0xFF000000)),
                ),
                const SizedBox(height: 18),

                // 4 款主题渐变海报横向轮播（带左右邻卡露出）
                Expanded(
                  child: PageView.builder(
                    controller: _pageCtrl,
                    itemCount: _cards.length,
                    onPageChanged: (idx) => setState(() => _pageIndex = idx),
                    itemBuilder: (context, idx) {
                      final c = _cards[idx];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [c.topColor, c.bottomColor],
                            ),
                            borderRadius: BorderRadius.circular(36),
                          ),
                          child: Column(
                            children: [
                              // 上方纯白大圆角正方形形象展示窗
                              Expanded(
                                flex: 6,
                                child: AspectRatio(
                                  aspectRatio: 1.0,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    padding: const EdgeInsets.all(16),
                                    child: Center(
                                      child: SamesoulMascotAvatar(
                                        size: 185,
                                        overridePose: c.pose,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              // 云朵递进双圆点连接器
                              Align(
                                alignment: const Alignment(0.45, 0),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 11,
                                        height: 11,
                                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                      ),
                                      const SizedBox(height: 4),
                                      Container(
                                        width: 20,
                                        height: 20,
                                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              // 微逆时针倾斜纯白文字气泡卡片
                              Transform.rotate(
                                angle: -0.035,
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(24),
                                    boxShadow: const [
                                      BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 6)),
                                    ],
                                  ),
                                  child: Text(
                                    quoteText,
                                    style: TextStyle(
                                      fontSize: 16,
                                      height: 1.44,
                                      fontWeight: FontWeight.w700,
                                      color: c.inkColor,
                                    ),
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

                const SizedBox(height: 14),
                // 4 圆点分页指示器 `● ○ ○ ○`
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (int i = 0; i < _cards.length; i++)
                      Container(
                        width: 7.5,
                        height: 7.5,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == _pageIndex ? const Color(0xFF111111) : const Color(0xFFC7C7CC),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),

                // 底部横向可滚动的全部 10 个分享/保存渠道按钮（严格按截图 4/9/10 顺序排列）
                SizedBox(
                  height: 102,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    children: [
                      _ShareChannelItem(
                        label: '分享',
                        icon: const Icon(Icons.ios_share_rounded, size: 25, color: Color(0xFF111111)),
                        onTap: () => _triggerShareChannel('分享'),
                      ),
                      _ShareChannelItem(
                        label: 'Instagram\n快拍',
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 26, color: Color(0xFFE1306C)),
                        onTap: () => _triggerShareChannel('Instagram 快拍'),
                      ),
                      _ShareChannelItem(
                        label: 'Facebook\n快拍',
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 26, color: Color(0xFF1877F2)),
                        onTap: () => _triggerShareChannel('Facebook 快拍'),
                      ),
                      _ShareChannelItem(
                        label: 'Facebook\n动态',
                        icon: Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(color: Color(0xFF1877F2), shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: const Text('f', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                        ),
                        onTap: () => _triggerShareChannel('Facebook 动态'),
                      ),
                      _ShareChannelItem(
                        label: 'Instagram\n消息',
                        icon: const Icon(Icons.send_rounded, size: 23, color: Color(0xFFE1306C)),
                        onTap: () => _triggerShareChannel('Instagram 消息'),
                      ),
                      _ShareChannelItem(
                        label: 'Messenger',
                        icon: const Icon(Icons.bolt_rounded, size: 27, color: Color(0xFF0084FF)),
                        onTap: () => _triggerShareChannel('Messenger'),
                      ),
                      _ShareChannelItem(
                        label: 'Threads',
                        icon: const Text('@', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: Color(0xFF111111))),
                        onTap: () => _triggerShareChannel('Threads'),
                      ),
                      _ShareChannelItem(
                        label: 'X',
                        icon: const Text('𝕏', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF111111))),
                        onTap: () => _triggerShareChannel('X'),
                      ),
                      _ShareChannelItem(
                        label: '消息',
                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 23, color: Color(0xFF111111)),
                        onTap: () => _triggerShareChannel('消息'),
                      ),
                      _ShareChannelItem(
                        label: '保存',
                        icon: const Icon(Icons.download_rounded, size: 25, color: Color(0xFF111111)),
                        onTap: () => _triggerShareChannel('保存'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShareChannelItem extends StatelessWidget {
  const _ShareChannelItem({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 78,
        margin: const EdgeInsets.only(right: 8),
        child: Column(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(
                color: Color(0xFFF2F2F5),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: icon,
            ),
            const SizedBox(height: 7),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 11.8, height: 1.22, color: Color(0xFF111111), fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}

/// 1:1 像素级复刻截图 104135：AI 第一人称观察《日记》完整列表页（冰蓝→暖杏三段渐变 + `December 2026` 月份分组 + 翻页日历徽章磨砂卡片）
class CompanionDiaryListScreen extends StatelessWidget {
  const CompanionDiaryListScreen({super.key});

  static void showDiaryDetailModal(
    BuildContext context, {
    required String weekday,
    required String dayNum,
    required String title,
    required String content,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4.5,
                  decoration: BoxDecoration(color: const Color(0xFFD1D5DB), borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  DiaryCalendarFlipBadge(weekday: weekday, dayNum: dayNum),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                content,
                style: const TextStyle(fontSize: 15.5, height: 1.72, color: Color(0xFF374151)),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: SamesoulButton(label: '收起日记', onTap: () => Navigator.pop(ctx)),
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
    final groups = <String, List<({String id, String weekday, String dayNum, String monthGroup, String title, String content})>>{};
    for (final d in state.companionDiaries) {
      groups.putIfAbsent(d.monthGroup, () => []).add(d);
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFBDD2EC), Color(0xFFDCE7F5), Color(0xFFF2E2CE)],
          stops: [0.0, 0.52, 1.0],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: const Padding(
                            padding: EdgeInsets.all(6),
                            child: Icon(Icons.arrow_back_rounded, size: 25, color: Color(0xFF0D0D0D)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          '日记',
                          style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: Color(0xFF0D0D0D)),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                      children: [
                        for (final entry in groups.entries) ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12, top: 8),
                            child: Text(
                              entry.key,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF4A5568)),
                            ),
                          ),
                          for (final d in entry.value)
                            GestureDetector(
                              onTap: () => showDiaryDetailModal(
                                context,
                                weekday: d.weekday,
                                dayNum: d.dayNum,
                                title: d.title,
                                content: d.content,
                              ),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.85)),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    DiaryCalendarFlipBadge(weekday: d.weekday, dayNum: d.dayNum),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            d.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF111111),
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            d.content.replaceAll('\n\n', ' '),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              height: 1.45,
                                              color: Color(0xFF555E6B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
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
      ),
    );
  }
}

/// 翻页日历徽章（上栏灰蓝底 `TUE/WED` + 下栏白底粗体日期数字）
class DiaryCalendarFlipBadge extends StatelessWidget {
  const DiaryCalendarFlipBadge({
    super.key,
    required this.weekday,
    required this.dayNum,
  });

  final String weekday;
  final String dayNum;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Color(0x0D000000), blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 3),
            color: const Color(0xFFCFDCEB),
            alignment: Alignment.center,
            child: Text(
              weekday,
              style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Text(
              dayNum,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
            ),
          ),
        ],
      ),
    );
  }
}

/// 第五栏陪伴主页顶部的沉浸式全出血虚拟形象特写 + 发光星座亲密度图标（实时与当前所选虚拟形象 1:1 匹配）
class CompanionHeroHeader extends StatelessWidget {
  const CompanionHeroHeader({super.key, required this.state});
  final SamesoulAppState state;

  String _intimacyRank(int score) {
    if (score >= 1500) return '知己';
    if (score >= 950) return '默契';
    if (score >= 600) return '熟悉';
    return '初识';
  }

  @override
  Widget build(BuildContext context) {
    final progress = (state.intimacyScore / 1500).clamp(0.16, 1.0);
    final isBlackCat = state.selectedAvatarPose == 'black_cat';

    return Column(
      children: [
        // 顶部全出血虚拟形象特写与叠字区（自动同步 plush_classic / plush_working / plush_orb / plush_star_cape / black_cat）
        SizedBox(
          height: 256,
          width: double.infinity,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AgentControlCenterScreen()),
                  ),
                  child: CustomPaint(
                    painter: isBlackCat
                        ? _FullBleedBlackCatHeroPainter()
                        : _FullBleedPlushHeroPainter(pose: state.selectedAvatarPose),
                  ),
                ),
              ),
              // 右上角轻量控制中心、分享快捷圆钮
              Positioned(
                top: 8,
                right: 16,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _HeroGlassIconBtn(
                      icon: Icons.tune_rounded,
                      tooltip: '切换虚拟形象与智能体控制',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AgentControlCenterScreen()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _HeroGlassIconBtn(
                      icon: Icons.ios_share_rounded,
                      tooltip: '分享我的虚拟形象',
                      onTap: () => showShareMyAvatarSheet(context, state),
                    ),
                  ],
                ),
              ),
              Positioned(
                bottom: 24,
                left: 20,
                right: 20,
                child: IgnorePointer(
                  child: Column(
                    children: [
                      Text(
                        state.agentName,
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: isBlackCat ? Colors.white : const Color(0xFF1A2233),
                          shadows: isBlackCat
                              ? const [Shadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 2))]
                              : const [Shadow(color: Color(0xCCFFFFFF), blurRadius: 12)],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '从2026年12月1日起陪伴${state.userName}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: isBlackCat
                              ? Colors.white.withValues(alpha: 0.92)
                              : const Color(0xFF334155).withValues(alpha: 0.92),
                          shadows: isBlackCat
                              ? const [Shadow(color: Color(0x55000000), blurRadius: 8)]
                              : const [Shadow(color: Color(0xCCFFFFFF), blurRadius: 8)],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // 玻璃拟态星座亲密度胶囊卡（1:1 复刻截图 104136）
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.36),
              borderRadius: BorderRadius.circular(34),
              border: Border.all(color: Colors.white.withValues(alpha: 0.72), width: 1.2),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 34,
                  height: 34,
                  child: CustomPaint(painter: _ConstellationTrianglePainter()),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            '亲密度',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
                          ),
                          Text(
                            _intimacyRank(state.intimacyScore),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final fillW = (constraints.maxWidth * progress).clamp(36.0, constraints.maxWidth);
                          return Container(
                            height: 12,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            alignment: Alignment.centerLeft,
                            child: Container(
                              width: fillW,
                              height: 12,
                              padding: const EdgeInsets.only(right: 3),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              alignment: Alignment.centerRight,
                              child: Container(
                                width: 6.5,
                                height: 6.5,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFD5DCE6),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          );
                        },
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
  }
}

class _HeroGlassIconBtn extends StatelessWidget {
  const _HeroGlassIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.78),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white),
          ),
          child: Icon(icon, size: 19, color: const Color(0xFF111111)),
        ),
      ),
    );
  }
}

class _ConstellationTrianglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final p1 = Offset(w * 0.18, h * 0.24);
    final p2 = Offset(w * 0.82, h * 0.36);
    final p3 = Offset(w * 0.46, h * 0.86);

    final glow = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawCircle(Offset(w * 0.48, h * 0.48), w * 0.38, glow);

    final line = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.9
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..close();
    canvas.drawPath(path, line);

    final dot = Paint()..color = Colors.white;
    canvas.drawCircle(p1, 3.3, dot);
    canvas.drawCircle(p2, 3.3, dot);
    canvas.drawCircle(p3, 3.3, dot);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FullBleedBlackCatHeroPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 顶部白渐变至雾霾蓝底
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFD6E2F0), Color(0xFFC3D5EC)],
        ).createShader(Offset.zero & size),
    );

    final furDark = Paint()..color = const Color(0xFF1E2024);
    // 左右大猫耳
    final leftEar = Path()
      ..moveTo(w * 0.14, h * 0.48)
      ..quadraticBezierTo(w * 0.16, h * 0.04, w * 0.25, h * 0.05)
      ..quadraticBezierTo(w * 0.38, h * 0.12, w * 0.43, h * 0.34)
      ..close();
    final rightEar = Path()
      ..moveTo(w * 0.86, h * 0.48)
      ..quadraticBezierTo(w * 0.84, h * 0.04, w * 0.75, h * 0.05)
      ..quadraticBezierTo(w * 0.62, h * 0.12, w * 0.57, h * 0.34)
      ..close();
    canvas.drawPath(leftEar, furDark);
    canvas.drawPath(rightEar, furDark);

    // 暖棕内耳廓
    final innerEar = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF8B4F2B), Color(0xFF3E2417)],
      ).createShader(Rect.fromLTWH(0, 0, w, h * 0.45));
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.27, h * 0.26), width: w * 0.13, height: h * 0.22), innerEar);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.73, h * 0.26), width: w * 0.13, height: h * 0.22), innerEar);

    // 蓬松黑猫大脸特写
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.62), width: w * 0.96, height: h * 0.78),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.1),
          radius: 0.65,
          colors: [Color(0xFF32363E), Color(0xFF17191D)],
        ).createShader(Rect.fromLTWH(0, h * 0.2, w, h * 0.8)),
    );

    // 半眯琥珀金色猫眼
    final eyeGold = Paint()..color = const Color(0xFFEAB308);
    canvas.save();
    canvas.translate(w * 0.36, h * 0.58);
    canvas.rotate(0.08);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.14, height: h * 0.065), eyeGold);
    canvas.drawCircle(const Offset(1, 0), h * 0.024, Paint()..color = const Color(0xFF111111));
    canvas.restore();

    canvas.save();
    canvas.translate(w * 0.64, h * 0.58);
    canvas.rotate(-0.08);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.14, height: h * 0.065), eyeGold);
    canvas.drawCircle(const Offset(-1, 0), h * 0.024, Paint()..color = const Color(0xFF111111));
    canvas.restore();

    // 粉色鼻尖
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.52, h * 0.68), width: w * 0.065, height: h * 0.04),
      Paint()..color = const Color(0xFFE5A999),
    );

    // 底部柔和雾蓝羽化过渡遮罩
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.70, w, h * 0.30),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFC3D5EC).withValues(alpha: 0.0),
            const Color(0xFFC3D5EC).withValues(alpha: 0.86),
            const Color(0xFFC3D5EC),
          ],
        ).createShader(Rect.fromLTWH(0, h * 0.70, w, h * 0.30)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 全出血 3D 绒感虚拟精灵特写画笔（1:1 匹配当前选中的 plush_classic / plush_working / plush_orb / plush_star_cape 形象）
class _FullBleedPlushHeroPainter extends CustomPainter {
  const _FullBleedPlushHeroPainter({required this.pose});
  final String pose;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 顶部纯净白渐变至柔雾蓝底，与下方亲密度玻璃卡无缝衔接
    final List<Color> bgColors = switch (pose) {
      'plush_star_cape' => const [Color(0xFFFAF7FF), Color(0xFFDCD6F3), Color(0xFFC3D5EC)],
      'plush_orb' => const [Color(0xFFFFFBF4), Color(0xFFDFE6F6), Color(0xFFC3D5EC)],
      'plush_classic' => const [Color(0xFFFFF9FC), Color(0xFFE0E6F5), Color(0xFFC3D5EC)],
      _ => const [Colors.white, Color(0xFFD8E4F3), Color(0xFFC3D5EC)],
    };
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: bgColors,
        ).createShader(Offset.zero & size),
    );

    // 背后柔光晕环，凸显 3D 绒感立体层次
    final cx = w * 0.5;
    canvas.drawCircle(
      Offset(cx, h * 0.44),
      h * 0.42,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white.withValues(alpha: 0.78), Colors.white.withValues(alpha: 0.0)],
        ).createShader(Rect.fromCircle(center: Offset(cx, h * 0.44), radius: h * 0.42)),
    );

    // 若为工作态，先绘头顶包耳耳机弓架（位于毛绒头顶上方外缘）
    final bodyW = (h * 0.68).clamp(150.0, w * 0.56);
    if (pose == 'plush_working') {
      final hpBand = Paint()
        ..color = const Color(0xFFAEB3BC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.5
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCenter(center: Offset(cx, h * 0.42), width: bodyW * 0.96, height: h * 0.64),
        3.22,
        2.96,
        false,
        hpBand,
      );
      // 左右包耳软垫
      for (final sign in const [-1.0, 1.0]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx + sign * bodyW * 0.49, h * 0.42), width: 20, height: 42),
            const Radius.circular(10),
          ),
          Paint()..color = const Color(0xFF949BA6),
        );
      }
    }

    // 米白奶油毛绒精灵连体轮廓（微阴影 + 暖奶白立体渐变）
    final bodyRect = Rect.fromCenter(center: Offset(cx, h * 0.56), width: bodyW, height: h * 0.84);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect.shift(const Offset(0, 6)), Radius.circular(bodyW * 0.48)),
      Paint()
        ..color = const Color(0x22334155)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, Radius.circular(bodyW * 0.48)),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.15, -0.35),
          radius: 0.95,
          colors: [Color(0xFFF3ECE3), Color(0xFFE6DACB), Color(0xFFD5C6B5)],
        ).createShader(bodyRect),
    );

    // 奶油圆脸窗口
    final faceRect = Rect.fromCenter(center: Offset(cx, h * 0.40), width: bodyW * 0.62, height: h * 0.29);
    canvas.drawRRect(
      RRect.fromRectAndRadius(faceRect, Radius.circular(faceRect.height * 0.46)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF4E8), Color(0xFFF7E4D0)],
        ).createShader(faceRect),
    );

    // 柔和腮红
    final blush = Paint()
      ..color = const Color(0xFFF4A29E).withValues(alpha: 0.52)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5);
    canvas.drawOval(Rect.fromCenter(center: Offset(cx - bodyW * 0.19, h * 0.43), width: 19, height: 11), blush);
    canvas.drawOval(Rect.fromCenter(center: Offset(cx + bodyW * 0.19, h * 0.43), width: 19, height: 11), blush);

    // 灵动黑豆眼 + 高光点
    final eyePaint = Paint()..color = const Color(0xFF1F1A17);
    final glint = Paint()..color = Colors.white.withValues(alpha: 0.92);
    for (final sign in const [-1.0, 1.0]) {
      final ex = cx + sign * bodyW * 0.13;
      final ey = h * 0.39;
      canvas.drawCircle(Offset(ex, ey), 6.2, eyePaint);
      canvas.drawCircle(Offset(ex - 2.0, ey - 2.2), 2.1, glint);
    }

    // 治愈系微笑弧线
    final smile = Paint()
      ..color = const Color(0xFF4A372F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(cx, h * 0.415), width: 22, height: 14),
      0.22,
      2.7,
      false,
      smile,
    );

    // 按当前虚拟形象姿势绘制标志性配饰
    if (pose == 'plush_working') {
      // 右下角银灰色笔记本电脑
      final laptop = Path()
        ..moveTo(cx + bodyW * 0.08, h * 0.72)
        ..lineTo(cx + bodyW * 0.18, h * 0.50)
        ..lineTo(cx + bodyW * 0.58, h * 0.50)
        ..lineTo(cx + bodyW * 0.48, h * 0.72)
        ..close();
      canvas.drawPath(
        laptop,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFB4BAC5), Color(0xFF8C93A0)],
          ).createShader(Rect.fromLTWH(cx, h * 0.48, bodyW * 0.6, h * 0.28)),
      );
      canvas.drawCircle(Offset(cx + bodyW * 0.34, h * 0.61), 4.2, Paint()..color = Colors.white.withValues(alpha: 0.75));
    } else if (pose == 'plush_orb') {
      // 胸前发光蓝紫星云魔法球
      final orbCenter = Offset(cx, h * 0.63);
      canvas.drawCircle(
        orbCenter,
        30,
        Paint()
          ..color = const Color(0xFF818CF8).withValues(alpha: 0.32)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      canvas.drawCircle(
        orbCenter,
        22,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.28, -0.3),
            colors: [Color(0xFFEEF2FF), Color(0xFF818CF8), Color(0xFF4F46E5)],
          ).createShader(Rect.fromCircle(center: orbCenter, radius: 22)),
      );
    } else if (pose == 'plush_star_cape') {
      // 深紫天鹅绒星辰披肩 + 胸前立体金星勋章
      final cape = Path()
        ..moveTo(cx - bodyW * 0.44, h * 0.54)
        ..quadraticBezierTo(cx, h * 0.66, cx + bodyW * 0.44, h * 0.54)
        ..lineTo(cx + bodyW * 0.50, h * 0.74)
        ..quadraticBezierTo(cx, h * 0.84, cx - bodyW * 0.50, h * 0.74)
        ..close();
      canvas.drawPath(
        cape,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF6D48A8), Color(0xFF4B2E7D)],
          ).createShader(Rect.fromLTWH(cx - bodyW * 0.5, h * 0.52, bodyW, h * 0.34)),
      );
      canvas.drawCircle(Offset(cx, h * 0.63), 11, Paint()..color = const Color(0xFFF59E0B));
      canvas.drawCircle(Offset(cx - 2, h * 0.61), 3.5, Paint()..color = const Color(0xFFFEF3C7));
    }

    // 底部柔和雾蓝羽化过渡遮罩，确保标题文字清晰可读并与下方渐变背景自然融合
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.64, w, h * 0.36),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFC3D5EC).withValues(alpha: 0.0),
            const Color(0xFFC3D5EC).withValues(alpha: 0.82),
            const Color(0xFFC3D5EC),
          ],
        ).createShader(Rect.fromLTWH(0, h * 0.64, w, h * 0.36)),
    );
  }

  @override
  bool shouldRepaint(covariant _FullBleedPlushHeroPainter oldDelegate) => oldDelegate.pose != pose;
}
