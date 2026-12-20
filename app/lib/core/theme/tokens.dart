import 'package:flutter/material.dart';

/// Light-mode colour literals from `docs/05-DESIGN_THEME.md`.
class AppColors {
  const AppColors._();

  static const Color primary = Color(0xFF1F3864);
  static const Color primaryHover = Color(0xFF2F5496);
  static const Color primarySoft = Color(0xFFE6ECF7);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFF6F7F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFD9DDE3);
  static const Color textPrimary = Color(0xFF1B1F24);
  static const Color textSecondary = Color(0xFF4B5563);
  static const Color textTertiary = Color(0xFF6B7280);
  static const Color success = Color(0xFF1E7B4F);
  static const Color successSoft = Color(0xFFE6F4EC);
  static const Color warning = Color(0xFFB45309);
  static const Color warningSoft = Color(0xFFFDF1E1);
  static const Color danger = Color(0xFFB42318);
  static const Color dangerSoft = Color(0xFFFDEAE8);
  static const Color info = Color(0xFF1D5FA8);
  static const Color infoSoft = Color(0xFFE5EFFA);
  static const Color neutralSoft = Color(0xFFECEEF1);
}

/// Dark-mode colour literals from `docs/05-DESIGN_THEME.md` plus high-contrast
/// derived soft/info/onPrimary variants documented in `docs/DECISIONS.md`.
class AppDarkColors {
  const AppDarkColors._();

  static const Color primary = Color(0xFF8FB0E8);
  static const Color primaryHover = Color(0xFFA9C3EE);
  static const Color primarySoft = Color(0xFF1E2B42);
  static const Color onPrimary = Color(0xFF0F1319);
  static const Color background = Color(0xFF0F1319);
  static const Color surface = Color(0xFF171C24);
  static const Color border = Color(0xFF2A313C);
  static const Color textPrimary = Color(0xFFE6E9EE);
  static const Color textSecondary = Color(0xFFB4BBC6);
  static const Color textTertiary = Color(0xFF8D96A3);
  static const Color success = Color(0xFF4CC38A);
  static const Color successSoft = Color(0xFF132D22);
  static const Color warning = Color(0xFFF0A04B);
  static const Color warningSoft = Color(0xFF332312);
  static const Color danger = Color(0xFFF07A70);
  static const Color dangerSoft = Color(0xFF361918);
  static const Color info = Color(0xFF7CB4F0);
  static const Color infoSoft = Color(0xFF16263A);
  static const Color neutralSoft = Color(0xFF232934);
}

/// 8-point spacing scale (dp).
class AppSpace {
  const AppSpace._();

  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
  static const double xxxxl = 64;
}

/// Shape corner radii (dp).
class AppRadius {
  const AppRadius._();

  static const double input = 6;
  static const double card = 8;
  static const double dialog = 12;
  static const double pill = 999;
}

/// Component dimensions and layout breakpoints from `docs/05-DESIGN_THEME.md`.
class AppSizes {
  const AppSizes._();

  static const double borderWidth = 1;
  static const double focusBorderWidth = 2;
  static const double cardElevation = 0;
  static const double dialogElevation = 4;

  static const double buttonMobileHeight = 44;
  static const double buttonDesktopHeight = 40;
  static const double touchTarget = 48;
  static const double inputHeight = 48;

  static const double chipHeight = 24;
  static const double chipDotSize = 6;

  static const double iconDense = 20;
  static const double iconDefault = 24;

  static const double sidebarWidth = 240;
  static const double topBarHeight = 64;
  static const double contentMaxWidth = 1200;
  static const double formSingleMaxWidth = 560;
  static const double dialogMaxWidth = 480;

  static const double compactBreakpoint = 600;
  static const double expandedBreakpoint = 1100;

  static const double swatchHeight = 40;
  static const double skeletonTitleWidth = 180;
  static const double skeletonTitleHeight = 20;
  static const double skeletonLineHeight = 14;
  static const double skeletonChipWidth = 88;
  static const double skeletonChipHeight = 24;
}

/// Theme-aware colour palette exposed via `Theme.of(context).extension<AppPalette>()`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.primary,
    required this.primaryHover,
    required this.primarySoft,
    required this.onPrimary,
    required this.background,
    required this.surface,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
    required this.neutralSoft,
  });

  final Color primary;
  final Color primaryHover;
  final Color primarySoft;
  final Color onPrimary;
  final Color background;
  final Color surface;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color info;
  final Color infoSoft;
  final Color neutralSoft;

  static const AppPalette light = AppPalette(
    primary: AppColors.primary,
    primaryHover: AppColors.primaryHover,
    primarySoft: AppColors.primarySoft,
    onPrimary: AppColors.onPrimary,
    background: AppColors.background,
    surface: AppColors.surface,
    border: AppColors.border,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textTertiary: AppColors.textTertiary,
    success: AppColors.success,
    successSoft: AppColors.successSoft,
    warning: AppColors.warning,
    warningSoft: AppColors.warningSoft,
    danger: AppColors.danger,
    dangerSoft: AppColors.dangerSoft,
    info: AppColors.info,
    infoSoft: AppColors.infoSoft,
    neutralSoft: AppColors.neutralSoft,
  );

  static const AppPalette dark = AppPalette(
    primary: AppDarkColors.primary,
    primaryHover: AppDarkColors.primaryHover,
    primarySoft: AppDarkColors.primarySoft,
    onPrimary: AppDarkColors.onPrimary,
    background: AppDarkColors.background,
    surface: AppDarkColors.surface,
    border: AppDarkColors.border,
    textPrimary: AppDarkColors.textPrimary,
    textSecondary: AppDarkColors.textSecondary,
    textTertiary: AppDarkColors.textTertiary,
    success: AppDarkColors.success,
    successSoft: AppDarkColors.successSoft,
    warning: AppDarkColors.warning,
    warningSoft: AppDarkColors.warningSoft,
    danger: AppDarkColors.danger,
    dangerSoft: AppDarkColors.dangerSoft,
    info: AppDarkColors.info,
    infoSoft: AppDarkColors.infoSoft,
    neutralSoft: AppDarkColors.neutralSoft,
  );

  @override
  AppPalette copyWith({
    Color? primary,
    Color? primaryHover,
    Color? primarySoft,
    Color? onPrimary,
    Color? background,
    Color? surface,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
    Color? info,
    Color? infoSoft,
    Color? neutralSoft,
  }) {
    return AppPalette(
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimary: onPrimary ?? this.onPrimary,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      neutralSoft: neutralSoft ?? this.neutralSoft,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryHover: Color.lerp(primaryHover, other.primaryHover, t) ?? primaryHover,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t) ?? primarySoft,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      background: Color.lerp(background, other.background, t) ?? background,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      border: Color.lerp(border, other.border, t) ?? border,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t) ?? textTertiary,
      success: Color.lerp(success, other.success, t) ?? success,
      successSoft: Color.lerp(successSoft, other.successSoft, t) ?? successSoft,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t) ?? warningSoft,
      danger: Color.lerp(danger, other.danger, t) ?? danger,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t) ?? dangerSoft,
      info: Color.lerp(info, other.info, t) ?? info,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t) ?? infoSoft,
      neutralSoft: Color.lerp(neutralSoft, other.neutralSoft, t) ?? neutralSoft,
    );
  }
}

/// Convenience accessor for TrustTag semantic colours.
extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
