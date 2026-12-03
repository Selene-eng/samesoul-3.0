import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';

OverlayEntry? _activeToastEntry;
Timer? _activeToastTimer;

/// 顶部灵动胶囊提示：不遮挡底部悬浮输入底座与任何操作按钮。
void showSamesoulToast(BuildContext context, String message) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(20, 12, 20, 124),
          duration: const Duration(milliseconds: 1800),
        ),
      );
    return;
  }

  _activeToastTimer?.cancel();
  _activeToastEntry?.remove();

  final entry = OverlayEntry(
    builder: (ctx) {
      final topInset = MediaQuery.paddingOf(ctx).top;
      return Positioned(
        top: topInset + 12,
        left: 16,
        right: 16,
        child: IgnorePointer(
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 460),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: SamesoulColors.primary.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x24000000),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.auto_awesome_rounded, size: 15, color: Color(0xFF98D7FC)),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        message,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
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
    },
  );

  _activeToastEntry = entry;
  overlay.insert(entry);
  _activeToastTimer = Timer(const Duration(milliseconds: 2100), () {
    if (_activeToastEntry == entry) {
      entry.remove();
      _activeToastEntry = null;
    }
  });
}

/// 全局晴空→暖杏渐变背景脚手架（对齐 Today 全二级页通透渐变视觉）。
class SamesoulGradientScaffold extends StatelessWidget {
  const SamesoulGradientScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.maxWidth = 760,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final theme = SamesoulScope.of(context).homeTheme;
    return Container(
      decoration: BoxDecoration(gradient: theme.canvasGradient),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: appBar,
        body: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: body,
          ),
        ),
      ),
    );
  }
}

/// 小同多姿态 3D 质感吉祥物头像（实时响应「更换虚拟形象」：经典毛绒 / 戴耳机敲电脑 / 手捧星云球 / 紫绒金星勋章 / 金瞳小黑猫）
class SamesoulMascotAvatar extends StatelessWidget {
  const SamesoulMascotAvatar({
    super.key,
    this.size = 34,
    this.dark = false,
    this.overridePose,
  });

  final double size;
  final bool dark;
  final String? overridePose;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SamesoulScope>();
    final pose = overridePose ?? scope?.notifier?.selectedAvatarPose ?? 'plush_classic';

    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: CustomPaint(
          painter: _MultiPoseAvatarPainter(pose: pose),
        ),
      ),
    );
  }
}

