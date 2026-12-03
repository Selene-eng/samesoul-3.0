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

            // 第二组：上传文件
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
