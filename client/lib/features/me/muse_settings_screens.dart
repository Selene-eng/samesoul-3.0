import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';

/// 1:1 复刻 Muse 截图 #29 & #30：《外观》（实时手机聊天预览框 + 7 色圆环色板 + 虚拟形象外观 + 浅色/深色模式）
class MuseAppearanceScreen extends StatelessWidget {
  const MuseAppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final selectedColor = SamesoulAppState.museChatSwatchColors[state.chatBubbleThemeIndex];
    final isDarkBubble = state.chatBubbleThemeIndex == 2;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F7F8),
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: const Text('外观', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF111111))),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
            children: [
              // 1. 顶部实时手机聊天预览框（1:1 复刻截图 #29）
              Center(
                child: Container(
                  width: 248,
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                    border: Border(
                      top: BorderSide(color: selectedColor == const Color(0xFF18181B) ? const Color(0xFF9CA3AF) : selectedColor, width: 3.5),
                      left: BorderSide(color: selectedColor == const Color(0xFF18181B) ? const Color(0xFF9CA3AF) : selectedColor, width: 3.5),
                      right: BorderSide(color: selectedColor == const Color(0xFF18181B) ? const Color(0xFF9CA3AF) : selectedColor, width: 3.5),
                      bottom: const BorderSide(color: Color(0xFFE5E7EB), width: 1),
                    ),
                  ),
                  child: Column(
                    children: [
                      // 迷你顶部吉祥物胶囊
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFECEEF2), Color(0xFFF9FAFB)],
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            const SamesoulMascotAvatar(size: 32),
                            Transform.translate(
                              offset: const Offset(0, -4),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(999),
                                  boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 4)],
                                ),
                                child: Text(
                                  state.agentName,
                                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // 气泡 1（右：用户）
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          width: 128,
                          height: 36,
                          decoration: BoxDecoration(
                            color: selectedColor,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            '帮我排一下今天日程',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isDarkBubble ? Colors.white : const Color(0xFF111111),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // 气泡 2（左：Agent）
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: 96,
                          height: 22,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAECEF),
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // 气泡 3（右：用户）
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          width: 92,
                          height: 22,
                          decoration: BoxDecoration(
                            color: selectedColor,
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // 气泡 4（左：Agent 底部高块）
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: 148,
                          height: 44,
                          decoration: const BoxDecoration(
                            color: Color(0xFFEAECEF),
                            borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // 2. 聊天主题 7 色圆环色板
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text('聊天主题', style: TextStyle(fontSize: 14, color: Color(0xFF5F6368), fontWeight: FontWeight.w600)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    for (int i = 0; i < SamesoulAppState.museChatSwatchColors.length; i++)
                      GestureDetector(
                        onTap: () => state.setAppearanceConfig(swatchIndex: i),
                        child: Container(
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: state.chatBubbleThemeIndex == i
                                  ? SamesoulAppState.museChatSwatchColors[i]
                                  : Colors.transparent,
                              width: 2.2,
                            ),
                          ),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: SamesoulAppState.museChatSwatchColors[i],
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: i == 0 ? const SamesoulMascotAvatar(size: 22) : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 3. 虚拟形象外观（大小 / 背景颜色）
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text('虚拟形象外观', style: TextStyle(fontSize: 14, color: Color(0xFF5F6368), fontWeight: FontWeight.w600)),
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    ListTile(
                      title: const Text('大小', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(state.avatarSizeOption, style: const TextStyle(fontSize: 15, color: Color(0xFF5F6368))),
                          const SizedBox(width: 4),
                          const Icon(Icons.unfold_more_rounded, size: 19, color: Color(0xFF5F6368)),
                        ],
                      ),
                      onTap: () {
                        const opts = ['大', '中', '小'];
                        final next = opts[(opts.indexOf(state.avatarSizeOption) + 1) % opts.length];
                        state.setAppearanceConfig(avatarSize: next);
                      },
                    ),
                    const Divider(height: 1, indent: 16, color: Color(0xFFEFEFEF)),
                    ListTile(
                      title: const Text('背景颜色', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(state.avatarBgOption, style: const TextStyle(fontSize: 15, color: Color(0xFF5F6368))),
                          const SizedBox(width: 4),
                          const Icon(Icons.unfold_more_rounded, size: 19, color: Color(0xFF5F6368)),
                        ],
                      ),
                      onTap: () {
                        const opts = ['系统', '纯净白', '暖雾灰'];
                        final next = opts[(opts.indexOf(state.avatarBgOption) + 1) % opts.length];
                        state.setAppearanceConfig(avatarBg: next);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 4. 模式（系统 / 浅色 ✓ / 深色）
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text('模式', style: TextStyle(fontSize: 14, color: Color(0xFF5F6368), fontWeight: FontWeight.w600)),
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    for (final (idx, mode) in [(0, '系统'), (1, '浅色'), (2, '深色')]) ...[
                      if (idx > 0) const Divider(height: 1, indent: 16, color: Color(0xFFEFEFEF)),
                      ListTile(
                        title: Text(mode, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                        trailing: state.appearanceBrightnessMode == mode
                            ? Container(
                                width: 22,
                                height: 22,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF111111),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                              )
                            : Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: const Color(0xFF111111), width: 1.8),
                                ),
                              ),
                        onTap: () {
                          state.setAppearanceConfig(brightnessMode: mode);
                          if (mode == '深色') {
                            state.setHomeTheme(HomeTheme.coffee);
                          } else {
                            state.setHomeTheme(HomeTheme.blue);
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 1:1 复刻 Muse 截图 #31：《声音和虚拟形象》（声音 Wry Noodle / 实时虚拟形象 / 后台对话）
class MuseVoiceAndAvatarScreen extends StatelessWidget {
  const MuseVoiceAndAvatarScreen({super.key});

  void _openVoicePicker(BuildContext context, SamesoulAppState state) {
    const voices = [
      ('Wry Noodle · 清朗', '自然轻快，适合早晚报耳语播报'),
      ('Warm Breeze · 温和知性', '语速舒缓，适合长辈关怀与睡前复盘'),
      ('Crisp Mint · 干练直给', '吐字清晰紧凑，适合会议前速览提词'),
      ('Calm Amber · 沉稳陪伴', '低频温暖，适合随身闪念对话'),
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('选择语音音色', style: SamesoulText.cardTitle),
            const SizedBox(height: 10),
            for (final v in voices)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.graphic_eq_rounded, color: Color(0xFF2557D6)),
                title: Text(v.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(v.$2),
                trailing: state.selectedVoiceName == v.$1 ? const Icon(Icons.check_circle_rounded, color: Color(0xFF2557D6)) : null,
                onTap: () {
                  state.setVoiceAndAvatarConfig(voiceName: v.$1);
                  Navigator.pop(ctx);
                  showSamesoulToast(context, '已切换语音音色为「${v.$1}」');
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F7F8),
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: const Text('声音和虚拟形象', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF111111))),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
            children: [
              Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                child: ListTile(
                  title: const Text('声音', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w500)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(state.selectedVoiceName, style: const TextStyle(fontSize: 15.5, color: Color(0xFF5F6368))),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded, color: Color(0xFF9CA3AF)),
                    ],
                  ),
                  onTap: () => _openVoicePicker(context, state),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                child: ListTile(
                  title: const Text('实时虚拟形象', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w500)),
                  trailing: SamesoulSwitch(
                    value: state.liveAvatarEnabled,
                    onChanged: (v) => state.setVoiceAndAvatarConfig(liveAvatar: v),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                child: ListTile(
                  title: const Text('后台对话', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w500)),
                  trailing: SamesoulSwitch(
                    value: state.backgroundVoiceChatEnabled,
                    onChanged: (v) => state.setVoiceAndAvatarConfig(bgChat: v),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '你使用其他应用或关闭屏幕时，继续与${state.agentName}对话。',
                  style: const TextStyle(fontSize: 13.5, color: Color(0xFF5F6368)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 1:1 复刻 Muse 截图 #34 & #35：《数据控制》（隐私盾牌卡 + 模型改进开关 + 已归档旁聊 / 把记忆导入 / 下载智能体数据确认弹窗 + 重置）
class MuseDataControlsScreen extends StatelessWidget {
  const MuseDataControlsScreen({super.key});

  void _openDownloadConfirmDialog(BuildContext context, SamesoulAppState state) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '下载你的智能体数据？',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
                ),
                const SizedBox(height: 10),
                const Text(
                  '这将下载你的聊天、文件和其他个人记忆数据的副本。',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: Color(0xFF5F6368), height: 1.45),
                ),
                const SizedBox(height: 22),
                GestureDetector(
                  onTap: () {
                    state.triggerAgentDataExport();
                    Clipboard.setData(
                      ClipboardData(
                        text: '{"agent":"${state.agentName}","user":"${state.userName}","about":"${state.wikiAbout}"}',
                      ),
                    );
                    Navigator.pop(ctx);
                    showSamesoulToast(context, '已开始准备导出（摘要快照已同步复制到剪贴板）');
                  },
                  child: Container(
                    width: double.infinity,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2557D6),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text('下载', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                  ),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () => Navigator.pop(ctx),
                  child: Container(
                    width: double.infinity,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F3F5),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text('取消', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111111))),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openArchivedSideChatsSheet(BuildContext context, SamesoulAppState state) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('已归档的旁聊', style: SamesoulText.cardTitle),
            const SizedBox(height: 6),
            const Text('旁聊默认不污染长期记忆，仅保留你主动归档的最终结论。', style: SamesoulText.rowSubtitle),
            const SizedBox(height: 12),
            for (final item in state.archivedSideChats)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.archive_outlined, color: Color(0xFF2557D6)),
                title: Text(item, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F7F8),
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: const Text('数据控制', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF111111))),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 36),
            children: [
              // Card 1: 我们重视你的隐私
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.verified_user_rounded, size: 24, color: Color(0xFF111111)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('我们重视你的隐私', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF111111))),
                          const SizedBox(height: 4),
                          RichText(
                            text: const TextSpan(
                              style: TextStyle(fontSize: 14, color: Color(0xFF3C4043), height: 1.45),
                              children: [
                                TextSpan(text: '端侧声纹只记你说的，每个专家与技能均受最小记忆范围锁约束。 '),
                                TextSpan(
                                  text: '详细了解',
                                  style: TextStyle(color: Color(0xFF1A56DB), fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Card 2: 帮助改进我们的 AI 模型
              Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                child: ListTile(
                  title: const Text('帮助改进我们的 AI 模型', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w500)),
                  trailing: SamesoulSwitch(
                    value: state.helpImproveModel,
                    onChanged: state.setHelpImproveModel,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '允许在脱敏匿名的前提下使用互动反馈改进 ${state.agentName} 体验（可随时关闭）。',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF5F6368)),
                ),
              ),
              const SizedBox(height: 18),

              // Card 3: 已归档的旁聊 / 把记忆导入 / 下载你的智能体数据
              Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                child: Column(
                  children: [
                    ListTile(
                      title: const Text('已归档的旁聊', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w500)),
                      trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF9CA3AF)),
                      onTap: () => _openArchivedSideChatsSheet(context, state),
                    ),
                    const Divider(height: 1, indent: 16, color: Color(0xFFEFEFEF)),
                    ListTile(
                      title: Text('把记忆导入${state.agentName}', style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w500)),
                      trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF9CA3AF)),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const MuseImportMemoryScreen()),
                      ),
                    ),
                    const Divider(height: 1, indent: 16, color: Color(0xFFEFEFEF)),
                    ListTile(
                      title: Text(
                        '下载你的智能体数据',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w500,
                          color: state.dataExportPreparing ? const Color(0xFF9AA0A6) : const Color(0xFF111111),
                        ),
                      ),
                      subtitle: state.dataExportPreparing
                          ? const Text('正在准备导出...', style: TextStyle(fontSize: 13.5, color: Color(0xFF5F6368)))
                          : null,
                      trailing: Icon(
                        state.dataExportPreparing ? Icons.download_rounded : Icons.chevron_right_rounded,
                        color: const Color(0xFF9AA0A6),
                      ),
                      onTap: state.dataExportPreparing ? null : () => _openDownloadConfirmDialog(context, state),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Card 4: 重置
              Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                child: ListTile(
                  title: Text(
                    '重置${state.agentName}',
                    style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: Color(0xFF9E2A2B)),
                  ),
                  onTap: () {
                    state.resetDemoData();
                    Navigator.pop(context);
                    showSamesoulToast(context, '已重置并恢复初始演示状态');
                  },
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '永久删除你的${state.agentName}数据，包括聊天记录、文件和正在进行的任务。',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF5F6368)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 1:1 复刻 Muse 截图 #32 & #33：《把记忆导入小同》（一键复制便携记忆迁移 Prompt + 粘贴框 + 添加记忆 + 导入聊天 .zip）
class MuseImportMemoryScreen extends StatefulWidget {
  const MuseImportMemoryScreen({super.key});