class _MultiPoseAvatarPainter extends CustomPainter {
  const _MultiPoseAvatarPainter({required this.pose});
  final String pose;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    if (pose == 'black_cat') {
      // 1:1 复刻截图 104136 / 105026：蓬松 3D 金瞳小黑猫圆形头像
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xFFF3F4F6),
      );
      final fur = Paint()..color = const Color(0xFF1A1B1E);
      // 猫耳
      final leftEar = Path()
        ..moveTo(w * 0.18, h * 0.44)
        ..lineTo(w * 0.24, h * 0.13)
        ..lineTo(w * 0.43, h * 0.28)
        ..close();
      final rightEar = Path()
        ..moveTo(w * 0.82, h * 0.44)
        ..lineTo(w * 0.76, h * 0.13)
        ..lineTo(w * 0.57, h * 0.28)
        ..close();
      canvas.drawPath(leftEar, fur);
      canvas.drawPath(rightEar, fur);
      final innerEar = Paint()..color = const Color(0xFF6B3E26);
      canvas.drawCircle(Offset(w * 0.28, h * 0.27), w * 0.06, innerEar);
      canvas.drawCircle(Offset(w * 0.72, h * 0.27), w * 0.06, innerEar);
      // 蓬松圆脸
      canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.5, h * 0.60), width: w * 0.78, height: h * 0.66), fur);
      // 金色眼睛
      final goldEye = Paint()..color = const Color(0xFFFACC15);
      canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.36, h * 0.55), width: w * 0.16, height: h * 0.11), goldEye);
      canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.64, h * 0.55), width: w * 0.16, height: h * 0.11), goldEye);
      final pupil = Paint()..color = const Color(0xFF111111);
      canvas.drawCircle(Offset(w * 0.36, h * 0.55), w * 0.04, pupil);
      canvas.drawCircle(Offset(w * 0.64, h * 0.55), w * 0.04, pupil);
      // 粉色小鼻头
      canvas.drawOval(
        Rect.fromCenter(center: Offset(w * 0.5, h * 0.64), width: w * 0.08, height: h * 0.05),
        Paint()..color = const Color(0xFFE9A89B),
      );
      return;
    }

    // 米白毛绒精灵基底（对齐截图 104049 / 104547 / 104106 / 104108 / 104116）
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFFAFAFC),
    );
    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFEAE1D5), Color(0xFFD8CCBE)],
      ).createShader(Offset.zero & size);

    final cx = pose == 'plush_working' ? w * 0.42 : w * 0.5;
    // 毛绒连体轮廓
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.62), width: w * 0.72, height: h * 0.88),
        Radius.circular(w * 0.36),
      ),
      bodyPaint,
    );

    // 奶油圆脸窗口
    final faceRect = Rect.fromCenter(center: Offset(cx, h * 0.44), width: w * 0.46, height: h * 0.31);
    canvas.drawRRect(
      RRect.fromRectAndRadius(faceRect, Radius.circular(w * 0.16)),
      Paint()..color = const Color(0xFFF8E8D8),
    );

    // 腮红 + 圆黑眼 + 微笑
    final blush = Paint()..color = const Color(0xFFF4A8A4).withValues(alpha: 0.55);
    canvas.drawCircle(Offset(cx - w * 0.14, h * 0.47), w * 0.045, blush);
    canvas.drawCircle(Offset(cx + w * 0.14, h * 0.47), w * 0.045, blush);

    final eye = Paint()..color = const Color(0xFF1F1A17);
    canvas.drawCircle(Offset(cx - w * 0.10, h * 0.42), w * 0.036, eye);
    canvas.drawCircle(Offset(cx + w * 0.10, h * 0.42), w * 0.036, eye);

    final smile = Paint()
      ..color = const Color(0xFF3E2F28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.025).clamp(1.0, 2.2)
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(cx, h * 0.44), width: w * 0.10, height: h * 0.07),
      0.2,
      2.7,
      false,
      smile,
    );

    if (pose == 'plush_working') {
      // 1:1 复刻截图 104547：灰色包耳耳机 + 右下银灰色笔记本电脑
      final hpBand = Paint()
        ..color = const Color(0xFFB5B2AE)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.055;
      canvas.drawArc(
        Rect.fromCenter(center: Offset(cx, h * 0.42), width: w * 0.68, height: h * 0.58),
        3.25,
        2.9,
        false,
        hpBand,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx - w * 0.34, h * 0.43), width: w * 0.12, height: h * 0.22),
          Radius.circular(w * 0.06),
        ),
        Paint()..color = const Color(0xFF9CA3AF),
      );
      // 银灰笔记本屏幕
      final laptop = Path()
        ..moveTo(w * 0.54, h * 0.86)
        ..lineTo(w * 0.62, h * 0.58)
        ..lineTo(w * 0.92, h * 0.58)
        ..lineTo(w * 0.84, h * 0.86)
        ..close();
      canvas.drawPath(laptop, Paint()..color = const Color(0xFF9498A1));
    } else if (pose == 'plush_orb') {
      // 手捧发光蓝紫星云魔法球
      canvas.drawCircle(
        Offset(w * 0.5, h * 0.76),
        w * 0.16,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xFFE0E7FF), Color(0xFF818CF8), Color(0xFF4F46E5)],
          ).createShader(Rect.fromCircle(center: Offset(w * 0.5, h * 0.76), radius: w * 0.16)),
      );
    } else if (pose == 'plush_star_cape') {
      // 深紫天鹅绒披肩 + 胸前立体金星勋章
      final cape = Path()
        ..moveTo(w * 0.16, h * 0.62)
        ..quadraticBezierTo(w * 0.5, h * 0.78, w * 0.84, h * 0.62)
        ..lineTo(w * 0.90, h * 0.82)
        ..quadraticBezierTo(w * 0.5, h * 0.92, w * 0.10, h * 0.82)
        ..close();
      canvas.drawPath(cape, Paint()..color = const Color(0xFF5B3B8C));
      canvas.drawCircle(Offset(w * 0.5, h * 0.74), w * 0.09, Paint()..color = const Color(0xFFF59E0B));
    }
  }

  @override
  bool shouldRepaint(covariant _MultiPoseAvatarPainter oldDelegate) => oldDelegate.pose != pose;
}

