import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:faraz/core/theme/app_colors.dart';
import 'package:faraz/core/theme/app_theme.dart';

void main() {
  test('light and dark themes are independently defined', () {
    final light = AppTheme.light();
    final dark = AppTheme.dark();
    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    expect(light.extension<AppColorsX>()!.background,
        isNot(dark.extension<AppColorsX>()!.background));
  });

  test('Persian font family is applied to text theme', () {
    final theme = AppTheme.light();
    expect(theme.textTheme.bodyMedium?.fontFamily, 'Yekan');
    expect(theme.textTheme.headlineLarge?.fontFamily, 'Yekan');
  });

  test('brand colors retain the approved values', () {
    expect(BrandColors.blue, const Color(0xFF246BFE));
    expect(BrandColors.electric, const Color(0xFF13B9FF));
    expect(BrandColors.accentBlue, const Color(0xFF2F7BFF));
    expect(BrandColors.skyBlue, const Color(0xFF35C2FF));
  });

  test('dark theme uses a neutral true-black background', () {
    final dark = AppTheme.dark().extension<AppColorsX>()!;
    expect(dark.background, const Color(0xFF000000));
    expect(dark.surface, const Color(0xFF121212));
    expect(dark.border, const Color(0xFF27272A));
    expect(dark.heroGradient, isNot(contains(const Color(0xFF7857FF))));
  });
}