  @override
  State<MuseImportMemoryScreen> createState() => _MuseImportMemoryScreenState();
}

class _MuseImportMemoryScreenState extends State<MuseImportMemoryScreen> {
  final TextEditingController _pasteCtrl = TextEditingController();

  @override
  void dispose() {
    _pasteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final canSubmit = _pasteCtrl.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F7F8),
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: Text('把记忆导入${state.agentName}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF111111))),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 40),
            children: [
              const Text(
                '把这个提示复制到与其他 AI 提供商的聊天中，然后在下方粘贴回复。',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Color(0xFF111111), height: 1.4),
              ),
              const SizedBox(height: 12),

              // 提示词卡片 + 右下角悬浮「复制」白色胶囊按钮
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 34),
                      child: Text(
                        SamesoulAppState.portableMemoryMigrationPrompt,
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, color: Color(0xFF111111), height: 1.5),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: GestureDetector(
                        onTap: () {
                          Clipboard.setData(const ClipboardData(text: SamesoulAppState.portableMemoryMigrationPrompt));
                          showSamesoulToast(context, '✓ 记忆迁移提示词已复制！可去 ChatGPT / Claude / Gemini 粘贴');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: const Color(0xFFE5E7EB)),
                            boxShadow: SamesoulShadow.card,
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.copy_rounded, size: 15, color: Color(0xFF111111)),
                              SizedBox(width: 5),
                              Text('复制', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFF111111))),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              const Text(
                '将回复粘贴到这里',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: TextField(
                  controller: _pasteCtrl,
                  maxLines: 7,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: '将你的信息粘贴到这里...',
                    hintStyle: TextStyle(fontSize: 15.5, color: Color(0xFF75757A)),
                    border: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 添加记忆主按钮（未输入时浅蓝灰禁用，输入后皇家蓝激活）
              GestureDetector(
                onTap: canSubmit
                    ? () {
                        final count = state.importPortableMemorySnapshot(_pasteCtrl.text);
                        _pasteCtrl.clear();
                        setState(() {});
                        showSamesoulToast(context, '🎉 成功提炼并导入 $count 条持久记忆至记忆库 · 亲密度 +25');
                      }
                    : null,
                child: Container(
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: canSubmit ? const Color(0xFF2557D6) : const Color(0xFFB0C4E8),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '添加记忆',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: canSubmit ? Colors.white : const Color(0xFFDCE6F7),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${state.agentName}会读取这条内容，并记住其中的持久信息。这不是一份逐字复制的副本。',
                style: const TextStyle(fontSize: 13, color: Color(0xFF5F6368), height: 1.4),
              ),
              const SizedBox(height: 26),

              // 导入聊天 (.zip) 区块（1:1 复刻截图 #33）
              const Text(
                '导入聊天',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
              ),
              const SizedBox(height: 6),
              Text(
                '从支持的 AI 助手导出你的聊天，并将 .zip 文件上传到${state.agentName}。',
                style: const TextStyle(fontSize: 14.5, color: Color(0xFF5F6368), height: 1.4),
              ),
              const SizedBox(height: 4),
              const Text(
                '支持：ChatGPT、Claude、Gemini、Meta AI',
                style: TextStyle(fontSize: 13.5, color: Color(0xFF5F6368)),
              ),
              const SizedBox(height: 14),
              GestureDetector(
                onTap: () {
                  state.importPortableMemorySnapshot(
                    '• 源自 ChatGPT / Claude 历史对话导出包 (.zip)\n• 自动提炼产品方法论、代码规范偏好与高频沟通文风',
                  );
                  showSamesoulToast(context, '📦 已导入外部 AI 历史聊天压缩包并完成脱敏记忆归档 · 亲密度 +25');
                },
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFD1D5DB)),
                  ),
                  child: const Text(
                    '添加 (.zip)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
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

/// 复刻 Muse 截图 #27：《钱包》与《安全凭证存储库》管理页
class MuseVaultAndWalletScreen extends StatefulWidget {
  const MuseVaultAndWalletScreen({super.key});

  @override
  State<MuseVaultAndWalletScreen> createState() => _MuseVaultAndWalletScreenState();
}

class _MuseVaultAndWalletScreenState extends State<MuseVaultAndWalletScreen> {
  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);

    return SamesoulGradientScaffold(
      maxWidth: 600,
      appBar: AppBar(title: const Text('钱包与安全凭证存储库', style: SamesoulText.sectionHeader)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
        children: [
          const SamesoulSectionLabel('智能体钱包与 Sentinel 支付门禁'),
          const SizedBox(height: 6),
          SamesoulCard(
            color: Colors.white.withValues(alpha: 0.92),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('单笔自动代办限额', style: SamesoulText.cardTitle),
                    SamesoulBadge.blue('¥${state.walletSingleLimit.toInt()} 内需确认'),
                  ],
                ),
                const SizedBox(height: 4),
                const Text('任何外部订票、硬件商城结算或续费动作均默认拦截并生成 Sentinel 门禁确认单。', style: SamesoulText.rowSubtitle),
                Slider(
                  value: state.walletSingleLimit,
                  min: 0,
                  max: 1000,
                  divisions: 10,
                  label: '¥${state.walletSingleLimit.toInt()}',
                  onChanged: (v) {
                    setState(() => state.walletSingleLimit = v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          const SamesoulSectionLabel('端侧安全凭证存储库（零明文暴露）'),
          const SizedBox(height: 6),
          SamesoulGroupedList(
            children: [
              for (final cred in state.credentialVaultItems)
                SamesoulRow(
                  leading: const Icon(Icons.vpn_key_outlined, color: Color(0xFF2557D6)),
                  title: '${cred.$1} · ${cred.$2}',
                  subtitle: cred.$3,
                  trailing: const SamesoulBadge.ok('硬件加密'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
