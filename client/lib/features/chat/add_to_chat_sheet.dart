import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../../core/utils/native_picker.dart';
import '../memory/muse_resource_library_screen.dart';
import 'media_generation_widgets.dart';

/// 1:1 像素级复刻截图《添加到对话》底部弹出面板（拍照 / 上传图片 | 上传文件 | 分析健康报告 / 记录饮食 / 快速记录）
Future<void> showAddToChatSheet(BuildContext context, SamesoulAppState state) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 顶部居中深灰拖拽横条
            Center(
              child: Container(
                width: 40,
                height: 4.5,
                decoration: BoxDecoration(
                  color: const Color(0xFF767680),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // 标题：添加到对话
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                '添加到对话',
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF111111),
                  letterSpacing: -0.2,
                ),
              ),
            ),
            const SizedBox(height: 10),

            // 第一组：拍照、上传图片
            _AddSheetRow(
              icon: const Icon(Icons.photo_camera_outlined, size: 23, color: Color(0xFF1F2329)),
              title: '拍照',
              onTap: () async {
                Navigator.pop(sheetCtx);
                final picked = await pickNativeAttachment(accept: 'image/*', captureCamera: true);
                if (picked != null) {
                  state.setTab(0);
                  await state.sendPickedAttachmentTurn(picked, intentKind: 'camera_photo');
                }
              },
            ),
            _AddSheetRow(
              icon: const Icon(Icons.image_outlined, size: 23, color: Color(0xFF1F2329)),
              title: '上传图片',
              onTap: () async {
                Navigator.pop(sheetCtx);
                final picked = await pickNativeAttachment(accept: 'image/*');
                if (picked != null) {
                  state.setTab(0);
                  await state.sendPickedAttachmentTurn(picked, intentKind: 'upload_image');
                }
              },
            ),

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 6),
              child: Divider(height: 1, thickness: 0.8, color: Color(0xFFEAECEF)),
            ),

            // 第二组：上传文件 & AI 全模态视频创作 (Seedance 2.5)
            _AddSheetRow(
              icon: const Icon(Icons.folder_outlined, size: 23, color: Color(0xFF1F2329)),
              title: '上传文件',
              onTap: () async {
                Navigator.pop(sheetCtx);
                final picked = await pickNativeAttachment(accept: '*/*');
                if (picked != null) {
                  state.setTab(0);
                  await state.sendPickedAttachmentTurn(picked, intentKind: 'upload_file');
                }
              },
            ),
            _AddSheetRow(
              icon: const Icon(Icons.movie_creation_outlined, size: 23, color: Color(0xFF1F2329)),
              title: 'AI 视频创作',
              subtitle: '文生有声视频 · 首尾帧 · 多图/音频参考 · 视频编辑与延长',
              onTap: () {
                Navigator.pop(sheetCtx);
                showSeedanceVideoStudioSheet(context, state);
              },
            ),

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 6),
              child: Divider(height: 1, thickness: 0.8, color: Color(0xFFEAECEF)),
            ),

            // 第三组：分析健康报告、记录饮食、快速记录
            _AddSheetRow(
              icon: const _HealthReportOutlineIcon(),
              title: '分析健康报告',
              subtitle: '上传健康报告文件进行分析',
              onTap: () async {
                Navigator.pop(sheetCtx);
                final picked = await pickNativeAttachment(
                  accept: '.pdf,.jpg,.jpeg,.png,.md,.txt,.csv',
                );
                state.setTab(0);
                if (picked != null) {
                  await state.sendPickedAttachmentTurn(picked, intentKind: 'health_report');
                } else {
                  // 若用户取消了系统文件框，也可打开快速粘贴/示例体检单弹窗以便顺畅体验
                  if (context.mounted) {
                    _openHealthReportFallbackSheet(context, state);
                  }
                }
              },
            ),
            _AddSheetRow(
              icon: const _DietHotdogOutlineIcon(),
              title: '记录饮食',
              subtitle: '拍照记录每日饮食和营养摄入',
              onTap: () async {
                Navigator.pop(sheetCtx);
                final picked = await pickNativeAttachment(accept: 'image/*');
                state.setTab(0);
                if (picked != null) {
                  await state.sendPickedAttachmentTurn(picked, intentKind: 'diet_log');
                } else if (context.mounted) {
                  _openQuickHealthInputModal(
                    context,
                    state,
                    title: '记录今日饮食',
                    hint: '描述这顿吃了什么（如：香煎鸡胸肉藜麦沙拉 + 半杯拿铁）',
                    chips: const [
                      '🥗 午餐：照烧鸡腿杂粮饭 + 清炒西兰花',
                      '🍜 晚餐：清汤牛肉面（少油免辣）+ 卤蛋',
                      '☕ 加餐：冰美式 + 一小把原味巴旦木',
                    ],
                  );
                }
              },
            ),
            _AddSheetRow(
              icon: const Icon(Icons.speed_rounded, size: 23, color: Color(0xFF1F2329)),
              title: '快速记录',
              subtitle: '告诉我任何健康信息 - 心情、体重、用药情况等',
              onTap: () {
                Navigator.pop(sheetCtx);
                _openQuickHealthInputModal(
                  context,
                  state,
                  title: '快速记录健康与状态',
                  hint: '输入心情、体重、睡眠、血压或用药情况...',
                  chips: const [
                    '⚖️ 今早空腹体重 66.2kg，比上周降了 0.4kg',
                    '😊 今天状态专注轻松，晚饭后散步了 25 分钟',
                    '💊 已按时服用维生素 D3 与护眼叶黄素',
                    '😴 昨晚 23:20 入睡，一觉睡够 7.5 小时',
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

void _openHealthReportFallbackSheet(BuildContext context, SamesoulAppState state) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('选择或粘贴健康报告进行分析', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text('支持重新打开系统文件框选择 PDF / 图片，或一键载入年度体检报告样例测试解读效果：',
                style: TextStyle(fontSize: 13.5, color: Color(0xFF6B7280))),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const MuseFoldedFileIcon(ext: 'PDF'),
              title: const Text('2026年度体检报告_血常规与血脂肝功.pdf', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('386 KB · 含尿酸、低密度脂蛋白与维生素 D 指标'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(ctx);
                state.sendPickedAttachmentTurn(
                  const PickedChatAttachment(
                    name: '2026年度体检报告_血常规与血脂肝功.pdf',
                    sizeBytes: 395264,
                    extension: 'PDF',
                    textContent: '总胆固醇 5.42 mmol/L (轻度偏高)，低密度脂蛋白 LDL-C 3.51 mmol/L，尿酸 438 μmol/L，25-羟维生素D 18.4 ng/mL (不足)，空腹血糖 4.9 mmol/L (正常)。',
                  ),
                  intentKind: 'health_report',
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

void _openQuickHealthInputModal(
  BuildContext context,
  SamesoulAppState state, {
  required String title,
  required String hint,
  required List<String> chips,
}) {
  final ctrl = TextEditingController();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(22, 16, 22, MediaQuery.viewInsetsOf(ctx).bottom + 22),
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
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF111111))),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final chip in chips)
                GestureDetector(
                  onTap: () {
                    Navigator.pop(ctx);
                    state.setTab(0);
                    state.sendChatMessage(chip);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(chip, style: const TextStyle(fontSize: 13.2, color: Color(0xFF1F2937))),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: ctrl,
                  autofocus: true,
                  onSubmitted: (v) {
                    if (v.trim().isEmpty) return;
                    Navigator.pop(ctx);
                    state.setTab(0);
                    state.sendChatMessage('快速记录：${v.trim()}');
                  },
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF9CA3AF)),
                    filled: true,
                    fillColor: const Color(0xFFF3F4F6),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  final v = ctrl.text.trim();
                  if (v.isEmpty) return;
                  Navigator.pop(ctx);
                  state.setTab(0);
                  state.sendChatMessage('快速记录：$v');
                },
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(color: Color(0xFF0F6CF2), shape: BoxShape.circle),
                  child: const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 20),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _AddSheetRow extends StatelessWidget {
  const _AddSheetRow({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final Widget icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: subtitle == null ? 13.5 : 11.5),
        child: Row(
          children: [
            SizedBox(width: 26, height: 26, child: Center(child: icon)),
            const SizedBox(width: 16),
            Expanded(
              child: subtitle == null
                  ? Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF111111),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF111111),
                          ),
                        ),
                        const SizedBox(height: 2.5),
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF767A82),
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

/// 1:1 复刻截图「分析健康报告」双层错落报告页线条图标
class _HealthReportOutlineIcon extends StatelessWidget {
  const _HealthReportOutlineIcon();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(23, 23),
      painter: _HealthReportPainter(),
    );
  }
}

class _HealthReportPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFF1F2329)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 后页微倾
    canvas.save();
    canvas.translate(size.width * 0.42, size.height * 0.52);
    canvas.rotate(-0.22);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-6, -8, 12, 15), const Radius.circular(3)),
      p,
    );
    canvas.restore();

    // 前页微倾 + 两条横线
    canvas.save();
    canvas.translate(size.width * 0.56, size.height * 0.48);
    canvas.rotate(0.14);
    final front = RRect.fromRectAndRadius(const Rect.fromLTWH(-6.5, -8.5, 13, 16), const Radius.circular(3));
    canvas.drawRRect(front, Paint()..color = Colors.white);
    canvas.drawRRect(front, p);
    canvas.drawLine(const Offset(-3.2, -2.5), const Offset(3.2, -2.5), p);
    canvas.drawLine(const Offset(-3.2, 2.0), const Offset(1.8, 2.0), p);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 1:1 复刻截图「记录饮食」倾斜热狗面包线条图标
