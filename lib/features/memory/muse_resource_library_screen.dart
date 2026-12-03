import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';
import '../chat/media_generation_widgets.dart';
import '../chat/muse_feed_and_drawer.dart';

/// 1:1 复刻截图 1–4 的四几何簇「资源库」图标（左上圆 · 右上三角 · 左下圆角方 · 右下菱形）
class MuseLibraryShapesIcon extends StatelessWidget {
  const MuseLibraryShapesIcon({
    super.key,
    required this.filled,
    this.size = 22,
    this.color = const Color(0xFF111111),
  });

  final bool filled;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _LibraryShapesPainter(filled: filled, color: color),
    );
  }
}

class _LibraryShapesPainter extends CustomPainter {
  const _LibraryShapesPainter({required this.filled, required this.color});
  final bool filled;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    // 1:1 复刻截图 095409 / 095502 四象限顺序：左上菱形 · 右上三角 · 左下正圆 · 右下正方形
    // 1. 左上：旋转菱形
    canvas.save();
    canvas.translate(w * 0.27, h * 0.27);
    canvas.rotate(math.pi / 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w * 0.26, height: h * 0.26),
        Radius.circular(w * 0.05),
      ),
      paint,
    );
    canvas.restore();

    // 2. 右上：正三角
    final tri = Path()
      ..moveTo(w * 0.73, h * 0.10)
      ..lineTo(w * 0.91, h * 0.43)
      ..lineTo(w * 0.55, h * 0.43)
      ..close();
    canvas.drawPath(tri, paint);

    // 3. 左下：正圆
    canvas.drawCircle(Offset(w * 0.27, h * 0.73), w * 0.17, paint);

    // 4. 右下：圆角正方形
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.73, h * 0.73), width: w * 0.33, height: h * 0.33),
        Radius.circular(w * 0.07),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _LibraryShapesPainter oldDelegate) =>
      oldDelegate.filled != filled || oldDelegate.color != color;
}

/// 1:1 复刻截图 3 的折角浅灰文档图标（内含 MD / PDF / CSV / TXT 微缩字标）
class MuseFoldedFileIcon extends StatelessWidget {
  const MuseFoldedFileIcon({super.key, required this.ext, this.scale = 1.0});
  final String ext;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final label = ext.trim().isEmpty
        ? 'MD'
        : (ext.trim().length > 4 ? ext.trim().substring(0, 4).toUpperCase() : ext.trim().toUpperCase());
    return SizedBox(
      width: 36 * scale,
      height: 42 * scale,
      child: CustomPaint(
        painter: _FoldedDocPainter(),
        child: Align(
          alignment: const Alignment(0, 0.42),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 9.2 * scale,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
              color: const Color(0xFF7B818C),
            ),
          ),
        ),
      ),
    );
  }
}

