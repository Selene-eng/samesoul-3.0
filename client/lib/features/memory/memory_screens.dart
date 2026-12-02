import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';
import '../chat/media_generation_widgets.dart';
import '../me/family_and_mall_screens.dart';
import '../me/me_screens.dart';

/// Tab 3：记忆（完整保留 Today 记忆模块 + 搬入低保真原型「我的档案 · 随身记录 · 日记报告 · 资料库」四子栏 + Samesoul 差异化声纹锁/时态溯源/先问再记）
class MemoryTab extends StatelessWidget {
  const MemoryTab({super.key});

  void _openEditPortraitDialog(BuildContext context, SamesoulAppState state) {
    final aboutCtrl = TextEditingController(text: state.wikiAbout);
    final portraitCtrl = TextEditingController(text: state.narrativePortrait);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('校准《我对你的了解》与关于我', style: SamesoulText.cardTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('常驻摘要（AI 每轮对话必读，改一句立刻按新的来）', style: SamesoulText.rowSubtitle),
              const SizedBox(height: 6),
              TextField(
                controller: aboutCtrl,
                maxLines: 3,
                decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 12),
              const Text('第一人称叙事画像', style: SamesoulText.rowSubtitle),
              const SizedBox(height: 6),
              TextField(
                controller: portraitCtrl,
                maxLines: 5,
                decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              state.updateWikiAbout(aboutCtrl.text, portraitCtrl.text);
              Navigator.pop(ctx);
              showSamesoulToast(context, '个人档案已校准，下一轮对话立即生效 · 亲密度 +2');
            },
            child: const Text('保存生效'),
          ),
        ],
      ),
    );
  }

  void _openUploadSheet(BuildContext context, SamesoulAppState state) {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('上传参考文件至记忆库', style: SamesoulText.cardTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(hintText: '文件名（例：2026目标规划.md）', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bodyCtrl,
              maxLines: 4,
              decoration: const InputDecoration(hintText: '输入或粘贴参考内容...', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              final title = titleCtrl.text.trim().isEmpty ? '2026个人参考规划.md' : titleCtrl.text.trim();
              final content = bodyCtrl.text.trim().isEmpty ? '手动上传的参考资料，已建立端侧记忆索引。' : bodyCtrl.text.trim();
              state.addNoteToFolder('mf_about', title, content);
              state.addUploadedDoc(title, content);
              Navigator.pop(ctx);
              showSamesoulToast(context, '已同步存入记忆文件夹与资料库 · 亲密度 +2');
            },
            child: const Text('上传'),
          ),
        ],
      ),
    );
  }

  void _openGlobalMemorySearch(BuildContext context, SamesoulAppState state) {
    final searchCtrl = TextEditingController(text: state.docSearchQuery);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SamesoulColors.solidSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SamesoulRadius.lg)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final matchedPeople = state.peopleWiki
              .where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || p.summary.toLowerCase().contains(q))
              .toList();
          final matchedDocs = state.docs
              .where((d) => q.isEmpty || d.title.toLowerCase().contains(q) || d.content.toLowerCase().contains(q))
              .toList();
          return Padding(
            padding: EdgeInsets.fromLTRB(18, 16, 18, MediaQuery.viewInsetsOf(ctx).bottom + 24),
            child: SizedBox(
              height: MediaQuery.sizeOf(ctx).height * 0.6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('全局记忆检索（档案 · 录音 · 日记 · 资料库）', style: SamesoulText.cardTitle),
                  const SizedBox(height: 10),
                  TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    onChanged: (v) {
                      state.setDocSearch(v);
                      setSheetState(() {});
                    },
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search_rounded),
                      hintText: '搜索人物（王经理/妈妈）、承诺、文档或录音...',
                      filled: true,
                      fillColor: const Color(0xFFF3F6FB),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                        borderSide: BorderSide.none,
                      ),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView(
                      children: [
                        if (matchedPeople.isNotEmpty) ...[
                          const SamesoulSectionLabel('匹配人物档案'),
                          for (final p in matchedPeople)
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.person_outline_rounded, color: SamesoulColors.brandBlue),
                              title: Text('${p.name} · ${p.role}', style: SamesoulText.rowTitle),
                              subtitle: Text(p.summary, maxLines: 1, overflow: TextOverflow.ellipsis),
                              onTap: () {
                                Navigator.pop(ctx);
                                _showPersonDetailSheet(context, state, p);
                              },
                            ),
                        ],
                        if (matchedDocs.isNotEmpty) ...[
                          const SamesoulSectionLabel('匹配资料与纪要'),
                          for (final d in matchedDocs)
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.description_outlined, color: SamesoulColors.memoryGreen),
                              title: Text(d.title, style: SamesoulText.rowTitle),
                              subtitle: Text(d.subtitle),
                              onTap: () {
                                Navigator.pop(ctx);
                                state.setMemorySubTab(3);
                              },
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openCreateRootFolderModal(BuildContext context, SamesoulAppState state) {
    final nameCtrl = TextEditingController();
    final subCtrl = TextEditingController(text: '自定义记忆文件夹');
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新建记忆文件夹', style: SamesoulText.cardTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: '文件夹名称（例：projects · 项目复盘）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: subCtrl,
              decoration: const InputDecoration(
                hintText: '简短备注说明',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              final folderName = nameCtrl.text.trim().isEmpty ? '新建文件夹' : nameCtrl.text.trim();
              state.createMemoryFolder(folderName, subCtrl.text);
              state.setMemorySubTab(0);
              Navigator.pop(ctx);
              showSamesoulToast(context, '已在「全部」下新建文件夹「$folderName」 · 亲密度 +2');
            },
            child: const Text('创建'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // 顶部栏：记忆 + 搜索按钮 + 右上角圆形书本弹出菜单（1:1 复刻红框截图 4 项功能！）
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
            child: Row(
              children: [
                const Text('记忆', style: SamesoulText.heroTitle),
                const Spacer(),
                GestureDetector(
                  onTap: () => _openGlobalMemorySearch(context, state),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                    decoration: BoxDecoration(
                      color: SamesoulColors.solidSurface,
                      borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                      boxShadow: SamesoulShadow.card,
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.search_rounded, size: 16, color: SamesoulColors.ink),
                        SizedBox(width: 4),
                        Text('搜索', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: SamesoulColors.ink)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  tooltip: '记忆操作菜单',
                  offset: const Offset(0, 46),
                  color: Colors.white,
                  surfaceTintColor: Colors.white,
                  elevation: 10,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  onSelected: (action) {
                    switch (action) {
                      case 'add_file':
                        _openUploadSheet(context, state);
                      case 'connect_apps':
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const AppConnectorsScreen()),
                        );
                      case 'chat_agent':
                        state.setTab(0);
                      case 'new_folder':
                        _openCreateRootFolderModal(context, state);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem<String>(
                      value: 'add_file',
                      height: 48,
                      child: Row(
                        children: [
                          Icon(Icons.cloud_upload_outlined, size: 21, color: SamesoulColors.ink),
                          SizedBox(width: 12),
                          Text('添加与你有关的文件', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: SamesoulColors.ink)),
                        ],
                      ),
                    ),
                    const PopupMenuItem<String>(
                      value: 'connect_apps',
                      height: 48,
                      child: Row(
                        children: [
                          Icon(Icons.mediation_rounded, size: 21, color: SamesoulColors.ink),
                          SizedBox(width: 12),
                          Text('设置连接应用', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: SamesoulColors.ink)),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'chat_agent',
                      height: 48,
                      child: Row(
                        children: [
                          const Icon(Icons.chat_bubble_outline_rounded, size: 20, color: SamesoulColors.ink),
                          const SizedBox(width: 12),
                          Text('和${state.agentName}聊聊', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: SamesoulColors.ink)),
                        ],
                      ),
                    ),
                    const PopupMenuItem<String>(
                      value: 'new_folder',
                      height: 48,
                      child: Row(
                        children: [
                          Icon(Icons.create_new_folder_outlined, size: 21, color: SamesoulColors.ink),
                          SizedBox(width: 12),
                          Text('新建文件夹', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: SamesoulColors.ink)),
                        ],
                      ),
                    ),
                  ],
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: SamesoulColors.solidSurface,
                      shape: BoxShape.circle,
                      boxShadow: SamesoulShadow.card,
                    ),
                    child: const Icon(Icons.menu_book_rounded, size: 19, color: SamesoulColors.ink),
                  ),
                ),
              ],
            ),
          ),

          // 低保真原型定稿 4 子页切换胶囊（我的档案 · 随身记录 · 日记报告 · 资料库）
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: SamesoulSubTabs(
              labels: const ['我的档案', '随身记录', '日记报告', '资料库'],
              selectedIndex: state.memorySubTab,
              onSelected: state.setMemorySubTab,
            ),
          ),
          const SizedBox(height: 10),

          // 内容区
          Expanded(
            child: switch (state.memorySubTab) {
              0 => _TodayAndWikiArchiveSubView(
                  state: state,
                  onEditPortrait: () => _openEditPortraitDialog(context, state),
                  onUploadFile: () => _openUploadSheet(context, state),
                ),
              1 => _AmbientRecordingSubView(state: state),
              2 => _PeriodicReportsSubView(state: state),
              _ => _KnowledgeDocsSubView(
                  state: state,
                  onUploadDoc: () => _openUploadSheet(context, state),
                ),
            },
          ),
        ],
      ),
    );
  }
}

