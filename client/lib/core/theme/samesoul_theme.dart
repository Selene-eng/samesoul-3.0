import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// 融合 Today 通透天蓝→暖杏渐变质感与 Samesoul 多主题视觉 Token。
class SamesoulColors {
  const SamesoulColors._();

  static const ink = Color(0xFF141B29);
  static const secondaryInk = Color(0xFF5A6578);
  static const mutedInk = Color(0xFF8792A4);
  static const background = Color(0xFFDCE7F5);
  static const surface = Color(0xEBFFFFFF);
  static const solidSurface = Color(0xFFFFFFFF);
  static const glassCard = Color(0xB8FFFFFF);
  static const glassBorder = Color(0xE6FFFFFF);
  static const groupedSurface = Color(0xE0FFFFFF);
  static const line = Color(0xFFDCE3EE);
  static const fill = Color(0xCCF0F4FA);
  static const inactive = Color(0xFFC2CAD6);
  static const primary = Color(0xFF151922);
  static const danger = Color(0xFFE05252);
  static const brand = Color(0xFF1B568C);
  static const brandBlue = Color(0xFF2F7DE1);
  static const brandBlueBg = Color(0xDCEAF4FD);
  static const memoryBlue = Color(0xFF5D9CEC);
  static const memoryGreen = Color(0xFF1D9A6C);
  static const okBg = Color(0xE0E3F3EB);
  static const warmGold = Color(0xFFC97A2B);
  static const warnBg = Color(0xEBFFF3DF);
  static const vipGold = Color(0xFFD97724);

  // Today 标志性天空蓝 → 云雾白 → 暖杏米全屏渐变色阶
  static const skyTop = Color(0xFFBDD3EE);
  static const skyMid = Color(0xFFDCE8F6);
  static const creamLow = Color(0xFFF3ECE4);
  static const creamBottom = Color(0xFFF5E3CC);
}

class SamesoulRadius {
  const SamesoulRadius._();

  static const sm = 10.0;
  static const md = 18.0;
  static const lg = 24.0;
  static const dock = 28.0;
  static const pill = 999.0;
}

class SamesoulSpacing {
  const SamesoulSpacing._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const page = 18.0;
  static const xl = 24.0;
}

class SamesoulShadow {
  const SamesoulShadow._();

  static const card = [
    BoxShadow(
      color: Color(0x0A102444),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];

  static const floatingDock = [
    BoxShadow(
      color: Color(0x18142238),
      blurRadius: 28,
      offset: Offset(0, 10),
    ),
  ];
}

class SamesoulText {
  const SamesoulText._();

  static const heroTitle = TextStyle(
    color: SamesoulColors.ink,
    fontSize: 26,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
    height: 1.2,
  );

  static const sectionHeader = TextStyle(
    color: SamesoulColors.ink,
    fontSize: 20,
    fontWeight: FontWeight.w800,
    height: 1.25,
  );

  static const cardTitle = TextStyle(
    color: SamesoulColors.ink,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );

  static const rowTitle = TextStyle(
    color: SamesoulColors.ink,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );

  static const rowSubtitle = TextStyle(
    color: SamesoulColors.secondaryInk,
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );

  static const description = TextStyle(
    color: SamesoulColors.secondaryInk,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static const body = TextStyle(
    color: SamesoulColors.ink,
    fontSize: 14.5,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static const groupLabel = TextStyle(
    color: SamesoulColors.secondaryInk,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  static const badge = TextStyle(
    color: Colors.white,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    height: 1.1,
  );
}

enum HomeTheme {
  blue(
    wireKey: 'blue',
    displayName: '晴空暖杏（默认）',
    topTint: Color(0xFFBDD3EE),
    bottomTint: Color(0xFFF5E3CC),
    gradientEndColor: Color(0xFF8AB8EC),
    userBubbleTextColor: Color(0xFF123B66),
    userBubbleBackgroundColor: Color(0xFFD6E9FF),
  ),
  defaultTheme(
    wireKey: 'default',
    displayName: '云雾极简',
    topTint: Color(0xFFD7DDE8),
    bottomTint: Color(0xFFEDEAE4),
    gradientEndColor: Color(0xFFB2B8C4),
    userBubbleTextColor: Color(0xFFFFFFFF),
    userBubbleBackgroundColor: Color(0xFF262B35),
  ),
  pink(
    wireKey: 'pink',
    displayName: '朝霞樱粉',
    topTint: Color(0xFFE8D5E8),
    bottomTint: Color(0xFFF8E6DA),
    gradientEndColor: Color(0xFFE5B4D2),
    userBubbleTextColor: Color(0xFF7D2E5D),
    userBubbleBackgroundColor: Color(0xFFF9E2F0),
  ),
  green(
    wireKey: 'green',
    displayName: '薄荷晨光',
    topTint: Color(0xFFC7E3D8),
    bottomTint: Color(0xFFF4E9D5),
    gradientEndColor: Color(0xFF8ECAA8),
    userBubbleTextColor: Color(0xFF1C5E3C),
    userBubbleBackgroundColor: Color(0xFFD4F0E1),
  ),
  yellow(
    wireKey: 'yellow',
    displayName: '琥珀暖阳',
    topTint: Color(0xFFEADBC4),
    bottomTint: Color(0xFFF9E5C8),
    gradientEndColor: Color(0xFFE6BE7E),
    userBubbleTextColor: Color(0xFF6E470B),
    userBubbleBackgroundColor: Color(0xFFFFECC7),
  ),
  coffee(
    wireKey: 'coffee',
    displayName: '燕麦拿铁',
    topTint: Color(0xFFD9D2CA),
    bottomTint: Color(0xFFEFE2D1),
    gradientEndColor: Color(0xFFC4AF96),
    userBubbleTextColor: Color(0xFF4F381E),
    userBubbleBackgroundColor: Color(0xFFEAE0D3),
  );

  const HomeTheme({
    required this.wireKey,
    required this.displayName,
    required this.topTint,
    required this.bottomTint,
    required this.gradientEndColor,
    required this.userBubbleTextColor,
    required this.userBubbleBackgroundColor,
  });

  final String wireKey;
  final String displayName;
  final Color topTint;
  final Color bottomTint;
  final Color gradientEndColor;
  final Color userBubbleTextColor;
  final Color userBubbleBackgroundColor;

  LinearGradient get canvasGradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.36, 0.74, 1.0],
        colors: [
          topTint,
          Color.lerp(topTint, const Color(0xFFF3F6FB), 0.58)!,
          Color.lerp(bottomTint, const Color(0xFFF8F6F2), 0.52)!,
          bottomTint,
        ],
      );
}

class SamesoulTheme {
  const SamesoulTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: SamesoulColors.brandBlue,
      brightness: Brightness.light,
    ).copyWith(
      primary: SamesoulColors.primary,
      secondary: SamesoulColors.memoryBlue,
      surface: SamesoulColors.solidSurface,
      outline: SamesoulColors.line,
      onSurface: SamesoulColors.ink,
      error: SamesoulColors.danger,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Noto Sans SC',
      colorScheme: scheme,
      scaffoldBackgroundColor: SamesoulColors.skyMid,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: SamesoulColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      dividerColor: SamesoulColors.line,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
