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

/// 小同吉祥物灵动头像徽章（呼应 Today 黑猫吉祥物亲和力 + Samesoul 品牌识别）。
class SamesoulMascotAvatar extends StatelessWidget {
  const SamesoulMascotAvatar({
    super.key,
    this.size = 34,
    this.dark = false,
  });

  final double size;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF2B3242), Color(0xFF141821)]
              : const [Color(0xFF2E3748), Color(0xFF151922)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.5),
        boxShadow: const [
          BoxShadow(color: Color(0x1F0F172A), blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      alignment: Alignment.center,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: size * 0.16,
            height: size * 0.22,
            decoration: BoxDecoration(
              color: const Color(0xFF8CE0FF),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          SizedBox(width: size * 0.13),
          Container(
            width: size * 0.16,
            height: size * 0.22,
            decoration: BoxDecoration(
              color: const Color(0xFF8CE0FF),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ],
      ),
    );
  }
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