class SamesoulSectionLabel extends StatelessWidget {
  const SamesoulSectionLabel(this.title, {super.key, this.actionText, this.onAction});

  final String title;
  final String? actionText;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, right: 2, top: 4, bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: Text(title, style: SamesoulText.groupLabel)),
          if (actionText != null)
            GestureDetector(
              onTap: onAction,
              child: Text(
                actionText!,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: SamesoulColors.brandBlue,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SamesoulCard extends StatelessWidget {
  const SamesoulCard({
    super.key,
    required this.child,
    this.color = SamesoulColors.surface,
    this.borderColor,
    this.padding = const EdgeInsets.all(15),
    this.onTap,
  });

  final Widget child;
  final Color color;
  final Color? borderColor;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(SamesoulRadius.md),
        border: Border.all(color: borderColor ?? SamesoulColors.glassBorder, width: 1.1),
        boxShadow: SamesoulShadow.card,
      ),
      child: child,
    );
    if (onTap == null) return box;
    return GestureDetector(onTap: onTap, child: box);
  }
}

class SamesoulGroupedList extends StatelessWidget {
  const SamesoulGroupedList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: SamesoulColors.surface,
        borderRadius: BorderRadius.circular(SamesoulRadius.md),
        border: Border.all(color: SamesoulColors.glassBorder, width: 1.1),
        boxShadow: SamesoulShadow.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (int i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              Divider(height: 1, thickness: 1, color: SamesoulColors.line.withValues(alpha: 0.65)),
          ],
        ],
      ),
    );
  }
}

class SamesoulRow extends StatelessWidget {
  const SamesoulRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: SamesoulText.rowTitle),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(subtitle!, style: SamesoulText.rowSubtitle),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            if (trailing == null && onTap != null)
              const Icon(Icons.chevron_right_rounded, size: 18, color: SamesoulColors.mutedInk),
          ],
        ),
      ),
    );
  }
}

class SamesoulBadge extends StatelessWidget {
  const SamesoulBadge(
    this.text, {
    super.key,
    this.bg = SamesoulColors.fill,
    this.fg = SamesoulColors.secondaryInk,
  });

  const SamesoulBadge.blue(this.text, {super.key})
      : bg = SamesoulColors.brandBlueBg,
        fg = SamesoulColors.brand;

  const SamesoulBadge.ok(this.text, {super.key})
      : bg = SamesoulColors.okBg,
        fg = SamesoulColors.memoryGreen;

  const SamesoulBadge.warn(this.text, {super.key})
      : bg = SamesoulColors.warnBg,
        fg = SamesoulColors.warmGold;

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(SamesoulRadius.pill),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// Today 风格双态大胶囊分段切换器（如「☰ 任务 | 🕒 定时」）。
class SamesoulSubTabs extends StatelessWidget {
  const SamesoulSubTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(SamesoulRadius.pill),
      ),
      child: Row(
        children: [
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelected(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  decoration: BoxDecoration(
                    color: selectedIndex == i ? SamesoulColors.solidSurface : Colors.transparent,
                    borderRadius: BorderRadius.circular(SamesoulRadius.pill),
                    boxShadow: selectedIndex == i
                        ? const [BoxShadow(color: Color(0x12000000), blurRadius: 8, offset: Offset(0, 2))]
                        : null,
                  ),
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selectedIndex == i ? FontWeight.w700 : FontWeight.w600,
                      color: selectedIndex == i ? SamesoulColors.ink : SamesoulColors.secondaryInk,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SamesoulButton extends StatelessWidget {
  const SamesoulButton({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.ghost = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool primary;
  final bool ghost;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: primary
              ? SamesoulColors.primary
              : ghost
                  ? Colors.transparent
                  : SamesoulColors.solidSurface,
          borderRadius: BorderRadius.circular(SamesoulRadius.pill),
          border: Border.all(
            color: primary
                ? SamesoulColors.primary
                : ghost
                    ? Colors.transparent
                    : SamesoulColors.line,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: primary
                ? Colors.white
                : ghost
                    ? SamesoulColors.secondaryInk
                    : SamesoulColors.ink,
          ),
        ),
      ),
    );
  }
}

class SamesoulSwitch extends StatelessWidget {
  const SamesoulSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scale: 0.85,
      child: CupertinoSwitch(
        value: value,
        activeTrackColor: SamesoulColors.brandBlue,
        onChanged: onChanged,
      ),
    );
  }
}
