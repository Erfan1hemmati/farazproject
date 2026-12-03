import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

class AppTheme {
  static const String fontFamily = 'Yekan';

  static ThemeData light() => _build(Brightness.light, AppColorsX.light);

  static ThemeData dark() => _build(Brightness.dark, AppColorsX.dark);

  static ThemeData _build(Brightness brightness, AppColorsX c) {
    final isDark = brightness == Brightness.dark;
    final base = ColorScheme.fromSeed(
      seedColor: BrandColors.blue,
      brightness: brightness,
      primary: c.primary,
      secondary: c.accentBlue,
      surface: c.surface,
      error: c.error,
    ).copyWith(
      primary: c.primary,
      secondary: c.accentBlue,
      tertiary: c.electric,
      surface: c.surface,
      onSurface: c.textPrimary,
      onPrimary: Colors.white,
      outline: c.border,
      error: c.error,
      surfaceContainerHighest: c.surfaceAlt,
    );

    final text = _textTheme(c);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      colorScheme: base,
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      extensions: [c],
      textTheme: text,
      primaryTextTheme: text,
      iconTheme: IconThemeData(color: c.textSecondary, size: 22),
      dividerTheme: DividerThemeData(color: c.divider, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        scrolledUnderElevation: 0,
        systemOverlayStyle:
            isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        iconTheme: IconThemeData(color: c.textPrimary),
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: c.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.r22),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surfaceAlt,
        selectedColor: c.primary.withValues(alpha: 0.14),
        side: BorderSide(color: c.border),
        labelStyle: text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? c.surfaceAlt : Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: text.bodyMedium?.copyWith(color: c.textTertiary),
        labelStyle: text.bodySmall?.copyWith(color: c.textSecondary),
        prefixIconColor: c.textTertiary,
        suffixIconColor: c.textTertiary,
        border: OutlineInputBorder(
          borderRadius: AppRadius.r16,
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.r16,
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.r16,
          borderSide: BorderSide(color: c.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadius.r16,
          borderSide: BorderSide(color: c.error),
        ),
        errorStyle: text.bodySmall?.copyWith(color: c.error),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.r16),
          textStyle: const TextStyle(
              fontFamily: fontFamily,
              fontWeight: FontWeight.w700,
              fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.textPrimary,
          minimumSize: const Size.fromHeight(52),
          side: BorderSide(color: c.border),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.r16),
          textStyle: const TextStyle(
              fontFamily: fontFamily,
              fontWeight: FontWeight.w600,
              fontSize: 14),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.primary,
          textStyle: const TextStyle(
              fontFamily: fontFamily,
              fontWeight: FontWeight.w600,
              fontSize: 14),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? c.surfaceAlt : BrandColors.navy,
        contentTextStyle: const TextStyle(
            fontFamily: fontFamily, color: Colors.white, fontSize: 13),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.r16),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: c.border,
        shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.r28),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.primary,
        unselectedLabelColor: c.textTertiary,
        labelStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w700,
            fontSize: 13.5),
        unselectedLabelStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w500,
            fontSize: 13.5),
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(color: c.primary, width: 2.4),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ),
      progressIndicatorTheme:
          ProgressIndicatorThemeData(color: c.primary, linearMinHeight: 4),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.white : c.textTertiary),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? c.primary : c.border),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.primary.withValues(alpha: 0.12),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(
              fontFamily: fontFamily,
              fontSize: 10.5,
              fontWeight: FontWeight.w600),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.textSecondary,
        textColor: c.textPrimary,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.r16),
      ),
    );
  }

  static TextTheme _textTheme(AppColorsX c) {
    TextStyle t(double size, FontWeight weight,
            {double? height, Color? color, double? spacing}) =>
        TextStyle(
          fontFamily: fontFamily,
          fontSize: size,
          fontWeight: weight,
          height: height ?? 1.45,
          color: color ?? c.textPrimary,
          letterSpacing: spacing,
        );

    return TextTheme(
      displayLarge: t(40, FontWeight.w800, height: 1.2),
      displayMedium: t(34, FontWeight.w800, height: 1.2),
      displaySmall: t(28, FontWeight.w800, height: 1.25),
      headlineLarge: t(26, FontWeight.w800, height: 1.3),
      headlineMedium: t(23, FontWeight.w800, height: 1.3),
      headlineSmall: t(20, FontWeight.w700, height: 1.35),
      titleLarge: t(18, FontWeight.w700, height: 1.35),
      titleMedium: t(15.5, FontWeight.w600, height: 1.4),
      titleSmall: t(14, FontWeight.w600, height: 1.4),
      bodyLarge: t(15, FontWeight.w400, height: 1.75),
      bodyMedium: t(13.5, FontWeight.w400, height: 1.7),
      bodySmall: t(12, FontWeight.w400, height: 1.6, color: c.textSecondary),
      labelLarge: t(14, FontWeight.w600),
      labelMedium: t(12, FontWeight.w600, color: c.textSecondary),
      labelSmall: t(11, FontWeight.w500, color: c.textTertiary),
    );
  }
}
