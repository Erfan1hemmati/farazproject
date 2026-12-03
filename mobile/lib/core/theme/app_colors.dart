import 'package:flutter/material.dart';

/// Brand palette — single source of truth.
///
/// The accent family is blue-only (no violet/purple). Dark surfaces are neutral
/// black/greys so the app reads as a true-black theme instead of navy-violet.
class BrandColors {
  static const navy = Color(0xFF07132F);
  static const navySecondary = Color(0xFF0B1E46);
  static const deepBackground = Color(0xFF000000);
  static const blue = Color(0xFF246BFE);
  static const electric = Color(0xFF13B9FF);
  static const accentBlue = Color(0xFF2F7BFF);
  static const skyBlue = Color(0xFF35C2FF);
  static const lightSurface = Color(0xFFF4F7FF);
  static const cardWhite = Color(0xFFFFFFFF);
  static const textDark = Color(0xFF152343);
  static const textSecondary = Color(0xFF8491AC);
  static const success = Color(0xFF19B985);
  static const warning = Color(0xFFFFB547);
  static const error = Color(0xFFF15B72);

  static const blueGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [blue, accentBlue],
  );

  static const electricGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [electric, blue, accentBlue],
  );

  static const coolGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [skyBlue, accentBlue, blue],
  );
}

/// Semantic colors that differ per brightness. Accessed with `context.colors`.
@immutable
class AppColorsX extends ThemeExtension<AppColorsX> {
  const AppColorsX({
    required this.background,
    required this.backgroundAlt,
    required this.surface,
    required this.surfaceAlt,
    required this.card,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.border,
    required this.divider,
    required this.glow,
    required this.primary,
    required this.electric,
    required this.accentBlue,
    required this.success,
    required this.warning,
    required this.error,
    required this.heroGradient,
    required this.isDark,
  });

  final Color background;
  final Color backgroundAlt;
  final Color surface;
  final Color surfaceAlt;
  final Color card;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color border;
  final Color divider;
  final Color glow;
  final Color primary;
  final Color electric;
  final Color accentBlue;
  final Color success;
  final Color warning;
  final Color error;
  final List<Color> heroGradient;
  final bool isDark;

  static const light = AppColorsX(
    background: Color(0xFFF6F7FB),
    backgroundAlt: Color(0xFFEEF1F7),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF1F4FA),
    card: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF152343),
    textSecondary: Color(0xFF5C6987),
    textTertiary: Color(0xFF8491AC),
    border: Color(0xFFE2E7F0),
    divider: Color(0xFFEDF0F7),
    glow: Color(0x33246BFE),
    primary: BrandColors.blue,
    electric: Color(0xFF0AA5E8),
    accentBlue: BrandColors.accentBlue,
    success: BrandColors.success,
    warning: BrandColors.warning,
    error: BrandColors.error,
    heroGradient: [BrandColors.blue, BrandColors.accentBlue],
    isDark: false,
  );

  static const dark = AppColorsX(
    background: Color(0xFF000000),
    backgroundAlt: Color(0xFF09090B),
    surface: Color(0xFF121212),
    surfaceAlt: Color(0xFF18181B),
    card: Color(0xFF111113),
    textPrimary: Color(0xFFFAFAFA),
    textSecondary: Color(0xFFA1A1AA),
    textTertiary: Color(0xFF71717A),
    border: Color(0xFF27272A),
    divider: Color(0xFF1F1F23),
    glow: Color(0x4413B9FF),
    primary: Color(0xFF4C8DFF),
    electric: BrandColors.electric,
    accentBlue: Color(0xFF5B9BFF),
    success: Color(0xFF2FD5A0),
    warning: BrandColors.warning,
    error: Color(0xFFFF7186),
    heroGradient: [Color(0xFF0B3FA8), BrandColors.blue],
    isDark: true,
  );

  @override
  AppColorsX copyWith({
    Color? background,
    Color? backgroundAlt,
    Color? surface,
    Color? surfaceAlt,
    Color? card,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? border,
    Color? divider,
    Color? glow,
    Color? primary,
    Color? electric,
    Color? accentBlue,
    Color? success,
    Color? warning,
    Color? error,
    List<Color>? heroGradient,
    bool? isDark,
  }) {
    return AppColorsX(
      background: background ?? this.background,
      backgroundAlt: backgroundAlt ?? this.backgroundAlt,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      card: card ?? this.card,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      border: border ?? this.border,
      divider: divider ?? this.divider,
      glow: glow ?? this.glow,
      primary: primary ?? this.primary,
      electric: electric ?? this.electric,
      accentBlue: accentBlue ?? this.accentBlue,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      heroGradient: heroGradient ?? this.heroGradient,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  AppColorsX lerp(ThemeExtension<AppColorsX>? other, double t) {
    if (other is! AppColorsX) return this;
    return t < 0.5 ? this : other;
  }
}

extension AppColorsContext on BuildContext {
  AppColorsX get colors =>
      Theme.of(this).extension<AppColorsX>() ?? AppColorsX.light;
}