class _FoldedDocPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fold = w * 0.28;
    final r = w * 0.16;

    final body = Path()
      ..moveTo(r, 0)
      ..lineTo(w - fold, 0)
      ..lineTo(w, fold)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();

    canvas.drawPath(
      body,
      Paint()
        ..color = const Color(0xFFECEEF1)
        ..isAntiAlias = true,
    );

    final ear = Path()
      ..moveTo(w - fold, 0)
      ..lineTo(w - fold, fold - 2)
      ..quadraticBezierTo(w - fold, fold, w - fold + 2, fold)
      ..lineTo(w, fold)
      ..close();

    canvas.drawPath(
      ear,
      Paint()
        ..color = const Color(0xFFD5D9E0)
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 统一跳转辅助：在「主聊天 / 动态 / 点子 / 目标 / 资源库」五大核心视图间丝滑切换
void navigateMuseWorkspaceTab(BuildContext context, SamesoulAppState state, String tabKey) {
  if (tabKey == 'chat') {
    Navigator.of(context).popUntil((route) => route.isFirst);
    state.setTab(0);
    return;
  }

  final Widget page = switch (tabKey) {
    'feed' => const MuseFeedScreen(),
    'ideas' => const MuseIdeasFullScreen(),
    'goals' => const MuseGoalsFullScreen(),
    'library' => const MuseResourceLibraryScreen(),
    _ => const MuseResourceLibraryScreen(),
  };

  final route = PageRouteBuilder<void>(
    pageBuilder: (_, _, _) => page,
    transitionDuration: const Duration(milliseconds: 160),
    reverseTransitionDuration: const Duration(milliseconds: 140),
    transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
  );

  if (Navigator.of(context).canPop()) {
    Navigator.of(context).pushReplacement(route);
  } else {
    Navigator.of(context).push(route);
  }
}

/// 1:1 复刻截图 2 & 3 底部极简 5 图标导航栏（顺序与左侧抽屉拖拽排序实时同步）
class MuseWorkspaceBottomBar extends StatelessWidget {
  const MuseWorkspaceBottomBar({super.key, required this.activeKey});
  final String activeKey; // 'chat' | 'feed' | 'ideas' | 'goals' | 'library'

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final order = state.drawerTabOrder;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFF1F3F5), width: 0.8)),
      ),
      padding: const EdgeInsets.only(top: 10, bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (final key in order)
            _BottomIconCell(
              tabKey: key,
              selected: key == activeKey,
              onTap: () {
                if (key == activeKey) return;
                navigateMuseWorkspaceTab(context, state, key);
              },
            ),
        ],
      ),
    );
  }
}

class _BottomIconCell extends StatelessWidget {
  const _BottomIconCell({
    required this.tabKey,
    required this.selected,
    required this.onTap,
  });

  final String tabKey;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? const Color(0xFF111111) : const Color(0xFF8E939D);
    Widget iconWidget;
    switch (tabKey) {
      case 'chat':
        iconWidget = Icon(
          selected ? Icons.chat_bubble_rounded : Icons.chat_bubble_outline_rounded,
          size: 24,
          color: color,
        );
      case 'feed':
        iconWidget = Icon(
          selected ? Icons.newspaper_rounded : Icons.newspaper_outlined,
          size: 24,
          color: color,
        );
      case 'ideas':
        iconWidget = Icon(
          selected ? Icons.lightbulb_rounded : Icons.lightbulb_outline_rounded,
          size: 24,
          color: color,
        );
      case 'goals':
        iconWidget = Icon(
          selected ? Icons.check_box_rounded : Icons.check_box_outlined,
          size: 24,
          color: color,
        );
      default:
        iconWidget = MuseLibraryShapesIcon(filled: selected, size: 23, color: color);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        child: iconWidget,
      ),
    );
  }
}

/// 1:1 像素级复刻截图 2 & 3：独立《资源库》（文件 | 影音内容 + 右上角 `•••` 弹出「📁 系统文件」+ 底部 5 图标栏）
class MuseResourceLibraryScreen extends StatefulWidget {
  const MuseResourceLibraryScreen({super.key, this.initialTab});
  final int? initialTab; // 0: 文件, 1: 影音内容

  @override
  State<MuseResourceLibraryScreen> createState() => _MuseResourceLibraryScreenState();
}