class _DietHotdogOutlineIcon extends StatelessWidget {
  const _DietHotdogOutlineIcon();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(23, 23),
      painter: _DietHotdogPainter(),
    );
  }
}

class _DietHotdogPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFF1F2329)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    canvas.translate(size.width * 0.5, size.height * 0.5);
    canvas.rotate(-math.pi / 5.5);

    // 外层松软面包轮廓
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-9.5, -5.2, 19, 10.4), const Radius.circular(5.2)),
      p,
    );
    // 中间香肠弧线与波浪酱汁感中线
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-11, -2.1, 22, 4.2), const Radius.circular(2.1)),
      Paint()..color = Colors.white,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-11, -2.1, 22, 4.2), const Radius.circular(2.1)),
      p,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 1:1 像素级复刻截图背景中的文件气泡卡片（如 `[MP4] 大女主.mp4 · 67 KB [↗]`）
class ChatFileAttachmentBubble extends StatelessWidget {
  const ChatFileAttachmentBubble({
    super.key,
    required this.attachment,
    required this.isUser,
  });

  final ChatFileCardAttachment attachment;
  final bool isUser;

  Color _badgeColor(String ext) {
    return switch (ext.toUpperCase()) {
      'MP4' || 'MOV' || 'WEBM' => const Color(0xFF1868DB),
      'PDF' => const Color(0xFFDC2626),
      'CSV' || 'XLSX' || 'XLS' => const Color(0xFF059669),
      'JPG' || 'JPEG' || 'PNG' || 'WEBP' => const Color(0xFF7C3AED),
      _ => const Color(0xFF475569),
    };
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final ext = attachment.extension.toUpperCase();

    return GestureDetector(
      onTap: () {
        if (attachment.linkedMedia != null) {
          showGeneratedMediaLightbox(context, attachment.linkedMedia!);
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => MuseDocumentReaderScreen(
              title: attachment.fileName,
              ext: ext,
              initialContent: attachment.contentPreview ?? '# ${attachment.fileName}\n\n文件大小：${attachment.sizeLabel}\n已同步归档至「资源库 · 文件」。',
              originHint: '来自对话附件 · 已归档至资源库',
              onSave: (updated) {
                if (attachment.linkedDocId != null) {
                  state.updateDocContent(attachment.linkedDocId!, updated);
                }
              },
            ),
          ),
        );
      },
      child: Container(
        constraints: const BoxConstraints(maxWidth: 268, minWidth: 210),
        padding: const EdgeInsets.fromLTRB(13, 12, 14, 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.96),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isUser ? 20 : 6),
            bottomRight: Radius.circular(isUser ? 6 : 20),
          ),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: const [
            BoxShadow(color: Color(0x0A000000), blurRadius: 8, offset: Offset(0, 2)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 左侧折角纸张 + 彩色后缀标签（1:1 复刻截图 `[MP4]` 贴标）
            SizedBox(
              width: 42,
              height: 46,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    left: 4,
                    child: CustomPaint(painter: _AttachmentSheetPainter()),
                  ),
                  Positioned(
                    left: 0,
                    bottom: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 2),
                      decoration: BoxDecoration(
                        color: _badgeColor(ext),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        ext.length > 4 ? ext.substring(0, 4) : ext,
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    attachment.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    attachment.sizeLabel,
                    style: const TextStyle(
                      fontSize: 12.8,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const Icon(Icons.open_in_new_rounded, size: 17, color: Color(0xFF6B7280)),
          ],
        ),
      ),
    );
  }
}