void _showPersonDetailSheet(BuildContext context, SamesoulAppState state, PersonWiki person) {
  final roleCtrl = TextEditingController(text: person.role);
  final sumCtrl = TextEditingController(text: person.summary);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: SamesoulColors.solidSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(SamesoulRadius.lg)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(18, 16, 18, MediaQuery.viewInsetsOf(ctx).bottom + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('人物档案 · ${person.name}', style: SamesoulText.cardTitle),
                const SamesoulBadge.blue('人机共读同源'),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: roleCtrl,
              decoration: const InputDecoration(labelText: '关系与身份', border: OutlineInputBorder(), isDense: true),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: sumCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: '相处偏好与注意事项', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            const SamesoulSectionLabel('关联承诺账本'),
            for (final pr in person.promises)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text('• $pr', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              ),
            const SizedBox(height: 8),
            const SamesoulSectionLabel('记忆溯源时间线'),
            for (final tl in person.timeline)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('🔗 $tl', style: SamesoulText.rowSubtitle),
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SamesoulButton(
                    label: '保存修改（下一轮即生效）',
                    primary: true,
                    onTap: () {
                      state.updatePersonWiki(person.id, roleCtrl.text, sumCtrl.text);
                      Navigator.pop(ctx);
                      showSamesoulToast(context, '已更新「${person.name}」档案 · 亲密度 +2');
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
    ),
  );
}

/// 子栏 0：完整保留 Today 记忆模块（蓝色三步引导卡 + 皇冠《我对你的了解》 + 全部健康四宫格 + 2×2 文件夹）
/// 同时无缝融合低保真原型的「个人 Wiki（关于我 / 人物页 / 事情页时态 / 身体页先问再记）」
class _TodayAndWikiArchiveSubView extends StatelessWidget {
  const _TodayAndWikiArchiveSubView({
    required this.state,
    required this.onEditPortrait,
    required this.onUploadFile,
  });

  final SamesoulAppState state;
  final VoidCallback onEditPortrait;
  final VoidCallback onUploadFile;

  void _showBodyHypothesisSheet(BuildContext context) {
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
            const SamesoulBadge.blue('身体页 · 先问再记（防幻觉求证）'),
            const SizedBox(height: 8),
            const Text('手表显示连续 5 天睡眠不足 6 小时、HRV 偏紧 (42ms)，是因为近期冲刺换工作阶段性熬夜吗？', style: SamesoulText.cardTitle),
            const SizedBox(height: 6),
            const Text('出处：Apple Watch 睡眠与心率变异性趋势 · 仅「健康管家」可见', style: SamesoulText.rowSubtitle),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SamesoulButton(
                    label: '是的，阶段性忙',
                    primary: true,
                    onTap: () {
                      state.confirmBodyHypothesis('已确认：近期冲刺面试阶段性晚睡（每晚 23:00 轻柔提醒）');
                      Navigator.pop(ctx);
                      showSamesoulToast(context, '已写入身体页档案 · 亲密度 +2');
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SamesoulButton(
                    label: '平时习惯如此',
                    onTap: () {
                      state.confirmBodyHypothesis('已确认：日常作息偏晚，不频繁打扰');
                      Navigator.pop(ctx);
                      showSamesoulToast(context, '已记录作息习惯 · 亲密度 +2');
                    },
                  ),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
      children: [
        // 顶部溯源提示条（低保真 mem_wiki 灵魂说明）
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              const Icon(Icons.auto_fix_high_rounded, size: 14, color: SamesoulColors.brandBlue),
              const SizedBox(width: 5),
              const Expanded(
                child: Text(
                  '凌晨 03:00 自动整理 · 你看到的就是 AI 读到的，点任意条可改可删',
                  style: TextStyle(fontSize: 11.5, color: SamesoulColors.secondaryInk, fontWeight: FontWeight.w600),
                ),
              ),
              if (!state.showMemoryGuideCard)
                GestureDetector(
                  onTap: () => state.resetDemoData(),
                  child: const Text('展开引导', style: TextStyle(fontSize: 11.5, color: SamesoulColors.brandBlue, fontWeight: FontWeight.w700)),
                ),
            ],
          ),
        ),

        // 1. 完整保留 Today 蓝色冷启动三步引导卡（1:1 复刻截图 #25，圆角白色方底图标 + × 关闭）
        if (state.showMemoryGuideCard) ...[
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF7CB2EE), Color(0xFFBBD7F8)],
              ),
              borderRadius: BorderRadius.circular(SamesoulRadius.lg),
              border: Border.all(color: Colors.white.withValues(alpha: 0.72)),
              boxShadow: SamesoulShadow.card,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const SizedBox(width: 28),
                    Expanded(
                      child: Text(
                        '${state.agentName}的记忆',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: SamesoulColors.ink),
                      ),
                    ),
                    GestureDetector(
                      onTap: state.dismissMemoryGuide,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close_rounded, size: 16, color: SamesoulColors.ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '给${state.agentName}一些可参考的信息。它知道得越多，就越能恰到好处地帮到你。',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF1E3554)),
                ),
                const SizedBox(height: 12),
                _GuideActionTile(
                  icon: Icons.note_add_outlined,
                  title: '上传文件',
                  onTap: onUploadFile,
                ),
                const SizedBox(height: 8),
                _GuideActionTile(
                  icon: Icons.hub_outlined,
                  title: '设置连接应用',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AppConnectorsScreen()),
                  ),
                ),
                const SizedBox(height: 8),
                _GuideActionTile(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: '和${state.agentName}聊聊',
                  onTap: () => state.setTab(0),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 2. 完整保留 Today 皇冠《我对小周的了解》卡片（1:1 对齐截图 #25 + 支持点击共编校准）
        SamesoulCard(
          color: SamesoulColors.solidSurface.withValues(alpha: 0.94),
          onTap: onEditPortrait,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.workspace_premium_rounded, size: 22, color: Color(0xFFE09F5A)),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: SamesoulColors.brandBlue,
                      borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                    ),
                    child: const Text('新', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('我对${state.userName}的了解', style: SamesoulText.cardTitle),
                  const Text('编辑校准 ›', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: SamesoulColors.brandBlue)),
                ],
              ),
              const SizedBox(height: 2),
              Text('更新于 ${state.portraitUpdatedAt}', style: SamesoulText.rowSubtitle),
              const SizedBox(height: 10),
              Text(
                state.narrativePortrait,
                maxLines: state.showExpandedPortrait ? null : 7,
                overflow: state.showExpandedPortrait ? TextOverflow.visible : TextOverflow.ellipsis,
                style: SamesoulText.body.copyWith(height: 1.62, color: const Color(0xFF374151)),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  GestureDetector(
                    onTap: state.toggleExpandedPortrait,
                    child: Text(
                      state.showExpandedPortrait ? '收起全文' : '...',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: SamesoulColors.secondaryInk),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () {
                      state.prepareQuoteChatDraft(
                        displayTitle: '# 我们的故事，从你的下一件事开始。 **我是${state.agentName}…',
                        fullContext: state.wikiAbout,
                        draftPrompt: '帮我修改设定：',
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF4FF),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.chat_bubble_outline_rounded, size: 13.5, color: Color(0xFF0F6CF2)),
                          SizedBox(width: 5),
                          Text(
                            '帮我修改设定',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F6CF2)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // 3. 完整保留 Today「全部」分区标题 + 健康四宫格卡片（融合 Samesoul 身体页「1条待确认」先问再记）
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('全部', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: SamesoulColors.ink)),
            GestureDetector(
              onTap: () => _showBodyHypothesisSheet(context),
              child: state.bodyHypothesisConfirmed
                  ? const SamesoulBadge.ok('✓ 身体页已确认')
                  : const SamesoulBadge.blue('身体页 · 1 条待确认 ›'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SamesoulCard(
          color: SamesoulColors.glassCard,
          padding: const EdgeInsets.all(12),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const HealthMemoryDetailScreen()),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          color: Color(0xFFF05A5A),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.favorite_rounded, size: 18, color: Colors.white),
                      ),
                      const SizedBox(height: 10),
                      const Text('健康', style: SamesoulText.cardTitle),
                      const SizedBox(height: 3),
                      Text(
                        state.healthDataConnected
                            ? (state.bodyHypothesisConfirmed ? state.bodyHypothesisResult! : '4 条数据，1 条洞察 ›')
                            : '0 条数据，0 条洞察',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: SamesoulColors.secondaryInk),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 6,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _HealthMiniTile(
                            icon: Icons.nightlight_round,
                            iconColor: const Color(0xFF2584E8),
                            value: state.healthDataConnected ? '5小时40分' : '-- 小时 -- 分钟',
                            label: '昨晚睡眠',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _HealthMiniTile(
                            icon: Icons.favorite_rounded,
                            iconColor: const Color(0xFFF97316),
                            value: state.healthDataConnected ? '68 次/分' : '-- 次/分',
                            label: '静息心率',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _HealthMiniTile(
                            icon: Icons.favorite_rounded,
                            iconColor: const Color(0xFFF59E0B),
                            value: state.healthDataConnected ? '42 毫秒' : '-- 毫秒',
                            label: 'HRV 恢复',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _HealthMiniTile(
                            icon: Icons.directions_walk_rounded,
                            iconColor: const Color(0xFF22C55E),
                            value: state.healthDataConnected ? '6,840 步' : '-- 步',
                            label: '今日步数',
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
        const SizedBox(height: 12),

        // 4. 完整保留 Today 2×2 记忆文件夹网格（1:1 对齐截图 #26–#32：about / preferences / journal / 角色设定）
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: state.memoryFolders.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.26,
          ),
          itemBuilder: (context, idx) {
            final folder = state.memoryFolders[idx];
            return GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => MemoryFolderDetailScreen(folderId: folder.id)),
              ),
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: SamesoulColors.glassCard,
                  borderRadius: BorderRadius.circular(SamesoulRadius.md + 2),
                  border: Border.all(color: SamesoulColors.glassBorder, width: 1.1),
                  boxShadow: SamesoulShadow.card,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 32,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFFFFFFF), Color(0xFFE6EEF8)],
                        ),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white),
                      ),
                      child: const Icon(Icons.folder_outlined, size: 21, color: Color(0xFF7B8CA3)),
                    ),
                    const Spacer(),
                    Text(
                      folder.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SamesoulText.rowTitle,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${folder.notes.length} 项 · ${folder.subtitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: SamesoulColors.secondaryInk),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 18),

        // 5. 低保真原型「个人 Wiki」结构化板块搬迁：关于我 + 人物页 + 事情页（带过去/现在/未来时态防过期干扰）
        SamesoulSectionLabel(
          '个人 Wiki · 关于我（人机共读同一份）',
          actionText: '编辑',
          onAction: onEditPortrait,
        ),
        SamesoulCard(
          onTap: onEditPortrait,
          child: Text(state.wikiAbout, style: SamesoulText.body),
        ),
        const SizedBox(height: 14),

        const SamesoulSectionLabel('人物页（点击查看相处偏好与历史承诺溯源）'),
        SamesoulGroupedList(
          children: [
            for (final p in state.peopleWiki)
              SamesoulRow(
                leading: CircleAvatar(
                  radius: 17,
                  backgroundColor: SamesoulColors.brandBlueBg,
                  child: Text(
                    p.name.substring(0, 1),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: SamesoulColors.brand),
                  ),
                ),
                title: p.name,
                subtitle: '${p.role} · ${p.promises.length} 笔关联承诺',
                trailing: p.role == '家人'
                    ? GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const FamilySpaceScreen()),
                        ),
                        child: const SamesoulBadge('🏡 家庭空间 ›'),
                      )
                    : null,
                onTap: () => _showPersonDetailSheet(context, state, p),
              ),
          ],
        ),
        const SizedBox(height: 14),

        const SamesoulSectionLabel('事情页（自动区分时态 · 过期事项绝不乱提醒）'),
        SamesoulGroupedList(
          children: [
            for (final m in state.mattersWiki)
              SamesoulRow(
                title: m.title,
                subtitle: '${m.subtitle}\n出处：${m.source}',
                trailing: switch (m.tense) {
                  '现在' => const SamesoulBadge.warn('现在'),
                  '未来' => const SamesoulBadge.blue('未来'),
                  _ => const SamesoulBadge('过去归档'),
                },
              ),
          ],
        ),
      ],
    );
  }
}

