import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trusttag_app/core/strings.dart';
import 'package:trusttag_app/core/theme/app_theme.dart';
import 'package:trusttag_app/core/theme/tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AppTheme and tokens', () {
    test('light theme uses AppColors tokens and zero card elevation', () {
      final theme = AppTheme.light();
      final palette = theme.extension<AppPalette>();

      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, Brightness.light);
      expect(theme.scaffoldBackgroundColor, AppColors.background);
      expect(theme.cardTheme.elevation, 0);
      expect(palette, isNotNull);
      expect(palette!.primary, AppColors.primary);
      expect(palette.surface, AppColors.surface);
      expect(palette.border, AppColors.border);
    });

    test('dark theme uses AppDarkColors tokens and zero card elevation', () {
      final theme = AppTheme.dark();
      final palette = theme.extension<AppPalette>();

      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, AppDarkColors.background);
      expect(theme.cardTheme.elevation, 0);
      expect(palette, isNotNull);
      expect(palette!.primary, AppDarkColors.primary);
      expect(palette.surface, AppDarkColors.surface);
      expect(palette.border, AppDarkColors.border);
    });

    test('theme instances are cached to avoid rebuilding on the UI thread', () {
      expect(identical(AppTheme.light(), AppTheme.light()), isTrue);
      expect(identical(AppTheme.dark(), AppTheme.dark()), isTrue);

      final firstMono = AppTypography.mono(AppColors.textPrimary);
      final secondMono = AppTypography.mono(AppColors.textSecondary);
      expect(firstMono.fontFamily, secondMono.fontFamily);
      expect(firstMono.fontSize, secondMono.fontSize);
      expect(firstMono.color, AppColors.textPrimary);
      expect(secondMono.color, AppColors.textSecondary);
    });

    test('errorForCode maps all documented contract codes to plain messages', () {
      const codes = [
        'unauthenticated',
        'permission-denied',
        'invalid-argument',
        'RETAILER_NOT_AUTHORISED',
        'PRODUCT_NOT_FOUND',
        'SERIAL_FORMAT_INVALID',
        'SERIAL_ALREADY_REGISTERED',
        'PURCHASE_DATE_INVALID',
        'RENEWAL_NOT_ELIGIBLE',
        'ALREADY_PROCESSED',
        'AI_UNAVAILABLE',
        'RATE_LIMITED',
      ];

      final fallback = AppStrings.errorForCode('UNKNOWN_CODE');
      expect(fallback, isNotEmpty);
      for (final code in codes) {
        final message = AppStrings.errorForCode(code);
        expect(message, isNotEmpty);
        expect(message, isNot(equals(fallback)));
      }
    });
  });
}