class _MuseResourceLibraryScreenState extends State<MuseResourceLibraryScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    if (widget.initialTab != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        SamesoulScope.of(context).setLibraryContentTab(widget.initialTab!);
      });
    }
  }

  String _extractExt(DocItem doc) {
    final cleanSub = doc.subtitle.trim();
    if (cleanSub.length <= 5 && RegExp(r'^[A-Za-z0-9]+$').hasMatch(cleanSub)) {
      return cleanSub.toUpperCase();
    }
    if (doc.title.contains('.')) {
      return doc.title.split('.').last.toUpperCase();
    }
    return 'MD';
  }

  String _cleanTitle(String raw) => raw.replaceAll(RegExp(r'^[📄📎]\s*'), '').trim();

  void _openImportDocDialog(BuildContext context, SamesoulAppState state) {
    final nameCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('新建 / 导入文件至资源库', style: SamesoulText.cardTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                hintText: '文件名（如 weekly-review-notes.md）',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bodyCtrl,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: '输入或粘贴 Markdown / 文本内容...',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim().isEmpty ? 'untitled-note.md' : nameCtrl.text.trim();
              final body = bodyCtrl.text.trim().isEmpty ? '# $name\n\n已导入资源库，可在主聊天随时引用问答。' : bodyCtrl.text.trim();
              state.addUploadedDoc(name, body);
              state.setLibraryContentTab(0);
              Navigator.pop(ctx);
              showSamesoulToast(context, '✓ 已添加至「资源库 · 文件」');
            },
            child: const Text('保存文件'),
          ),
        ],
      ),
    );
  }

  void _openRenameDialog(BuildContext context, SamesoulAppState state, DocItem doc) {
    final ctrl = TextEditingController(text: _cleanTitle(doc.title));
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('重命名文件', style: SamesoulText.cardTitle),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              state.renameDoc(doc.id, ctrl.text);
              Navigator.pop(ctx);
              showSamesoulToast(context, '✓ 文件名已更新');
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final isMediaTab = state.libraryContentTab == 1;

    final docs = List<DocItem>.from(state.docs);
    if (state.librarySortMode == 'name') {
      docs.sort((a, b) => _cleanTitle(a.title).compareTo(_cleanTitle(b.title)));
    } else if (state.librarySortMode == 'opened') {
      docs.sort((a, b) => b.id.compareTo(a.id));
    }

    return Scaffold(
      key: _scaffoldKey,
      drawer: const SamesoulMuseDrawer(currentRouteKey: 'library'),
      backgroundColor: Colors.white,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SafeArea(
            child: Column(
              children: [
                // ==================== 1. 顶部栏（左 `=` 抽屉 · 中悬浮小同头像 · 右 `•••` 弹出「📁 系统文件」） ====================
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      MuseCircleMenuButton(
                        onTap: () => _scaffoldKey.currentState?.openDrawer(),
                      ),
                      const MuseFloatingAvatarBadge(),
                      PopupMenuButton<String>(
                        tooltip: '更多操作',
                        offset: const Offset(0, 48),
                        color: Colors.white,
                        surfaceTintColor: Colors.white,
                        elevation: 8,
                        shadowColor: const Color(0x26000000),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: const BorderSide(color: Color(0xFFECEEF2)),
                        ),
                        onSelected: (val) {
                          switch (val) {
                            case 'system_files':
                              Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const MuseSystemFilesScreen()),
                              );
                            case 'import_doc':
                              _openImportDocDialog(context, state);
                            case 'grid':
                              state.setLibraryViewConfig(gridMode: true);
                            case 'list':
                              state.setLibraryViewConfig(gridMode: false);
                            case 'sort_modified':
                              state.setLibraryViewConfig(sortMode: 'modified');
                            case 'sort_opened':
                              state.setLibraryViewConfig(sortMode: 'opened');
                            case 'sort_name':
                              state.setLibraryViewConfig(sortMode: 'name');
                          }
                        },
                        itemBuilder: (_) => isMediaTab
                            // 1:1 复刻截图 2：在「影音内容」下点 `•••` 仅弹出纯净白底圆角胶囊「📁 系统文件」
                            ? [
                                const PopupMenuItem<String>(
                                  value: 'system_files',
                                  height: 46,
                                  padding: EdgeInsets.symmetric(horizontal: 18),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.folder_outlined, size: 21, color: Color(0xFF111111)),
                                      SizedBox(width: 12),
                                      Text(
                                        '系统文件',
                                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: Color(0xFF111111)),
                                      ),
                                    ],
                                  ),
                                ),
                              ]
                            : [
                                PopupMenuItem<String>(
                                  value: 'grid',
                                  child: Row(
                                    children: [
                                      const Icon(Icons.grid_view_rounded, size: 19, color: Color(0xFF111111)),
                                      const SizedBox(width: 10),
                                      const Expanded(child: Text('以网格显示')),
                                      if (state.libraryGridMode) const Icon(Icons.check_rounded, size: 18),
                                    ],
                                  ),
                                ),
                                PopupMenuItem<String>(
                                  value: 'list',
                                  child: Row(
                                    children: [
                                      const Icon(Icons.format_list_bulleted_rounded, size: 19, color: Color(0xFF111111)),
                                      const SizedBox(width: 10),
                                      const Expanded(child: Text('显示为列表')),
                                      if (!state.libraryGridMode) const Icon(Icons.check_rounded, size: 18),
                                    ],
                                  ),
                                ),
                                const PopupMenuDivider(),
                                PopupMenuItem<String>(
                                  value: 'sort_modified',
                                  child: Row(
                                    children: [
                                      const Icon(Icons.edit_outlined, size: 19, color: Color(0xFF111111)),
                                      const SizedBox(width: 10),
                                      const Expanded(child: Text('按最近修改排序')),
                                      if (state.librarySortMode == 'modified') const Icon(Icons.check_rounded, size: 18),
                                    ],
                                  ),
                                ),
                                PopupMenuItem<String>(
                                  value: 'sort_name',
                                  child: Row(
                                    children: [
                                      const Icon(Icons.sort_by_alpha_rounded, size: 19, color: Color(0xFF111111)),
                                      const SizedBox(width: 10),
                                      const Expanded(child: Text('按名称排序')),
                                      if (state.librarySortMode == 'name') const Icon(Icons.check_rounded, size: 18),
                                    ],
                                  ),
                                ),
                                const PopupMenuDivider(),
                                const PopupMenuItem<String>(
                                  value: 'import_doc',
                                  child: Row(
                                    children: [
                                      Icon(Icons.note_add_outlined, size: 19, color: Color(0xFF111111)),
                                      SizedBox(width: 10),
                                      Text('新建 / 导入文件'),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem<String>(
                                  value: 'system_files',
                                  child: Row(
                                    children: [
                                      Icon(Icons.folder_outlined, size: 19, color: Color(0xFF111111)),
                                      SizedBox(width: 10),
                                      Text('系统文件'),
                                    ],
                                  ),
                                ),
                              ],
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFFE5E7EB)),
                            boxShadow: SamesoulShadow.card,
                          ),
                          alignment: Alignment.center,
                          child: const Icon(Icons.more_horiz_rounded, size: 21, color: Color(0xFF111111)),
                        ),
                      ),
                    ],
                  ),
                ),

                // ==================== 2. 胶囊分段切换栏「文件 | 影音内容」（1:1 复刻截图 2 & 3） ====================
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: Container(
                    height: 50,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFE7E9ED), width: 1.1),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => state.setLibraryContentTab(0),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: !isMediaTab ? const Color(0xFFF1F2F4) : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '文件',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: !isMediaTab ? FontWeight.w700 : FontWeight.w500,
                                  color: const Color(0xFF111111),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => state.setLibraryContentTab(1),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isMediaTab ? const Color(0xFFF1F2F4) : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '影音内容',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: isMediaTab ? FontWeight.w700 : FontWeight.w500,
                                  color: const Color(0xFF111111),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ==================== 3. 主内容区 ====================
                Expanded(
                  child: isMediaTab
                      ? _buildMediaGalleryView(context, state)
                      : _buildFilesView(context, state, docs),
                ),

                // ==================== 4. 底部极简 5 图标工作区导航栏 ====================
                const MuseWorkspaceBottomBar(activeKey: 'library'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMediaGalleryView(BuildContext context, SamesoulAppState state) {
    final items = state.generatedMediaItems;
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.photo_library_outlined, size: 48, color: Color(0xFF9CA3AF)),
            const SizedBox(height: 10),
            const Text('暂无影音内容', style: TextStyle(fontSize: 15, color: Color(0xFF6B7280))),
            const SizedBox(height: 14),
            SamesoulButton(
              label: '去主聊天生成图片或视频',
              primary: true,
              onTap: () {
                navigateMuseWorkspaceTab(context, state, 'chat');
                state.sendChatMessage('生成个图片');
              },
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 2.5,
              mainAxisSpacing: 2.5,
              childAspectRatio: 1.0,
            ),
            itemBuilder: (context, idx) {
              final item = items[idx];
              final rem = items.length % 3;
              final lastRowStart = items.length - (rem == 0 ? 3 : rem);
              final isBottomLeft = idx == lastRowStart;
              final isBottomRightIncomplete = rem != 0 && idx == items.length - 1;

              return GestureDetector(
                onLongPress: () {
                  showModalBottomSheet<void>(
                    context: context,
                    backgroundColor: Colors.white,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                    ),
                    builder: (ctx) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            leading: const Icon(Icons.fullscreen_rounded),
                            title: const Text('全屏查看 / 播放'),
                            onTap: () {
                              Navigator.pop(ctx);
                              showGeneratedMediaLightbox(context, item);
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.chat_bubble_outline_rounded),
                            title: Text('发送到主聊天让${state.agentName}继续改'),
                            onTap: () {
                              Navigator.pop(ctx);
                              navigateMuseWorkspaceTab(context, state, 'chat');
                              state.prepareQuoteChatDraft(
                                emoji: item.isVideo ? '🎬' : '🎨',
                                displayTitle: item.title,
                                fullContext: item.prompt,
                                draftPrompt: '',
                              );
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.delete_outline_rounded, color: SamesoulColors.danger),
                            title: const Text('从影音内容中删除', style: TextStyle(color: SamesoulColors.danger)),
                            onTap: () {
                              Navigator.pop(ctx);
                              state.deleteGeneratedMedia(item.id);
                              showSamesoulToast(context, '已删除该影音内容');
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.only(
                    bottomLeft: isBottomLeft ? const Radius.circular(20) : Radius.zero,
                    bottomRight: isBottomRightIncomplete ? const Radius.circular(20) : Radius.zero,
                  ),
                  child: MediaGallerySquareTile(item: item),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFilesView(BuildContext context, SamesoulAppState state, List<DocItem> docs) {
    if (docs.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MuseFoldedFileIcon(ext: 'MD', scale: 1.3),
            const SizedBox(height: 12),
            const Text('暂无文件', style: TextStyle(fontSize: 15.5, color: Color(0xFF6B7280))),
            const SizedBox(height: 14),
            SamesoulButton(
              label: '+ 新建 / 导入文件',
              primary: true,
              onTap: () => _openImportDocDialog(context, state),
            ),
          ],
        ),
      );
    }

    if (state.libraryGridMode) {
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        itemCount: docs.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.25,
        ),
        itemBuilder: (context, idx) {
          final doc = docs[idx];
          final ext = _extractExt(doc);
          final title = _cleanTitle(doc.title);
          return GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MuseDocumentReaderScreen(
                  title: title,
                  ext: ext,
                  initialContent: doc.content,
                  originHint: doc.originChatHint,
                  onSave: (updated) => state.updateDocContent(doc.id, updated),
                  onAskInChat: () {
                    navigateMuseWorkspaceTab(context, state, 'chat');
                    state.sendChatMessage('请结合《$title》帮我提炼 3 条下一步重点');
                  },
                ),
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FB),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFECEEF2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MuseFoldedFileIcon(ext: ext),
                  const Spacer(),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF111111)),
                  ),
                  const SizedBox(height: 2),
                  Text(ext, style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF))),
                ],
              ),
            ),
          );
        },
      );
    }

    // 1:1 复刻截图 3：纯白极简文件列表（左折角 MD 图标 + 中文件名与大写类型 + 右 `⋮` 操作菜单）
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 12, 28),
      itemCount: docs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, idx) {
        final doc = docs[idx];
        final ext = _extractExt(doc);
        final title = _cleanTitle(doc.title);

        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => MuseDocumentReaderScreen(
                title: title,
                ext: ext,
                initialContent: doc.content,
                originHint: doc.originChatHint,
                onSave: (updated) => state.updateDocContent(doc.id, updated),
                onAskInChat: () {
                  navigateMuseWorkspaceTab(context, state, 'chat');
                  state.sendChatMessage('请结合《$title》帮我提炼 3 条下一步重点');
                },
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                MuseFoldedFileIcon(ext: ext),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF111111),
                          letterSpacing: -0.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        ext,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF9CA3AF),
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert_rounded, size: 20, color: Color(0xFF9CA3AF)),
                  color: Colors.white,
                  surfaceTintColor: Colors.white,
                  elevation: 8,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  onSelected: (action) {
                    switch (action) {
                      case 'open':
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MuseDocumentReaderScreen(
                              title: title,
                              ext: ext,
                              initialContent: doc.content,
                              originHint: doc.originChatHint,
                              onSave: (updated) => state.updateDocContent(doc.id, updated),
                              onAskInChat: () {
                                navigateMuseWorkspaceTab(context, state, 'chat');
                                state.sendChatMessage('请结合《$title》帮我提炼 3 条下一步重点');
                              },
                            ),
                          ),
                        );
                      case 'ask_chat':
                        navigateMuseWorkspaceTab(context, state, 'chat');
                        state.prepareQuoteChatDraft(
                          emoji: '📄',
                          displayTitle: title,
                          fullContext: doc.content,
                          draftPrompt: '帮我提炼这份文件的关键结论与下一步行动',
                        );
                      case 'rename':
                        _openRenameDialog(context, state, doc);
                      case 'copy':
                        Clipboard.setData(ClipboardData(text: doc.content));
                        showSamesoulToast(context, '✓ 已复制全文内容');
                      case 'delete':
                        state.deleteDoc(doc.id);
                        showSamesoulToast(context, '已从资源库删除《$title》');
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'open',
                      child: Row(
                        children: [
                          Icon(Icons.visibility_outlined, size: 19),
                          SizedBox(width: 10),
                          Text('查看 / 编辑全文'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'ask_chat',
                      child: Row(
                        children: [
                          const Icon(Icons.chat_bubble_outline_rounded, size: 19),
                          const SizedBox(width: 10),
                          Text('发到主聊天让${state.agentName}分析'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'rename',
                      child: Row(
                        children: [
                          Icon(Icons.drive_file_rename_outline_rounded, size: 19),
                          SizedBox(width: 10),
                          Text('重命名'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'copy',
                      child: Row(
                        children: [
                          Icon(Icons.copy_rounded, size: 19),
                          SizedBox(width: 10),
                          Text('复制内容'),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline_rounded, size: 19, color: SamesoulColors.danger),
                          SizedBox(width: 10),
                          Text('删除', style: TextStyle(color: SamesoulColors.danger)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 点击资源库右上角 `•••` → `📁 系统文件` 进入的底层工作区文件浏览页（支持实时查看与编辑 MEMORY.md / USER.md / RULES.md 等）
class MuseSystemFilesScreen extends StatelessWidget {
  const MuseSystemFilesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final entries = state.systemMemoryFiles.entries.toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFFE5E7EB)),
                          ),
                          child: const Icon(Icons.arrow_back_ios_new_rounded, size: 17, color: Color(0xFF111111)),
                        ),
                      ),
                      const Text(
                        '系统文件',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
                      ),
                      const SizedBox(width: 40),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Text(
                    '以下为 ${state.agentName} 工作区的核心记忆与规则文件，点开可直接阅读或手动校准保存。',
                    style: const TextStyle(fontSize: 13.5, color: Color(0xFF6B7280), height: 1.45),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, color: Color(0xFFF1F3F5)),
                    itemBuilder: (context, idx) {
                      final entry = entries[idx];
                      return InkWell(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MuseDocumentReaderScreen(
                              title: entry.key,
                              ext: 'MD',
                              initialContent: entry.value,
                              originHint: '系统底层工作区文件 · 修改后下一轮对话即时生效',
                              onSave: (updated) => state.updateSystemMemoryFile(entry.key, updated),
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          child: Row(
                            children: [
                              const MuseFoldedFileIcon(ext: 'MD'),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.key,
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF111111)),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      entry.value.split('\n').firstWhere(
                                            (l) => l.trim().isNotEmpty && !l.startsWith('#'),
                                            orElse: () => 'MD · 系统核心文件',
                                          ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded, color: Color(0xFF9CA3AF)),
                            ],
                          ),
                        ),
                      );
                    },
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

/// 全屏纯净文档阅读与实时 Markdown 编辑器
class MuseDocumentReaderScreen extends StatefulWidget {
  const MuseDocumentReaderScreen({
    super.key,
    required this.title,
    required this.ext,
    required this.initialContent,
    required this.onSave,
    this.originHint,
    this.onAskInChat,
  });

  final String title;
  final String ext;
  final String initialContent;
  final ValueChanged<String> onSave;
  final String? originHint;
  final VoidCallback? onAskInChat;

  @override
  State<MuseDocumentReaderScreen> createState() => _MuseDocumentReaderScreenState();
}

class _MuseDocumentReaderScreenState extends State<MuseDocumentReaderScreen> {
  late final TextEditingController _ctrl;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialContent);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFFE5E7EB)),
                          ),
                          child: const Icon(Icons.arrow_back_ios_new_rounded, size: 17, color: Color(0xFF111111)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
                            ),
                            Text(widget.ext, style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF))),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          if (_editing) {
                            widget.onSave(_ctrl.text);
                            showSamesoulToast(context, '✓ 已保存修改');
                          }
                          setState(() => _editing = !_editing);
                        },
                        child: Text(
                          _editing ? '完成保存' : '编辑',
                          style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1D6FE8)),
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.originHint != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F6FB),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFF475569)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.originHint!,
                              style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    child: _editing
                        ? TextField(
                            controller: _ctrl,
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                            style: const TextStyle(fontSize: 15, height: 1.65, color: Color(0xFF111827)),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: const Color(0xFFF9FAFB),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                              ),
                              contentPadding: const EdgeInsets.all(16),
                            ),
                          )
                        : SingleChildScrollView(
                            child: SelectableText(
                              _ctrl.text,
                              style: const TextStyle(fontSize: 15.5, height: 1.72, color: Color(0xFF111827)),
                            ),
                          ),
                  ),
                ),
                if (widget.onAskInChat != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                    child: SizedBox(
                      width: double.infinity,
                      child: SamesoulButton(
                        label: '发送到主聊天提炼重点',
                        primary: true,
                        onTap: () {
                          Navigator.pop(context);
                          widget.onAskInChat!();
                        },
                      ),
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

/// 1:1 对齐抽屉第 4 项《目标》独立全屏页（左 `=` 抽屉 · 中小同头像 · 追踪清单 + 7 大创建分类 · 底部 5 图标栏）
class MuseGoalsFullScreen extends StatefulWidget {
  const MuseGoalsFullScreen({super.key});

  @override
  State<MuseGoalsFullScreen> createState() => _MuseGoalsFullScreenState();
}

class _MuseGoalsFullScreenState extends State<MuseGoalsFullScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  static const List<(IconData icon, String label)> _goalCategories = [
    (Icons.favorite_border_rounded, '健康'),
    (Icons.people_outline_rounded, '人际关系'),
    (Icons.attach_money_rounded, '金融'),
    (Icons.apartment_rounded, '事业'),
    (Icons.palette_outlined, '兴趣'),
    (Icons.laptop_mac_rounded, '效率'),
    (Icons.adjust_rounded, '其他'),
  ];

  void _openCreateCategoryGoalSheet(BuildContext context, SamesoulAppState state, String category) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFC7C7CC),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              '创建$category目标',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
            ),
            const SizedBox(height: 12),
            const Text(
              '首先，我们将在聊天中一起完善目标。我会问几个问题，准确了解你的目标。',
              style: TextStyle(fontSize: 16, color: Color(0xFF1F2937), height: 1.45),
            ),
            const SizedBox(height: 8),
            const Text(
              '目标设置后，我会在这里追踪你的进度。',
              style: TextStyle(fontSize: 16, color: Color(0xFF1F2937), height: 1.45),
            ),
            const SizedBox(height: 22),
            GestureDetector(
              onTap: () {
                state.createGoalFromCategory(category);
                Navigator.pop(ctx);
                navigateMuseWorkspaceTab(context, state, 'chat');
                state.sendChatMessage('我想创建一个「$category」方向的个人目标，请先问我几个关键问题一起拆解计划');
              },
              child: Container(
                width: double.infinity,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFF1D5BD6),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.chat_bubble_outline_rounded, size: 19, color: Colors.white),
                    SizedBox(width: 8),
                    Text(
                      '立即开始',
                      style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final pool = state.showCompletedGoalsOnly
        ? state.museTrackedGoals.where((g) => g.completed).toList()
        : state.museTrackedGoals;
    final visibleGoals = state.showMoreTrackedGoals ? pool : pool.take(4).toList();

    return Scaffold(
      key: _scaffoldKey,
      drawer: const SamesoulMuseDrawer(currentRouteKey: 'goals'),
      backgroundColor: Colors.white,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      MuseCircleMenuButton(
                        onTap: () => _scaffoldKey.currentState?.openDrawer(),
                      ),
                      const MuseFloatingAvatarBadge(),
                      GestureDetector(
                        onTap: () => state.setGoalViewOptions(completedOnly: !state.showCompletedGoalsOnly),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFFE5E7EB)),
                            boxShadow: SamesoulShadow.card,
                          ),
                          child: Icon(
                            state.showCompletedGoalsOnly ? Icons.check_circle_rounded : Icons.more_horiz_rounded,
                            size: 20,
                            color: const Color(0xFF111111),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                    children: [
                      const Text(
                        '目标',
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Color(0xFF111111)),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Container(
                            width: 18,
                            height: 18,
                            decoration: const BoxDecoration(color: Color(0xFFDCFCE7), shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(color: Color(0xFF16A34A), shape: BoxShape.circle),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            state.showCompletedGoalsOnly ? '已完成目标' : '追踪',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      for (final g in visibleGoals)
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => state.toggleTrackedGoalDone(g.id),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: Row(
                              children: [
                                Icon(
                                  g.completed ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                  size: 22,
                                  color: g.completed ? const Color(0xFF16A34A) : const Color(0xFF9CA3AF),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        g.title,
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w600,
                                          decoration: g.completed ? TextDecoration.lineThrough : null,
                                          color: g.completed ? const Color(0xFF9CA3AF) : const Color(0xFF111111),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        g.subtitle,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12.8, color: Color(0xFF8E939D)),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: Color(0xFF6B7280)),
                                  onPressed: () {
                                    navigateMuseWorkspaceTab(context, state, 'chat');
                                    state.sendChatMessage('请汇报目标「${g.title}」的当前进度与下一步建议');
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (pool.length > 4)
                        TextButton.icon(
                          onPressed: () => state.setShowMoreTrackedGoals(!state.showMoreTrackedGoals),
                          icon: const Icon(Icons.more_horiz_rounded, size: 18),
                          label: Text(state.showMoreTrackedGoals ? '收起' : '显示更多'),
                        ),
                      const SizedBox(height: 20),
                      const Text(
                        '添加新目标',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF6B7280)),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final cat in _goalCategories)
                            GestureDetector(
                              onTap: () => _openCreateCategoryGoalSheet(context, state, cat.$2),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF4F5F7),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(cat.$1, size: 18, color: const Color(0xFF111111)),
                                    const SizedBox(width: 8),
                                    Text(
                                      cat.$2,
                                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF111111)),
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
                const MuseWorkspaceBottomBar(activeKey: 'goals'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