/// 子栏 1：低保真原型「随身记录（线下录音）」完整搬迁 + Samesoul 15秒声纹锁差异化
class _AmbientRecordingSubView extends StatelessWidget {
  const _AmbientRecordingSubView({required this.state});
  final SamesoulAppState state;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
      children: [
        SamesoulCard(
          color: Colors.white.withValues(alpha: 0.92),
          onTap: () {
            state.setMallCategory('随身录音');
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HardwareMallScreen()));
          },
          child: const Row(
            children: [
              Text('🎙️', style: TextStyle(fontSize: 22)),
              SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('搭配 Samesoul 磁吸录音卡 / 水滴吊坠无感闪记', style: SamesoulText.rowTitle),
                    SizedBox(height: 2),
                    Text('官方硬件商城热销 · 3.2mm 磁吸贴手机背面 · 积分可立减 ¥50', style: SamesoulText.rowSubtitle),
                  ],
                ),
              ),
              SamesoulBadge.blue('去商城 ›'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SamesoulCard(
          color: SamesoulColors.brandBlueBg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('🔒「只记我说的」隐私模式', style: SamesoulText.rowTitle),
                        SizedBox(height: 2),
                        Text('声纹只留本人原话，他人仅留脱敏概括，转完即删原音频', style: SamesoulText.rowSubtitle),
                      ],
                    ),
                  ),
                  SamesoulSwitch(
                    value: state.onlyMeMode,
                    onChanged: (_) {
                      state.toggleOnlyMeMode();
                      showSamesoulToast(
                        context,
                        state.onlyMeMode ? '已开启「只记我说的」声纹脱敏' : '已切换为完整对话文字记录',
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const SamesoulBadge.ok('✓ 15秒本人声纹已注册（端侧 0 额度消耗）'),
                  GestureDetector(
                    onTap: () {
                      state.enrollVoiceprint();
                      showSamesoulToast(context, '已完成 15 秒本人声纹校准');
                    },
                    child: const Text('重录声纹', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: SamesoulColors.brandBlue)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SamesoulButton(
          label: '🎙 开始新的随身记录（走耳机 / 眼镜 / 手机麦克风）',
          primary: true,
          onTap: () {
            state.addSimulatedRecording(durationSeconds: 420, topic: '与猎头李姐沟通周三面试考察重点');
            showSamesoulToast(context, '已生成声纹纪要并同步 1 笔新承诺至「今日」');
          },
        ),
        const SizedBox(height: 16),
        const SamesoulSectionLabel('最近线下谈话'),
        for (final rec in state.recordings) ...[
          SamesoulCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rec.meta, style: SamesoulText.rowSubtitle),
                const SizedBox(height: 4),
                Text(rec.title, style: SamesoulText.cardTitle),
                const SizedBox(height: 6),
                Text('纪要：${rec.summary}', style: SamesoulText.body),
                const SizedBox(height: 10),
                SamesoulGroupedList(
                  children: [
                    SamesoulRow(
                      title: rec.otherSpeaker,
                      subtitle: state.onlyMeMode ? rec.otherGist : rec.otherRaw,
                      trailing: rec.otherSpeaker.contains('待认领')
                          ? GestureDetector(
                              onTap: () {
                                state.assignRecordingSpeaker(rec.id, '李姐（猎头）');
                                showSamesoulToast(context, '已认领说话人为李姐并归入人物页');
                              },
                              child: const SamesoulBadge.blue('认领为李姐'),
                            )
                          : null,
                    ),
                    SamesoulRow(title: '你 · 本人声纹', subtitle: rec.myRaw),
                  ],
                ),
                if (rec.extractedTodos.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const SamesoulSectionLabel('听出来的待办（同步至承诺账本）'),
                  SamesoulGroupedList(
                    children: [
                      for (int i = 0; i < rec.extractedTodos.length; i++)
                        SamesoulRow(
                          title: rec.extractedTodos[i].$1,
                          subtitle: rec.extractedTodos[i].$2,
                          trailing: SamesoulSwitch(
                            value: rec.extractedTodos[i].$3,
                            onChanged: (_) {
                              state.toggleRecordingTodo(rec.id, i);
                              showSamesoulToast(context, '已更新待办同步状态');
                            },
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

/// 子栏 2：低保真原型「日记与报告（日 / 周 / 月 / 年）」完整搬迁（纯纪实可溯源 + 提意见调教文风）
class _PeriodicReportsSubView extends StatelessWidget {
  const _PeriodicReportsSubView({required this.state});
  final SamesoulAppState state;

  static const Map<String, ({String title, String meta, String summary, List<(String sentence, String source)> traces, List<String> archives})> _reportData = {
    'day': (
      title: '12月1日 · 自动日记',
      meta: '今早 07:30 自动交稿 · 纯纪实逐句可溯源',
      summary: '下午和王经理谈完报价，答应周四发方案。晚上和妈妈通了 15 分钟电话确认周末本帮菜包厢。昨晚睡了 5 小时 40 分，比前一天少 30 分钟。',
      traces: [
        ('下午和王经理谈完报价，答应周四发方案。', '出处：昨天 14:00 眼镜随身记录（47分钟）'),
        ('晚上和妈妈通了 15 分钟电话确认清淡免辣餐厅。', '出处：通话记录 & 旁聊结论归档'),
        ('昨晚睡了 5 小时 40 分，HRV 42ms 偏紧。', '出处：Apple Watch 睡眠健康同步'),
      ],
      archives: [
        '11月30日 日记 · 投递 2 家 AI 产品岗位，猫粮补货提醒',
        '11月29日 日记 · 整理面试留存漏斗复盘，早睡达标',
      ],
    ),
    'week': (
      title: '第 48 周 · 自动周报',
      meta: '每周日晚自动生成 · 覆盖 7 天记忆与健康数据',
      summary: '本周核心推进：完成 4 家简历投递、2 场重点客户沟通；承诺兑现率 85%；平均睡眠 6.1 小时（仅 2 天达标，建议下周 23:00 放下手机）。',
      traces: [
        ('完成 4 家简历投递与 1 份岗位深度调研。', '出处：「求职」空间 & 资料库'),
        ('兑现工作与个人承诺 6 笔，1 笔待王经理周五过会。', '出处：双向承诺账本'),
      ],
      archives: [
        '第 47 周 周报 · 上家公司项目交接全部封版',
        '第 46 周 周报 · 启动年底求职冲刺空间',
      ],
    ),
    'month': (
      title: '2026年11月 · 月报',
      meta: '每月 1 日自动生成 · 跨度复盘',
      summary: '本月关键词：换工作冲刺、重点客户收尾、睡眠偏少。共记录线下随身谈话 9 场，兑现承诺 14 笔，推进 2 个核心长期目标空间。',
      traces: [
        ('累计线下声纹随身记录 9 场，0 隐私外泄。', '出处：随身记录端侧声纹库'),
        ('静息心率均值 68 次/分，月底两周睡眠时长下降 14%。', '出处：系统健康月度趋势'),
      ],
      archives: [
        '2026年10月 月报 · 秋季出行与年度项目收官',
        '2026年09月 月报 · Q3 渠道复盘与猫咪酥酥年度体检',
      ],
    ),
    'year': (
      title: '2026 年度报告（实时累计）',
      meta: '已陪伴记录 335 天 · 年底自动封版',
      summary: '2026 年共陪伴 335 天：沉淀关键人物档案 24 位，推进大目标 3 项，累计自动纪实日记 318 篇，帮你守住每一次口头答应的事。',
      traces: [
        ('沉淀 24 位关键人物偏好与生日纪念日。', '出处：我的档案 · 人物页'),
        ('累计拦截 42 次对外日历/消息误操作风险。', '出处：Sentinel 门禁审计日志'),
      ],
      archives: [
        '2025 年度报告（历史封版归档）',
      ],
    ),
  };

  void _openFullReportSheet(BuildContext context, String periodKey) {
    final cur = _reportData[periodKey] ?? _reportData['day']!;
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
            const SamesoulBadge.blue('逐句溯源视图 · 绝不虚构编造'),
            const SizedBox(height: 8),
            Text(cur.title, style: SamesoulText.cardTitle),
            const SizedBox(height: 12),
            for (final tr in cur.traces) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F8FD),
                  borderRadius: BorderRadius.circular(SamesoulRadius.sm),
                  border: Border.all(color: SamesoulColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr.$1, style: SamesoulText.body),
                    const SizedBox(height: 4),
                    Text('🔗 ${tr.$2}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: SamesoulColors.brandBlue)),
                  ],
                ),
              ),
            ],
            SamesoulButton(label: '关闭', primary: true, onTap: () => Navigator.pop(ctx)),
          ],
        ),
      ),
    );
  }

  void _openStyleFeedbackDialog(BuildContext context) {
    final ctrl = TextEditingController(text: state.reportStyleFeedback);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('给主编 AI 提文风意见', style: SamesoulText.cardTitle),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: '例：写得更精炼一点，先列数字结论，少用抒情形容词...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              final txt = ctrl.text.trim().isEmpty ? '先列核心结论与数字，少抒情' : ctrl.text.trim();
              state.setReportStyleFeedback(txt);
              Navigator.pop(ctx);
              showSamesoulToast(context, '已写入提醒规则与文风偏好，下期报告自动生效');
            },
            child: const Text('记住口味'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const keys = ['day', 'week', 'month', 'year'];
    final periodIdx = keys.indexOf(state.reportPeriod).clamp(0, 3);
    final cur = _reportData[state.reportPeriod] ?? _reportData['day']!;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
      children: [
        SamesoulSubTabs(
          labels: const ['日记', '周报', '月报', '年报'],
          selectedIndex: periodIdx,
          onSelected: (i) => state.setReportPeriod(keys[i]),
        ),
        const SizedBox(height: 12),
        SamesoulCard(
          color: SamesoulColors.brandBlueBg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(cur.meta, style: SamesoulText.rowSubtitle),
              const SizedBox(height: 6),
              Text(cur.title, style: SamesoulText.cardTitle),
              const SizedBox(height: 8),
              Text(cur.summary, style: SamesoulText.body.copyWith(height: 1.55)),
              if (state.reportStyleFeedback.isNotEmpty) ...[
                const SizedBox(height: 8),
                SamesoulBadge.ok('✓ 已应用主编意见：${state.reportStyleFeedback}'),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SamesoulButton(
                      label: '阅读全文与逐句出处',
                      primary: true,
                      onTap: () => _openFullReportSheet(context, state.reportPeriod),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SamesoulButton(
                      label: '提意见调文风',
                      onTap: () => _openStyleFeedbackDialog(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SamesoulSectionLabel('往期纪实归档（聚焦周期复盘）'),
        SamesoulGroupedList(
          children: [
            for (final item in cur.archives)
              SamesoulRow(
                title: item,
                onTap: () => _openFullReportSheet(context, state.reportPeriod),
              ),
          ],
        ),
      ],
    );
  }
}

/// 子栏 3：低保真原型「资料库（2.0 知识库合并）」完整搬迁（AI 产出的 + 我上传的 + 一键跳回原对话）
class _KnowledgeDocsSubView extends StatelessWidget {
  const _KnowledgeDocsSubView({required this.state, required this.onUploadDoc});
  final SamesoulAppState state;
  final VoidCallback onUploadDoc;

  void _openDocReader(BuildContext context, DocItem doc) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SamesoulColors.solidSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SamesoulRadius.lg)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            doc.isAiGenerated ? const SamesoulBadge.blue('AI 产出文档') : const SamesoulBadge('用户上传 · 原 2.0 知识库'),
            const SizedBox(height: 8),
            Text(doc.title, style: SamesoulText.cardTitle),
            const SizedBox(height: 4),
            Text(doc.subtitle, style: SamesoulText.rowSubtitle),
            if (doc.originChatHint != null) ...[
              const SizedBox(height: 10),
              GestureDetector(
                onTap: () {
                  Navigator.pop(ctx);
                  state.setTab(0);
                  showSamesoulToast(context, '已定位至产生该文档的原对话');
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: SamesoulColors.brandBlueBg,
                    borderRadius: BorderRadius.circular(SamesoulRadius.sm),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.reply_rounded, size: 16, color: SamesoulColors.brandBlue),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${doc.originChatHint!} · 点击跳回原对话 ›',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: SamesoulColors.brand),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF6F8FC),
                borderRadius: BorderRadius.circular(SamesoulRadius.md),
              ),
              child: Text(doc.content, style: SamesoulText.body.copyWith(height: 1.6)),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SamesoulButton(
                    label: '基于此文档向${state.agentName}提问',
                    primary: true,
                    onTap: () {
                      Navigator.pop(ctx);
                      state.setTab(0);
                      state.sendChatMessage('请结合《${doc.title}》帮我提炼 3 条下一步重点');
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
    final q = state.docSearchQuery.trim().toLowerCase();
    final filtered = state.docs.where((d) {
      if (q.isEmpty) return true;
      return d.title.toLowerCase().contains(q) || d.content.toLowerCase().contains(q) || d.subtitle.toLowerCase().contains(q);
    }).toList();
    if (state.librarySortMode == 'name') {
      filtered.sort((a, b) => a.title.compareTo(b.title));
    } else if (state.librarySortMode == 'modified') {
      filtered.sort((a, b) => b.subtitle.compareTo(a.subtitle));
    }
    final aiDocs = filtered.where((d) => d.isAiGenerated).toList();
    final myDocs = filtered.where((d) => !d.isAiGenerated).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 26),
      children: [
        // 1:1 复刻截图 2：顶部白底大圆角胶囊分段切换「文件 | 影音内容」
        Container(
          height: 48,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFECEFF3), width: 1.2),
            boxShadow: const [
              BoxShadow(color: Color(0x06000000), blurRadius: 8, offset: Offset(0, 2)),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => state.setLibraryContentTab(0),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: state.libraryContentTab == 0 ? const Color(0xFFF2F3F5) : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '文件',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: state.libraryContentTab == 0 ? FontWeight.w700 : FontWeight.w500,
                        color: const Color(0xFF111111),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => state.setLibraryContentTab(1),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: state.libraryContentTab == 1 ? const Color(0xFFF2F3F5) : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '影音内容',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: state.libraryContentTab == 1 ? FontWeight.w700 : FontWeight.w500,
                        color: const Color(0xFF111111),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (state.libraryContentTab == 1) ...[
          // ==================== 1:1 复刻截图 2：「影音内容」三列紧凑圆角相册宫格 ====================
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: state.generatedMediaItems.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 2.5,
                mainAxisSpacing: 2.5,
                childAspectRatio: 1.0,
              ),
              itemBuilder: (context, idx) {
                final item = state.generatedMediaItems[idx];
                final isLastIncompleteRight = idx == state.generatedMediaItems.length - 1 &&
                    state.generatedMediaItems.length % 3 != 0;
                final isFirstOfLastRow = idx >= (state.generatedMediaItems.length - (state.generatedMediaItems.length % 3 == 0 ? 3 : state.generatedMediaItems.length % 3)) &&
                    idx % 3 == 0;
                return ClipRRect(
                  borderRadius: BorderRadius.only(
                    bottomLeft: isFirstOfLastRow ? const Radius.circular(20) : Radius.zero,
                    bottomRight: isLastIncompleteRight ? const Radius.circular(20) : Radius.zero,
                  ),
                  child: MediaGallerySquareTile(item: item),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SamesoulButton(
                  label: '🎨 去对话生成新图片',
                  primary: true,
                  onTap: () {
                    state.setTab(0);
                    state.sendChatMessage('生成个图片');
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SamesoulButton(
                  label: '🎬 去对话生成短视频',
                  onTap: () {
                    state.setTab(0);
                    state.sendChatMessage('生成个视频');
                  },
                ),
              ),
            ],
          ),
        ] else ...[
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: SamesoulColors.solidSurface,
                  borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                  border: Border.all(color: SamesoulColors.line),
                ),
                child: TextField(
                  onChanged: state.setDocSearch,
                  decoration: const InputDecoration(
                    icon: Icon(Icons.search_rounded, size: 18, color: SamesoulColors.mutedInk),
                    hintText: '搜索上传文档、纪要、调研报告...',
                    hintStyle: TextStyle(fontSize: 12.5, color: SamesoulColors.mutedInk),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SamesoulButton(
              label: '+ 上传',
              primary: true,
              onTap: onUploadDoc,
            ),
            const SizedBox(width: 6),
            // 1:1 复刻 Muse 截图 #11：资源库右上角 `•••` 视图切换、排序与系统文件菜单
            PopupMenuButton<String>(
              tooltip: '资源库视图与排序',
              offset: const Offset(0, 42),
              color: Colors.white,
              surfaceTintColor: Colors.white,
              elevation: 10,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              onSelected: (v) {
                switch (v) {
                  case 'grid':
                    state.setLibraryViewConfig(gridMode: true);
                  case 'list':
                    state.setLibraryViewConfig(gridMode: false);
                  case 'modified':
                    state.setLibraryViewConfig(sortMode: 'modified');
                  case 'opened':
                    state.setLibraryViewConfig(sortMode: 'opened');
                  case 'name':
                    state.setLibraryViewConfig(sortMode: 'name');
                  case 'sys_files':
                    state.setLibraryViewConfig(toggleSystemFiles: !state.showSystemMemoryFiles);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'grid',
                  child: Row(
                    children: [
                      const Icon(Icons.grid_view_rounded, size: 19),
                      const SizedBox(width: 10),
                      const Expanded(child: Text('以网格显示')),
                      if (state.libraryGridMode) const Icon(Icons.check_rounded, size: 18),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'list',
                  child: Row(
                    children: [
                      const Icon(Icons.format_list_bulleted_rounded, size: 19),
                      const SizedBox(width: 10),
                      const Expanded(child: Text('显示为列表')),
                      if (!state.libraryGridMode) const Icon(Icons.check_rounded, size: 18),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'modified',
                  child: Row(
                    children: [
                      const Icon(Icons.edit_outlined, size: 19),
                      const SizedBox(width: 10),
                      const Expanded(child: Text('按最近修改排序')),
                      if (state.librarySortMode == 'modified') const Icon(Icons.check_rounded, size: 18),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'opened',
                  child: Row(
                    children: [
                      const Icon(Icons.schedule_rounded, size: 19),
                      const SizedBox(width: 10),
                      const Expanded(child: Text('按上次打开时间排序')),
                      if (state.librarySortMode == 'opened') const Icon(Icons.check_rounded, size: 18),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'name',
                  child: Row(
                    children: [
                      const Icon(Icons.sort_by_alpha_rounded, size: 19),
                      const SizedBox(width: 10),
                      const Expanded(child: Text('按名称排序')),
                      if (state.librarySortMode == 'name') const Icon(Icons.check_rounded, size: 18),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'sys_files',
                  child: Row(
                    children: [
                      const Icon(Icons.folder_outlined, size: 19),
                      const SizedBox(width: 10),
                      Expanded(child: Text(state.showSystemMemoryFiles ? '隐藏系统文件' : '系统文件')),
                      if (state.showSystemMemoryFiles) const Icon(Icons.check_rounded, size: 18),
                    ],
                  ),
                ),
              ],
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: SamesoulColors.solidSurface,
                  shape: BoxShape.circle,
                  border: Border.all(color: SamesoulColors.line),
                ),
                child: const Icon(Icons.more_horiz_rounded, size: 20, color: SamesoulColors.ink),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (state.showSystemMemoryFiles) ...[
          const SamesoulSectionLabel('系统底层记忆文件（System Files）'),
          SamesoulGroupedList(
            children: [
              SamesoulRow(
                leading: _MdFileBadge(),
                title: 'MEMORY.md',
                subtitle: 'MD · 核心常驻记忆索引（每日凌晨 03:00 自动归并）',
                onTap: () => showSamesoulToast(context, '系统记忆文件：已挂载端侧加密保护'),
              ),
              SamesoulRow(
                leading: _MdFileBadge(),
                title: 'USER.md',
                subtitle: 'MD · 用户基础坐标、语言时区与边界偏好',
                onTap: () => showSamesoulToast(context, 'USER.md 与《我对你的了解》实时同源'),
              ),
              SamesoulRow(
                leading: _MdFileBadge(),
                title: 'RULES.md',
                subtitle: 'MD · Sentinel 门禁策略与 Dreaming 自进化规则集',
                onTap: () => showSamesoulToast(context, '共 ${state.rules.length} 条生效与观察规则'),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        const SamesoulSectionLabel('AI 为你产出的（点击可跳回原对话）'),
        if (aiDocs.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text('暂无匹配 AI 产出文档', style: SamesoulText.rowSubtitle),
          )
        else if (state.libraryGridMode)
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final d in aiDocs)
                SizedBox(
                  width: 170,
                  child: SamesoulCard(
                    onTap: () => _openDocReader(context, d),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _MdFileBadge(),
                        const SizedBox(height: 8),
                        Text(d.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: SamesoulText.rowTitle),
                        const SizedBox(height: 4),
                        Text(d.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: SamesoulText.rowSubtitle),
                      ],
                    ),
                  ),
                ),
            ],
          )
        else
          SamesoulGroupedList(
            children: [
              for (final d in aiDocs)
                SamesoulRow(
                  leading: const _MdFileBadge(),
                  title: d.title,
                  subtitle: d.subtitle,
                  trailing: const SamesoulBadge.blue('AI 产出'),
                  onTap: () => _openDocReader(context, d),
                ),
            ],
          ),
        const SizedBox(height: 16),
        const SamesoulSectionLabel('我上传的资料（原 2.0 知识库平滑合并）'),
        if (myDocs.isEmpty)
          const Text('暂无匹配上传资料', style: SamesoulText.rowSubtitle)
        else if (state.libraryGridMode)
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final d in myDocs)
                SizedBox(
                  width: 170,
                  child: SamesoulCard(
                    onTap: () => _openDocReader(context, d),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _MdFileBadge(),
                        const SizedBox(height: 8),
                        Text(d.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: SamesoulText.rowTitle),
                        const SizedBox(height: 4),
                        Text(d.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: SamesoulText.rowSubtitle),
                      ],
                    ),
                  ),
                ),
            ],
          )
        else
          SamesoulGroupedList(
            children: [
              for (final d in myDocs)
                SamesoulRow(
                  leading: const _MdFileBadge(),
                  title: d.title,
                  subtitle: d.subtitle,
                  trailing: const SamesoulBadge('上传'),
                  onTap: () => _openDocReader(context, d),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _MdFileBadge extends StatelessWidget {
  const _MdFileBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 38,
      decoration: BoxDecoration(
        color: const Color(0xFFE5E7EB),
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: const Text(
        'MD',
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Color(0xFF4B5563)),
      ),
    );
  }
}

class _GuideActionTile extends StatelessWidget {
  const _GuideActionTile({required this.icon, required this.title, required this.onTap});
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.76),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: SamesoulColors.ink),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: SamesoulColors.ink)),
            ),
            const Icon(Icons.chevron_right_rounded, size: 17, color: SamesoulColors.secondaryInk),
          ],
        ),
      ),
    );
  }
}

class _HealthMiniTile extends StatelessWidget {
  const _HealthMiniTile({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, size: 15, color: iconColor),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: SamesoulColors.ink)),
          Text(label, style: const TextStyle(fontSize: 10.5, color: SamesoulColors.mutedInk)),
        ],
      ),
    );
  }
}