class _AttachmentSheetPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fold = w * 0.30;
    const r = 6.0;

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

    canvas.drawPath(body, Paint()..color = const Color(0xFFD9DEE7));

    final ear = Path()
      ..moveTo(w - fold, 0)
      ..lineTo(w - fold, fold - 2)
      ..quadraticBezierTo(w - fold, fold, w - fold + 2, fold)
      ..lineTo(w, fold)
      ..close();

    canvas.drawPath(ear, Paint()..color = const Color(0xFFC2C9D6));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 火山方舟 Seedance 2.5 全模态视频创作工作台抽屉
Future<void> showSeedanceVideoStudioSheet(BuildContext context, SamesoulAppState state) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _SeedanceStudioSheetBody(state: state),
  );
}

class _SeedanceStudioSheetBody extends StatefulWidget {
  const _SeedanceStudioSheetBody({required this.state});
  final SamesoulAppState state;

  @override
  State<_SeedanceStudioSheetBody> createState() => _SeedanceStudioSheetBodyState();
}

class _SeedanceStudioSheetBodyState extends State<_SeedanceStudioSheetBody> {
  final TextEditingController _promptCtrl = TextEditingController(
    text: '电影质感暗红金色镜头，红衣女主回眸直视镜头说："这一局，由我开场。" 微风吹动发丝与烛火。',
  );
  final TextEditingController _refVideoUrlCtrl = TextEditingController();

