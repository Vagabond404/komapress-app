import 'package:flutter/material.dart';

class EinkPalette {
  final bool night;
  final double warmth; // 0.0 = pure white, 0.15 = crisp Carta, 1.0 = warm sepia

  const EinkPalette({required this.night, required this.warmth});

  Color get paper {
    if (night) return const Color(0xFF161615);
    return Color.lerp(const Color(0xFFFCFCFA), const Color(0xFFEDE2C8), warmth)!;
  }

  Color get paperBright {
    if (night) return const Color(0xFF20201E);
    return Color.lerp(const Color(0xFFFFFFFF), const Color(0xFFF6EFE0), warmth)!;
  }

  Color get paperDim {
    if (night) return const Color(0xFF282825);
    return Color.lerp(const Color(0xFFF1F1EE), const Color(0xFFE3D5B8), warmth)!;
  }

  Color get paperDeep {
    if (night) return const Color(0xFF343430);
    return Color.lerp(const Color(0xFFE4E4E0), const Color(0xFFD4C4A3), warmth)!;
  }

  Color get ink => night ? const Color(0xFFEBE9E2) : const Color(0xFF161615);
  Color get inkSoft => night ? const Color(0xFFC2BFB6) : const Color(0xFF3B3934);
  Color get inkMuted => night ? const Color(0xFF8E8B82) : const Color(0xFF6B675E);
  Color get rule => night ? const Color(0xFF3E3E39) : const Color(0xFFCFCAC0);
  Color get stampRed => night ? const Color(0xFFE06C5A) : const Color(0xFFA83222);
  Color get stampGreen => night ? const Color(0xFF63B380) : const Color(0xFF2A5B3C);

  static EinkPalette of(BuildContext context) {
    final ext = Theme.of(context).extension<EinkThemeExtension>();
    return ext?.palette ?? const EinkPalette(night: false, warmth: 0.15);
  }
}

class EinkThemeExtension extends ThemeExtension<EinkThemeExtension> {
  final EinkPalette palette;
  const EinkThemeExtension(this.palette);

  @override
  EinkThemeExtension copyWith({EinkPalette? palette}) =>
      EinkThemeExtension(palette ?? this.palette);

  @override
  EinkThemeExtension lerp(ThemeExtension<EinkThemeExtension>? other, double t) {
    if (other is! EinkThemeExtension) return this;
    return t < 0.5 ? this : other;
  }
}

// Keep static defaults for places without context
class EinkColors {
  static const Color paper = Color(0xFFF9F8F5);
  static const Color paperBright = Color(0xFFFFFFFF);
  static const Color paperDim = Color(0xFFEFEFEA);
  static const Color paperDeep = Color(0xFFE2E1DA);
  static const Color ink = Color(0xFF161615);
  static const Color inkSoft = Color(0xFF3B3934);
  static const Color inkMuted = Color(0xFF6B675E);
  static const Color rule = Color(0xFFCFCAC0);
  static const Color stampRed = Color(0xFFA83222);
  static const Color stampGreen = Color(0xFF2A5B3C);
}

class _InstantPageTransitionsBuilder extends PageTransitionsBuilder {
  const _InstantPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}

ThemeData buildEinkTheme({bool night = false, double warmth = 0.15}) {
  final p = EinkPalette(night: night, warmth: warmth);
  return ThemeData(
    useMaterial3: true,
    brightness: night ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: p.paper,
    canvasColor: p.paper,
    splashFactory: NoSplash.splashFactory,
    highlightColor: p.paperDeep,
    hoverColor: p.paperDim,
    focusColor: p.paperDeep,
    extensions: [EinkThemeExtension(p)],
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _InstantPageTransitionsBuilder(),
        TargetPlatform.iOS: _InstantPageTransitionsBuilder(),
        TargetPlatform.linux: _InstantPageTransitionsBuilder(),
      },
    ),
    colorScheme: ColorScheme(
      brightness: night ? Brightness.dark : Brightness.light,
      primary: p.ink,
      onPrimary: p.paperBright,
      secondary: p.inkSoft,
      onSecondary: p.paperBright,
      surface: p.paperBright,
      onSurface: p.ink,
      error: p.stampRed,
      onError: p.paperBright,
      outline: p.rule,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.paperBright,
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: p.ink,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      shape: Border(bottom: BorderSide(color: p.ink, width: 1.5)),
    ),
    cardTheme: CardThemeData(
      color: p.paperBright,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(2)),
        side: BorderSide(color: p.rule, width: 1),
      ),
    ),
    dividerTheme: DividerThemeData(color: p.rule, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.paper,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(2)),
        borderSide: BorderSide(color: p.rule, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(2)),
        borderSide: BorderSide(color: p.rule, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(2)),
        borderSide: BorderSide(color: p.ink, width: 1.5),
      ),
      labelStyle: TextStyle(color: p.inkMuted, fontSize: 13),
      hintStyle: TextStyle(color: p.inkMuted, fontSize: 13),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.ink,
        foregroundColor: p.paperBright,
        elevation: 0,
        shadowColor: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(2)),
          side: BorderSide(color: p.ink, width: 1),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: p.paperBright,
        foregroundColor: p.ink,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(2)),
          side: BorderSide(color: p.ink, width: 1),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.paperBright,
      indicatorColor: p.paperDim,
      elevation: 0,
      height: 62,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(color: p.ink, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    ),
  );
}