/// 二级页：记忆文件夹详情（1:1 复刻 Today 截图 #27–#32：带彩色横条文档图标 + 右上角 `...` 卡片操作 + 排序方向箭头 ↓/↑ + 上传文件/新建文件夹菜单）
class MemoryFolderDetailScreen extends StatelessWidget {
  const MemoryFolderDetailScreen({super.key, required this.folderId});
  final String folderId;

  void _openAddNoteDialog(BuildContext context, SamesoulAppState state) {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('上传记忆条目或文件', style: SamesoulText.cardTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(hintText: '标题（例：tools · 酒店偏好）', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: contentCtrl,
              maxLines: 4,
              decoration: const InputDecoration(hintText: '正文内容...', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              state.addNoteToFolder(folderId, titleCtrl.text, contentCtrl.text);
              Navigator.pop(ctx);
              showSamesoulToast(context, '已添加至当前文件夹 · 亲密度 +2');
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  void _openNewFolderDialog(BuildContext context, SamesoulAppState state) {
    final nameCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新建记忆文件夹', style: SamesoulText.cardTitle),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(hintText: '文件夹名称（例：旅行与签证档案）', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              state.createMemoryFolder(nameCtrl.text, '自定义分类归档');
              Navigator.pop(ctx);
              showSamesoulToast(context, '已新建记忆文件夹');
            },
            child: const Text('创建'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final folder = state.memoryFolders.firstWhere(
      (f) => f.id == folderId,
      orElse: () => state.memoryFolders.first,
    );

    final sortedNotes = List<MemoryNoteCard>.from(folder.notes);
    final asc = state.sortAscending;
    switch (state.folderSortBy) {
      case 'name':
        sortedNotes.sort((a, b) => asc ? a.title.compareTo(b.title) : b.title.compareTo(a.title));
      case 'created':
        sortedNotes.sort((a, b) => asc ? a.createdOrder.compareTo(b.createdOrder) : b.createdOrder.compareTo(a.createdOrder));
      default:
        sortedNotes.sort((a, b) => asc ? a.updatedOrder.compareTo(b.updatedOrder) : b.updatedOrder.compareTo(a.updatedOrder));
    }

    PopupMenuItem<String> buildSortItem(String value, String label) {
      final selected = state.folderSortBy == value;
      return PopupMenuItem<String>(
        value: value,
        child: Row(
          children: [
            Icon(Icons.check_rounded, size: 17, color: selected ? SamesoulColors.ink : Colors.transparent),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w500))),
            if (selected)
              Icon(
                state.sortAscending ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                size: 16,
                color: SamesoulColors.ink,
              ),
          ],
        ),
      );
    }

    return SamesoulGradientScaffold(
      appBar: AppBar(
        title: Text(folder.name, style: SamesoulText.sectionHeader),
        actions: [
          // 排序菜单（1:1 复刻截图 125040：排序方式标题 + 名称 / 更新日期 / 创建日期 + 升降序箭头）
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort_rounded),
            tooltip: '排序方式',
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            onSelected: state.setFolderSort,
            itemBuilder: (_) => [
              const PopupMenuItem<String>(
                enabled: false,
                height: 30,
                child: Text('排序方式', style: TextStyle(fontSize: 12, color: SamesoulColors.mutedInk, fontWeight: FontWeight.w600)),
              ),
              buildSortItem('name', '名称'),
              buildSortItem('updated', '更新日期'),
              buildSortItem('created', '创建日期'),
            ],
          ),
          // 更多操作菜单（1:1 复刻截图 125029：上传文件 / 新建文件夹）
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz_rounded),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            onSelected: (v) {
              if (v == 'upload') {
                _openAddNoteDialog(context, state);
              } else {
                _openNewFolderDialog(context, state);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'upload',
                child: Row(
                  children: [
                    Icon(Icons.cloud_upload_outlined, size: 19),
                    SizedBox(width: 10),
                    Text('上传文件'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'new_folder',
                child: Row(
                  children: [
                    Icon(Icons.create_new_folder_outlined, size: 19),
                    SizedBox(width: 10),
                    Text('新建文件夹'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: sortedNotes.isEmpty
          ? Center(
              child: SamesoulButton(
                label: '+ 上传第一份记忆文档',
                primary: true,
                onTap: () => _openAddNoteDialog(context, state),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(18),
              itemCount: sortedNotes.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.85,
              ),
              itemBuilder: (context, idx) {
                final note = sortedNotes[idx];
                return GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MemoryNoteEditorScreen(folderId: folder.id, note: note),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: SamesoulColors.solidSurface.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(SamesoulRadius.md + 2),
                      border: Border.all(color: Colors.white, width: 1.2),
                      boxShadow: SamesoulShadow.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 复刻 Today 截图 #27 白色折角带蓝色横线的精致文档小图标
                            Container(
                              width: 30,
                              height: 36,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: SamesoulColors.line),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                children: [
                                  Container(height: 2.2, color: SamesoulColors.brandBlue),
                                  Container(height: 2.2, color: SamesoulColors.brandBlue),
                                  Container(height: 2.2, color: SamesoulColors.brandBlue.withValues(alpha: 0.6)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    note.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    note.updatedLabel,
                                    maxLines: 2,
                                    style: const TextStyle(fontSize: 10.5, color: SamesoulColors.mutedInk),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 110),
                              icon: const Icon(Icons.more_horiz_rounded, size: 17, color: SamesoulColors.mutedInk),
                              onSelected: (act) {
                                if (act == 'edit') {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => MemoryNoteEditorScreen(folderId: folder.id, note: note),
                                    ),
                                  );
                                } else if (act == 'forget') {
                                  state.deleteMemoryNote(folder.id, note.id);
                                  showSamesoulToast(context, '已从记忆库遗忘并删除「${note.title}」');
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'edit', child: Text('共编校准')),
                                PopupMenuItem(
                                  value: 'forget',
                                  child: Text('遗忘删除', style: TextStyle(color: SamesoulColors.danger)),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Divider(height: 1),
                        ),
                        Expanded(
                          child: Text(
                            note.content,
                            maxLines: 5,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, height: 1.45, color: SamesoulColors.secondaryInk),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// 记忆卡片共编阅读器（支持溯源跳回、人机共编与一键遗忘）
class MemoryNoteEditorScreen extends StatefulWidget {
  const MemoryNoteEditorScreen({super.key, required this.folderId, required this.note});
  final String folderId;
  final MemoryNoteCard note;

  @override
  State<MemoryNoteEditorScreen> createState() => _MemoryNoteEditorScreenState();
}

class _MemoryNoteEditorScreenState extends State<MemoryNoteEditorScreen> {
  bool _editing = false;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _bodyCtrl;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.note.title);
    _bodyCtrl = TextEditingController(text: widget.note.content);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    return SamesoulGradientScaffold(
      appBar: AppBar(
        title: Text(widget.note.title, style: SamesoulText.cardTitle),
        actions: [
          TextButton(
            onPressed: () {
              if (_editing) {
                state.updateMemoryNote(widget.folderId, widget.note.id, _titleCtrl.text, _bodyCtrl.text);
                showSamesoulToast(context, '记忆卡片已更新，下一轮推理实时生效');
              }
              setState(() => _editing = !_editing);
            },
            child: Text(_editing ? '保存' : '共编校准', style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (widget.note.originHint != null) ...[
            SamesoulCard(
              color: SamesoulColors.brandBlueBg,
              child: Row(
                children: [
                  const Icon(Icons.link_rounded, size: 18, color: SamesoulColors.brandBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '原始出处：${widget.note.originHint}',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: SamesoulColors.brand),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          SamesoulCard(
            color: SamesoulColors.solidSurface,
            child: _editing
                ? Column(
                    children: [
                      TextField(
                        controller: _titleCtrl,
                        style: SamesoulText.cardTitle,
                        decoration: const InputDecoration(labelText: '标题'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _bodyCtrl,
                        maxLines: 12,
                        style: SamesoulText.body,
                        decoration: const InputDecoration(border: InputBorder.none),
                      ),
                    ],
                  )
                : SelectableText(widget.note.content, style: SamesoulText.body.copyWith(height: 1.65)),
          ),
        ],
      ),
    );
  }
}

/// 独立二级页：随身声纹记录工作台（供外部路由快捷跳转兼容）
class AmbientRecordingsScreen extends StatelessWidget {
  const AmbientRecordingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    return SamesoulGradientScaffold(
      appBar: AppBar(title: const Text('随身声纹记录（只记我说的）', style: SamesoulText.cardTitle)),
      body: _AmbientRecordingSubView(state: state),
    );
  }
}

/// 二级页：点击「记忆 → 全部 → 健康」进入的《健康记忆详情页》（支持 Health Connect 同步开关、4 项生理指标、先问再记身体洞察与手动记录）
class HealthMemoryDetailScreen extends StatelessWidget {
  const HealthMemoryDetailScreen({super.key});

  void _openAddHealthNoteDialog(BuildContext context, SamesoulAppState state) {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('记录今日身体感受', style: SamesoulText.cardTitle),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '例：今天下午有点颈椎发紧，晚上打算 10 点半前入睡...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              state.addHealthManualNote(ctrl.text.trim().isEmpty ? '傍晚散步 30 分钟，精力恢复不错' : ctrl.text);
              Navigator.pop(ctx);
              showSamesoulToast(context, '已写入健康记忆（仅健康管家可见） · 亲密度 +5');
            },
            child: const Text('保存记录'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final connected = state.healthDataConnected;

    return SamesoulGradientScaffold(
      maxWidth: 640,
      appBar: AppBar(
        title: const Text('健康', style: SamesoulText.sectionHeader),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: GestureDetector(
              onTap: () => _openAddHealthNoteDialog(context, state),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF181B20),
                  borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                ),
                child: const Text(
                  '+ 记录身体感受',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
        children: [
          // 1. Health Connect / 穿戴设备同步总控卡
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white),
              boxShadow: SamesoulShadow.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF05A5A),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 21),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            connected ? '已同步智能手表与 Health Connect' : '尚未连接健康数据源（0 条数据）',
                            style: SamesoulText.cardTitle,
                          ),
                          const SizedBox(height: 2),
                          const Text('🔒 隐私隔离：仅本人与「健康管家」可读取原始趋势', style: SamesoulText.rowSubtitle),
                        ],
                      ),
                    ),
                    SamesoulSwitch(
                      value: connected,
                      onChanged: (v) {
                        state.setHealthDataConnected(v);
                        showSamesoulToast(context, v ? '已连接同步健康生理指标' : '已切换为未连接空状态预览');
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AppConnectorsScreen()),
                      ),
                      icon: const Icon(Icons.link_rounded, size: 16),
                      label: const Text('管理连接应用 ›', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        state.setMallCategory('智能穿戴');
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const HardwareMallScreen()),
                        );
                      },
                      icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                      label: const Text('选购 Ring Air 智能戒指 ›', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. 四宫格指标详卡
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.45,
            children: [
              _HealthDetailMetricCard(
                icon: Icons.nightlight_round,
                iconColor: const Color(0xFF2584E8),
                title: '睡眠时长',
                value: connected ? '5 小时 40 分' : '-- 小时 -- 分钟',
                note: connected ? '深睡 1小时18分 · 较均值少 50m' : '连接 Health Connect 后显示',
              ),
              _HealthDetailMetricCard(
                icon: Icons.favorite_rounded,
                iconColor: const Color(0xFFF97316),
                title: '静息心率',
                value: connected ? '68 次/分' : '-- 次/分',
                note: connected ? '近 7 日均值 67 次/分 · 平稳' : '连接手表或智能戒指后显示',
              ),
              _HealthDetailMetricCard(
                icon: Icons.favorite_rounded,
                iconColor: const Color(0xFFF59E0B),
                title: '心率变异性 (HRV)',
                value: connected ? '42 毫秒' : '-- 毫秒',
                note: connected ? '恢复指数偏紧 · 建议早点休息' : '全天候评估压力与精力恢复',
              ),
              _HealthDetailMetricCard(
                icon: Icons.directions_walk_rounded,
                iconColor: const Color(0xFF22C55E),
                title: '今日步数',
                value: connected ? '6,840 步' : '-- 步',
                note: connected ? '消耗 245 千卡 · 距目标差 1,160 步' : '开启手机或手表计步授权',
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 3. 健康洞察（先问再记）
          const SamesoulSectionLabel('健康洞察 · 先问再记（防幻觉求证）'),
          const SizedBox(height: 6),
          SamesoulCard(
            color: Colors.white.withValues(alpha: 0.92),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.bodyHypothesisConfirmed
                      ? '✓ ${state.bodyHypothesisResult}'
                      : '连续 5 天睡眠不足 6 小时、HRV 偏紧 (42ms)，是因为近期冲刺换工作阶段性熬夜吗？',
                  style: SamesoulText.cardTitle,
                ),
                const SizedBox(height: 6),
                const Text('确认后才会写入你的长期身体档案，并联动调整晚间简报提醒时间。', style: SamesoulText.rowSubtitle),
                if (!state.bodyHypothesisConfirmed) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SamesoulButton(
                          label: '是的，阶段性忙',
                          primary: true,
                          onTap: () {
                            state.confirmBodyHypothesis('已确认：冲刺面试阶段性晚睡（晚间简报 22:20 轻柔提醒）');
                            showSamesoulToast(context, '已写入健康洞察 · 亲密度 +2');
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SamesoulButton(
                          label: '平时习惯如此',
                          onTap: () {
                            state.confirmBodyHypothesis('已确认：日常作息偏晚，不频繁打扰');
                            showSamesoulToast(context, '已记录作息习惯 · 亲密度 +2');
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 4. 身体感受与手动记录时间线
          const SamesoulSectionLabel('身体状态记录'),
          const SizedBox(height: 6),
          SamesoulGroupedList(
            children: [
              for (final note in state.healthManualNotes)
                SamesoulRow(
                  leading: const Icon(Icons.healing_outlined, color: SamesoulColors.memoryGreen, size: 20),
                  title: note,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HealthDetailMetricCard extends StatelessWidget {
  const _HealthDetailMetricCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.note,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white),
        boxShadow: SamesoulShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: iconColor),
              const SizedBox(width: 6),
              Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: SamesoulColors.secondaryInk)),
            ],
          ),
          const Spacer(),
          Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: SamesoulColors.ink)),
          const SizedBox(height: 3),
          Text(
            note,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: SamesoulColors.mutedInk),
          ),
        ],
      ),
    );
  }
}