  int _modeIndex = 0; // 0: 文生视频 | 1: 首尾帧图生视频 | 2: 全模态参考 | 3: 视频编辑/延长
  String _editOrExtend = 'edit'; // 'edit' | 'extend'
  String _ratio = '9:16';
  String _resolution = '720p';
  int _duration = 5;
  bool _generateAudio = true;
  bool _draftMode = false;

  String? _firstFrameDataUrl;
  String? _firstFrameName;
  String? _lastFrameDataUrl;
  String? _lastFrameName;
  final List<(String name, String dataUrl)> _refImages = [];
  final List<(String name, String dataUrl)> _refAudios = [];

  @override
  void dispose() {
    _promptCtrl.dispose();
    _refVideoUrlCtrl.dispose();
    super.dispose();
  }

  String? _toImageDataUrl(PickedChatAttachment p) {
    if (p.dataUrl != null && p.dataUrl!.startsWith('data:image/')) return p.dataUrl;
    if (p.bytes != null && p.bytes!.isNotEmpty) {
      final ext = p.extension.toLowerCase() == 'jpg' ? 'jpeg' : p.extension.toLowerCase();
      return 'data:image/$ext;base64,${base64Encode(p.bytes!)}';
    }
    return null;
  }

  String? _toAudioDataUrl(PickedChatAttachment p) {
    if (p.bytes != null && p.bytes!.isNotEmpty) {
      final ext = p.extension.toLowerCase() == 'wav' ? 'wav' : 'mp3';
      return 'data:audio/$ext;base64,${base64Encode(p.bytes!)}';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final bool lockAdaptiveRatio = _modeIndex == 1 || _modeIndex == 3;
    final bool lockEditDuration = _modeIndex == 3 && _editOrExtend == 'edit';

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'AI 全模态有声视频创作',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF111827)),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const Icon(Icons.close_rounded, size: 22, color: Color(0xFF6B7280)),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 4 大模式切换
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in const [
                      (0, '文生视频'),
                      (1, '首帧 / 首尾帧'),
                      (2, '全模态参考 (图+音)'),
                      (3, '视频编辑 / 延长'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _modeIndex = entry.$1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7.5),
                            decoration: BoxDecoration(
                              color: _modeIndex == entry.$1 ? const Color(0xFF111827) : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              entry.$2,
                              style: TextStyle(
                                fontSize: 12.8,
                                fontWeight: FontWeight.w600,
                                color: _modeIndex == entry.$1 ? Colors.white : const Color(0xFF374151),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 模式专属素材上传区
              if (_modeIndex == 1) ...[
                Row(
                  children: [
                    Expanded(
                      child: _StudioUploadBox(
                        label: _firstFrameName ?? '+ 选择首帧图片 (必填)',
                        filled: _firstFrameDataUrl != null,
                        onTap: () async {
                          final p = await pickNativeAttachment(accept: 'image/*');
                          if (p != null) {
                            final url = _toImageDataUrl(p);
                            if (url != null) {
                              setState(() {
                                _firstFrameDataUrl = url;
                                _firstFrameName = p.name;
                              });
                            }
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StudioUploadBox(
                        label: _lastFrameName ?? '+ 选择尾帧图片 (选填)',
                        filled: _lastFrameDataUrl != null,
                        onTap: () async {
                          final p = await pickNativeAttachment(accept: 'image/*');
                          if (p != null) {
                            final url = _toImageDataUrl(p);
                            if (url != null) {
                              setState(() {
                                _lastFrameDataUrl = url;
                                _lastFrameName = p.name;
                              });
                            }
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  '注：Seedance 2.5 首尾帧生视频自动保持首帧宽高比 (adaptive)；请勿上传未授权真人人脸照。',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF6B7280)),
                ),
                const SizedBox(height: 10),
              ] else if (_modeIndex == 2) ...[
                Row(
                  children: [
                    Expanded(
                      child: _StudioUploadBox(
                        label: '+ 添加参考图 (${_refImages.length}/10)',
                        filled: _refImages.isNotEmpty,
                        onTap: () async {
                          final p = await pickNativeAttachment(accept: 'image/*');
                          if (p != null) {
                            final url = _toImageDataUrl(p);
                            if (url != null && _refImages.length < 10) {
                              setState(() => _refImages.add((p.name, url)));
                            }
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StudioUploadBox(
                        label: '+ 添加参考音频 (${_refAudios.length}/5)',
                        filled: _refAudios.isNotEmpty,
                        onTap: () async {
                          final p = await pickNativeAttachment(accept: '.mp3,.wav,audio/*');
                          if (p != null) {
                            final url = _toAudioDataUrl(p);
                            if (url != null && _refAudios.length < 5) {
                              setState(() => _refAudios.add((p.name, url)));
                            }
                          }
                        },
                      ),
                    ),
                  ],
                ),
                if (_refImages.isNotEmpty || _refAudios.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (int i = 0; i < _refImages.length; i++)
                        _RemovableChip(
                          text: '@图像${i + 1}: ${_refImages[i].$1}',
                          onRemove: () => setState(() => _refImages.removeAt(i)),
                        ),
                      for (int i = 0; i < _refAudios.length; i++)
                        _RemovableChip(
                          text: '@音频${i + 1}: ${_refAudios[i].$1}',
                          onRemove: () => setState(() => _refAudios.removeAt(i)),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
              ] else if (_modeIndex == 3) ...[
                Row(
                  children: [
                    for (final sub in const [('edit', '视频画面/声音编辑'), ('extend', '镜头向后延长')])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _editOrExtend = sub.$1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: _editOrExtend == sub.$1 ? const Color(0xFFE5E7EB) : const Color(0xFFF9FAFB),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _editOrExtend == sub.$1 ? const Color(0xFF111827) : const Color(0xFFE5E7EB),
                              ),
                            ),
                            child: Text(
                              sub.$2,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF111827)),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _refVideoUrlCtrl,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: '输入待编辑/延长视频公网 URL（留空则默认复用上一条刚生成的视频）',
                    filled: true,
                    fillColor: const Color(0xFFF9FAFB),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // 提示词输入框
              TextField(
                controller: _promptCtrl,
                maxLines: 3,
                style: const TextStyle(fontSize: 14, height: 1.45),
                decoration: InputDecoration(
                  hintText: '描述画面运镜、光影与动作；人物对白请放在双引号 "" 内以生成同步人声...',
                  filled: true,
                  fillColor: const Color(0xFFF9FAFB),
                  contentPadding: const EdgeInsets.all(12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 比例与时长选项
              Row(
                children: [
                  const Text('比例：', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF374151))),
                  for (final r in const ['9:16', '16:9', '1:1', 'adaptive'])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: lockAdaptiveRatio ? null : () => setState(() => _ratio = r),
                        child: Opacity(
                          opacity: (lockAdaptiveRatio && r != 'adaptive') ? 0.35 : 1.0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: (lockAdaptiveRatio ? r == 'adaptive' : _ratio == r)
                                  ? const Color(0xFF111827)
                                  : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              r,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: (lockAdaptiveRatio ? r == 'adaptive' : _ratio == r)
                                    ? Colors.white
                                    : const Color(0xFF374151),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              Row(
                children: [
                  const Text('时长：', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF374151))),
                  for (final d in const [(5, '5s'), (10, '10s'), (15, '15s'), (-1, '智能')])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: lockEditDuration ? null : () => setState(() => _duration = d.$1),
                        child: Opacity(
                          opacity: (lockEditDuration && d.$1 != -1) ? 0.35 : 1.0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: (lockEditDuration ? d.$1 == -1 : _duration == d.$1)
                                  ? const Color(0xFF111827)
                                  : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              d.$2,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: (lockEditDuration ? d.$1 == -1 : _duration == d.$1)
                                    ? Colors.white
                                    : const Color(0xFF374151),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  const Spacer(),
                  for (final res in const ['720p', '1080p'])
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: GestureDetector(
                        onTap: _draftMode ? null : () => setState(() => _resolution = res),
                        child: Opacity(
                          opacity: _draftMode ? 0.4 : 1.0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: (!_draftMode && _resolution == res)
                                  ? const Color(0xFF111827)
                                  : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              res,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: (!_draftMode && _resolution == res) ? Colors.white : const Color(0xFF374151),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // 有声视频开关 & 480p 样片省费预览开关
              Row(
                children: [
                  FilterChip(
                    label: const Text('有声视频 (双声道)', style: TextStyle(fontSize: 12.5)),
                    selected: _generateAudio,
                    selectedColor: const Color(0xFFE5E7EB),
                    checkmarkColor: const Color(0xFF111827),
                    onSelected: (v) => setState(() => _generateAudio = v),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('480p 样片预览 (省额度)', style: TextStyle(fontSize: 12.5)),
                    selected: _draftMode,
                    selectedColor: const Color(0xFFE5E7EB),
                    checkmarkColor: const Color(0xFF111827),
                    onSelected: (v) => setState(() => _draftMode = v),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF111827),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    final prompt = _promptCtrl.text.trim();
                    final refVidUrl = _refVideoUrlCtrl.text.trim();
                    Navigator.pop(context);
                    widget.state.setTab(0);
                    if (_modeIndex == 3 && refVidUrl.isEmpty) {
                      // 复用对话流上一条云端视频进行编辑或延长
                      widget.state.sendChatMessage(
                        _editOrExtend == 'edit' ? '视频编辑：$prompt' : '延长视频：$prompt',
                      );
                      return;
                    }
                    final modeName = switch (_modeIndex) {
                      1 => _lastFrameDataUrl != null ? '首尾帧图生视频' : '首帧图生视频',
                      2 => '全模态参考生视频',
                      3 => _editOrExtend == 'edit' ? '视频编辑' : '视频延长',
                      _ => '文生视频',
                    };
                    widget.state.submitSeedanceStudioVideo(
                      prompt: prompt,
                      modeLabel: modeName,
                      omniReferenceTaskType: _modeIndex == 2
                          ? 'reference'
                          : (_modeIndex == 3 ? _editOrExtend : null),
                      firstFrameDataUrl: _modeIndex == 1 ? _firstFrameDataUrl : null,
                      lastFrameDataUrl: _modeIndex == 1 ? _lastFrameDataUrl : null,
                      referenceImages: _modeIndex == 2 ? _refImages.map((e) => e.$2).toList() : const [],
                      referenceVideos: (_modeIndex == 3 && refVidUrl.isNotEmpty) ? [refVidUrl] : const [],
                      referenceAudios: _modeIndex == 2 ? _refAudios.map((e) => e.$2).toList() : const [],
                      ratio: lockAdaptiveRatio ? 'adaptive' : _ratio,
                      resolution: _draftMode ? '480p' : _resolution,
                      duration: lockEditDuration ? -1 : _duration,
                      generateAudio: _generateAudio,
                      draft: _draftMode,
                    );
                  },
                  child: Text(
                    _draftMode ? '提交 480p 样片生成任务' : '立即生成 Seedance 2.5 有声视频',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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

class _StudioUploadBox extends StatelessWidget {
  const _StudioUploadBox({
    required this.label,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: filled ? const Color(0xFFF3F4F6) : const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: filled ? const Color(0xFF111827) : const Color(0xFFD1D5DB),
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: filled ? FontWeight.w700 : FontWeight.w500,
            color: const Color(0xFF111827),
          ),
        ),
      ),
    );
  }
}

class _RemovableChip extends StatelessWidget {
  const _RemovableChip({required this.text, required this.onRemove});
  final String text;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF374151)),
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onRemove,
            child: const Icon(Icons.close_rounded, size: 14, color: Color(0xFF6B7280)),
          ),
        ],
      ),
    );
  }
}
