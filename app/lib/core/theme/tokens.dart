import 'package:flutter/material.dart';

/// Light-mode claymorphism + glassmorphism tokens with subtle neon red boundaries.
class AppColors {
  const AppColors._();

  static const Color primary = Color(0xFFE62E50);
  static const Color primaryBright = Color(0xFFFF5475);
  static const Color primaryDeep = Color(0xFF1E222E);
  static const Color primaryHover = Color(0xFFCC2141);
  static const Color primarySoft = Color(0xFFFDE8EC);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color accentTeal = Color(0xFF0E7478);
  static const Color accentTealSoft = Color(0xFFE0F2F2);
  static const Color accentIndigo = Color(0xFF3E4C9A);
  static const Color accentIndigoSoft = Color(0xFFE7EAFA);
  static const Color background = Color(0xFFEDF0F7);
  static const Color surface = Color(0xFFF9FAFD);
  static const Color surfaceMuted = Color(0xFFEDF1F8);
  static const Color border = Color(0x47E62E50);
  static const Color hairline = Color(0xFFD3DAE6);
  static const Color textPrimary = Color(0xFF181E2A);
  static const Color textSecondary = Color(0xFF535E72);
  static const Color textTertiary = Color(0xFF6E7A8F);
  static const Color success = Color(0xFF127A4E);
  static const Color successSoft = Color(0xFFDFF4EB);
  static const Color warning = Color(0xFFB35E09);
  static const Color warningSoft = Color(0xFFFDF0DF);
  static const Color danger = Color(0xFFC62828);
  static const Color dangerSoft = Color(0xFFFDE8E8);
  static const Color info = Color(0xFF1C5FA8);
  static const Color infoSoft = Color(0xFFE3EEFB);
  static const Color neutralSoft = Color(0xFFE5EAF3);
  static const Color shadow = Color(0x141E2B45);
  static const Color shadowDark = Color(0x221E2B45);
  static const Color highlightLight = Color(0xE6FFFFFF);
  static const Color glassFill = Color(0x38FFFFFF);
  static const Color glassSurface = Color(0xEBFAFBFD);
  static const Color glassBorder = Color(0x52E62E50);
  static const Color neonBorder = Color(0x7AE62E50);
  static const Color neonGlow = Color(0x24E62E50);
  static const Color neonGlowSoft = Color(0x12E62E50);
  static const Color heroOrbLight = Color(0x2EFF2A54);
  static const Color heroOrbTeal = Color(0x263E4C9A);
  static const Color heroOverlay = Color(0x26FFFFFF);
  static const Color heroSubtext = Color(0xCCFFFFFF);
  static const Color badgeOverlay = Color(0xBF181E2A);
  static const Color thumbWashing = Color(0xFFDDE6F7);
  static const Color thumbTv = Color(0xFFD9EEEE);
  static const Color thumbLaptop = Color(0xFFE2DDF6);
  static const Color thumbFridge = Color(0xFFF4E8D8);
}

/// High-contrast obsidian dark mode with vivid crimson neon boundary glows.
class AppDarkColors {
  const AppDarkColors._();

  static const Color primary = Color(0xFFFF2A54);
  static const Color primaryBright = Color(0xFFFF5C7C);
  static const Color primaryDeep = Color(0xFF160B11);
  static const Color primaryHover = Color(0xFFE01E46);
  static const Color primarySoft = Color(0xFF2B141E);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color accentTeal = Color(0xFF56D4D3);
  static const Color accentTealSoft = Color(0xFF142A2C);
  static const Color accentIndigo = Color(0xFF9EA9FA);
  static const Color accentIndigoSoft = Color(0xFF1D223A);
  static const Color background = Color(0xFF0B0D12);
  static const Color surface = Color(0xFF141821);
  static const Color surfaceMuted = Color(0xFF1C212E);
  static const Color border = Color(0x59FF2A54);
  static const Color hairline = Color(0xFF293040);
  static const Color textPrimary = Color(0xFFF5F7FB);
  static const Color textSecondary = Color(0xFFB3BDCE);
  static const Color textTertiary = Color(0xFF8B97AB);
  static const Color success = Color(0xFF4AD696);
  static const Color successSoft = Color(0xFF122C21);
  static const Color warning = Color(0xFFF5A952);
  static const Color warningSoft = Color(0xFF2F2112);
  static const Color danger = Color(0xFFFF6B7A);
  static const Color dangerSoft = Color(0xFF341319);
  static const Color info = Color(0xFF72B0FF);
  static const Color infoSoft = Color(0xFF13253D);
  static const Color neutralSoft = Color(0xFF202635);
  static const Color shadow = Color(0xB3000000);
  static const Color shadowDark = Color(0xD9000000);
  static const Color highlightLight = Color(0x14FFFFFF);
  static const Color glassFill = Color(0x24141821);
  static const Color glassSurface = Color(0xE0141821);
  static const Color glassBorder = Color(0x5CFF335C);
  static const Color neonBorder = Color(0x99FF335C);
  static const Color neonGlow = Color(0x3DFF2A54);
  static const Color neonGlowSoft = Color(0x1CFF2A54);
  static const Color heroOrbLight = Color(0x47FF2A54);
  static const Color heroOrbTeal = Color(0x2E4F5DD8);
  static const Color heroOverlay = Color(0x1FFFFFFF);
  static const Color heroSubtext = Color(0xCCFFFFFF);
  static const Color badgeOverlay = Color(0xD90B0D12);
  static const Color thumbWashing = Color(0xFF1B243A);
  static const Color thumbTv = Color(0xFF14282B);
  static const Color thumbLaptop = Color(0xFF221F3A);
  static const Color thumbFridge = Color(0xFF2C2218);
}

/// 8-point compact spacing scale (dp).
class AppSpace {
  const AppSpace._();

  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 20;
  static const double xxl = 28;
  static const double xxxl = 40;
  static const double xxxxl = 56;
}

/// Bundled claymorphism 3D visual assets.
class AppAssets {
  const AppAssets._();

  static const String shield = 'assets/images/trusttag_shield.webp';
  static const String catWashing = 'assets/images/cat_washing.webp';
  static const String catTv = 'assets/images/cat_tv.webp';
  static const String catLaptop = 'assets/images/cat_laptop.webp';
  static const String catFridge = 'assets/images/cat_fridge.webp';

  static String forCategory(String category) => switch (category) {
        'television' => catTv,
        'laptop' => catLaptop,
        'refrigerator' => catFridge,
        _ => catWashing,
      };
}

/// Compact rounded clay radii (dp).
class AppRadius {
  const AppRadius._();

  static const double input = 14;
  static const double card = 20;
  static const double hero = 22;
  static const double dialog = 22;
  static const double pill = 999;
}

/// Balanced compact component dimensions and responsive grid breakpoints.
class AppSizes {
  const AppSizes._();

  static const double borderWidth = 1;
  static const double clayRimWidth = 1.2;
  static const double neonBorderWidth = 1.2;
  static const double focusBorderWidth = 1.5;
  static const double cardElevation = 0;
  static const double dialogElevation = 2;

  static const double buttonMobileHeight = 42;
  static const double buttonDesktopHeight = 38;
  static const double rolePillHeight = 40;
  static const double touchTarget = 42;
  static const double inputHeight = 44;
  static const double checkboxSize = 20;

  static const double chipHeight = 22;
  static const double chipDotSize = 6;

  static const double iconDense = 16;
  static const double iconDefault = 20;
  static const double iconHero = 24;
  static const double xxxlIcon = 32;
  static const double avatarSize = 32;
  static const double categoryIconBox = 36;
  static const double categoryCardWidth = 84;
  static const double heroShieldSize = 60;
  static const double cardMiniImageSize = 68;
  static const double floatingBadgeSize = 40;
  static const double floatingWideBreakpoint = 860;
  static const double logoBadgeWidth = 28;
  static const double logoBadgeHeight = 22;
  static const double cardThumbHeight = 112;
  static const double cardGridExtent = 248;
  static const double thumbAspectRatio = 16 / 7;

  static const double sidebarWidth = 228;
  static const double topBarHeight = 56;
  static const double contentMaxWidth = 1160;
  static const double formSingleMaxWidth = 420;
  static const double dialogMaxWidth = 440;

  static const double compactBreakpoint = 600;
  static const double twoColBreakpoint = 640;
  static const double threeColBreakpoint = 1000;
  static const double expandedBreakpoint = 1100;
  static const double glassBlurSigma = 12;
  static const double heroOrbLarge = 148;
  static const double heroOrbSmall = 104;

  static const double swatchHeight = 36;
  static const double skeletonTitleWidth = 160;
  static const double skeletonTitleHeight = 18;
  static const double skeletonLineHeight = 12;
  static const double skeletonChipWidth = 80;
  static const double skeletonChipHeight = 22;
}

/// Claymorphism + Glassmorphism + red neon boundary glow decorations.
class AppDecorations {
  const AppDecorations._();

  static List<BoxShadow> neonGlowShadow(AppPalette palette) => [
        BoxShadow(
          color: palette.neonGlow,
          blurRadius: 10,
          spreadRadius: 0,
        ),
        BoxShadow(
          color: palette.neonGlowSoft,
          blurRadius: 18,
          spreadRadius: 0,
        ),
      ];

  static List<BoxShadow> softShadow(AppPalette palette) => [
        BoxShadow(
          color: palette.shadow,
          blurRadius: 12,
          offset: const Offset(0, 5),
        ),
        BoxShadow(
          color: palette.neonGlowSoft,
          blurRadius: 12,
          spreadRadius: 0,
        ),
        BoxShadow(
          color: palette.highlightLight,
          blurRadius: 8,
          offset: const Offset(-2, -2),
        ),
      ];

  static List<BoxShadow> neuShadow(AppPalette palette) => softShadow(palette);

  /// Puffy clay card with subtle dimmed red neon rim & soft ambient halo.
  static BoxDecoration card(AppPalette palette) => BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.surface, palette.surfaceMuted],
        ),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: palette.border,
          width: AppSizes.neonBorderWidth,
        ),
        boxShadow: softShadow(palette),
      );

  /// Dimmed red neon halo wrapper for hero glass cards and primary panels.
  static BoxDecoration neonShell(
    AppPalette palette, {
    double borderRadius = AppRadius.card,
  }) =>
      BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
          ...neonGlowShadow(palette),
        ],
      );

  /// Subtle dimmed neon rim decoration for pills, badges, and status bars.
  static BoxDecoration neonPill(
    AppPalette palette, {
    Color? color,
  }) =>
      BoxDecoration(
        color: color ?? palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: palette.border,
          width: AppSizes.neonBorderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.neonGlowSoft,
            blurRadius: 10,
            spreadRadius: 0,
          ),
        ],
      );

  static BoxDecoration neuSelected(AppPalette palette) => BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.primaryBright, palette.primary],
        ),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: palette.neonBorder,
          width: AppSizes.neonBorderWidth,
        ),
        boxShadow: neonGlowShadow(palette),
      );

  static BoxDecoration neuTile(AppPalette palette) => BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: palette.border,
          width: AppSizes.neonBorderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
          BoxShadow(
            color: palette.neonGlowSoft,
            blurRadius: 10,
            spreadRadius: 0,
          ),
        ],
      );

  static BoxDecoration heroCard(AppPalette palette) => BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.primaryDeep, palette.primary],
        ),
        borderRadius: BorderRadius.circular(AppRadius.hero),
        border: Border.all(
          color: palette.neonBorder,
          width: AppSizes.neonBorderWidth,
        ),
        boxShadow: neonGlowShadow(palette),
      );
}

/// Theme-aware semantic colour palette exposed via `context.palette`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.primary,
    required this.primaryBright,
    required this.primaryDeep,
    required this.primaryHover,
    required this.primarySoft,
    required this.onPrimary,
    required this.accentTeal,
    required this.accentTealSoft,
    required this.accentIndigo,
    required this.accentIndigoSoft,
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.hairline,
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
    required this.shadow,
    required this.shadowDark,
    required this.highlightLight,
    required this.glassFill,
    required this.glassSurface,
    required this.glassBorder,
    required this.neonBorder,
    required this.neonGlow,
    required this.neonGlowSoft,
    required this.heroOrbLight,
    required this.heroOrbTeal,
    required this.heroOverlay,
    required this.heroSubtext,
    required this.badgeOverlay,
    required this.thumbWashing,
    required this.thumbTv,
    required this.thumbLaptop,
    required this.thumbFridge,
  });

  final Color primary;
  final Color primaryBright;
  final Color primaryDeep;
  final Color primaryHover;
  final Color primarySoft;
  final Color onPrimary;
  final Color accentTeal;
  final Color accentTealSoft;
  final Color accentIndigo;
  final Color accentIndigoSoft;
  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color border;
  final Color hairline;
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
  final Color shadow;
  final Color shadowDark;
  final Color highlightLight;
  final Color glassFill;
  final Color glassSurface;
  final Color glassBorder;
  final Color neonBorder;
  final Color neonGlow;
  final Color neonGlowSoft;
  final Color heroOrbLight;
  final Color heroOrbTeal;
  final Color heroOverlay;
  final Color heroSubtext;
  final Color badgeOverlay;
  final Color thumbWashing;
  final Color thumbTv;
  final Color thumbLaptop;
  final Color thumbFridge;

  static const AppPalette light = AppPalette(
    primary: AppColors.primary,
    primaryBright: AppColors.primaryBright,
    primaryDeep: AppColors.primaryDeep,
    primaryHover: AppColors.primaryHover,
    primarySoft: AppColors.primarySoft,
    onPrimary: AppColors.onPrimary,
    accentTeal: AppColors.accentTeal,
    accentTealSoft: AppColors.accentTealSoft,
    accentIndigo: AppColors.accentIndigo,
    accentIndigoSoft: AppColors.accentIndigoSoft,
    background: AppColors.background,
    surface: AppColors.surface,
    surfaceMuted: AppColors.surfaceMuted,
    border: AppColors.border,
    hairline: AppColors.hairline,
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
    shadow: AppColors.shadow,
    shadowDark: AppColors.shadowDark,
    highlightLight: AppColors.highlightLight,
    glassFill: AppColors.glassFill,
    glassSurface: AppColors.glassSurface,
    glassBorder: AppColors.glassBorder,
    neonBorder: AppColors.neonBorder,
    neonGlow: AppColors.neonGlow,
    neonGlowSoft: AppColors.neonGlowSoft,
    heroOrbLight: AppColors.heroOrbLight,
    heroOrbTeal: AppColors.heroOrbTeal,
    heroOverlay: AppColors.heroOverlay,
    heroSubtext: AppColors.heroSubtext,
    badgeOverlay: AppColors.badgeOverlay,
    thumbWashing: AppColors.thumbWashing,
    thumbTv: AppColors.thumbTv,
    thumbLaptop: AppColors.thumbLaptop,
    thumbFridge: AppColors.thumbFridge,
  );

  static const AppPalette dark = AppPalette(
    primary: AppDarkColors.primary,
    primaryBright: AppDarkColors.primaryBright,
    primaryDeep: AppDarkColors.primaryDeep,
    primaryHover: AppDarkColors.primaryHover,
    primarySoft: AppDarkColors.primarySoft,
    onPrimary: AppDarkColors.onPrimary,
    accentTeal: AppDarkColors.accentTeal,
    accentTealSoft: AppDarkColors.accentTealSoft,
    accentIndigo: AppDarkColors.accentIndigo,
    accentIndigoSoft: AppDarkColors.accentIndigoSoft,
    background: AppDarkColors.background,
    surface: AppDarkColors.surface,
    surfaceMuted: AppDarkColors.surfaceMuted,
    border: AppDarkColors.border,
    hairline: AppDarkColors.hairline,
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
    shadow: AppDarkColors.shadow,
    shadowDark: AppDarkColors.shadowDark,
    highlightLight: AppDarkColors.highlightLight,
    glassFill: AppDarkColors.glassFill,
    glassSurface: AppDarkColors.glassSurface,
    glassBorder: AppDarkColors.glassBorder,
    neonBorder: AppDarkColors.neonBorder,
    neonGlow: AppDarkColors.neonGlow,
    neonGlowSoft: AppDarkColors.neonGlowSoft,
    heroOrbLight: AppDarkColors.heroOrbLight,
    heroOrbTeal: AppDarkColors.heroOrbTeal,
    heroOverlay: AppDarkColors.heroOverlay,
    heroSubtext: AppDarkColors.heroSubtext,
    badgeOverlay: AppDarkColors.badgeOverlay,
    thumbWashing: AppDarkColors.thumbWashing,
    thumbTv: AppDarkColors.thumbTv,
    thumbLaptop: AppDarkColors.thumbLaptop,
    thumbFridge: AppDarkColors.thumbFridge,
  );

  @override
  AppPalette copyWith({
    Color? primary,
    Color? primaryBright,
    Color? primaryDeep,
    Color? primaryHover,
    Color? primarySoft,
    Color? onPrimary,
    Color? accentTeal,
    Color? accentTealSoft,
    Color? accentIndigo,
    Color? accentIndigoSoft,
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? border,
    Color? hairline,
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
    Color? shadow,
    Color? shadowDark,
    Color? highlightLight,
    Color? glassFill,
    Color? glassSurface,
    Color? glassBorder,
    Color? neonBorder,
    Color? neonGlow,
    Color? neonGlowSoft,
    Color? heroOrbLight,
    Color? heroOrbTeal,
    Color? heroOverlay,
    Color? heroSubtext,
    Color? badgeOverlay,
    Color? thumbWashing,
    Color? thumbTv,
    Color? thumbLaptop,
    Color? thumbFridge,
  }) {
    return AppPalette(
      primary: primary ?? this.primary,
      primaryBright: primaryBright ?? this.primaryBright,
      primaryDeep: primaryDeep ?? this.primaryDeep,
      primaryHover: primaryHover ?? this.primaryHover,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimary: onPrimary ?? this.onPrimary,
      accentTeal: accentTeal ?? this.accentTeal,
      accentTealSoft: accentTealSoft ?? this.accentTealSoft,
      accentIndigo: accentIndigo ?? this.accentIndigo,
      accentIndigoSoft: accentIndigoSoft ?? this.accentIndigoSoft,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      border: border ?? this.border,
      hairline: hairline ?? this.hairline,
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
      shadow: shadow ?? this.shadow,
      shadowDark: shadowDark ?? this.shadowDark,
      highlightLight: highlightLight ?? this.highlightLight,
      glassFill: glassFill ?? this.glassFill,
      glassSurface: glassSurface ?? this.glassSurface,
      glassBorder: glassBorder ?? this.glassBorder,
      neonBorder: neonBorder ?? this.neonBorder,
      neonGlow: neonGlow ?? this.neonGlow,
      neonGlowSoft: neonGlowSoft ?? this.neonGlowSoft,
      heroOrbLight: heroOrbLight ?? this.heroOrbLight,
      heroOrbTeal: heroOrbTeal ?? this.heroOrbTeal,
      heroOverlay: heroOverlay ?? this.heroOverlay,
      heroSubtext: heroSubtext ?? this.heroSubtext,
      badgeOverlay: badgeOverlay ?? this.badgeOverlay,
      thumbWashing: thumbWashing ?? this.thumbWashing,
      thumbTv: thumbTv ?? this.thumbTv,
      thumbLaptop: thumbLaptop ?? this.thumbLaptop,
      thumbFridge: thumbFridge ?? this.thumbFridge,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryBright:
          Color.lerp(primaryBright, other.primaryBright, t) ?? primaryBright,
      primaryDeep: Color.lerp(primaryDeep, other.primaryDeep, t) ?? primaryDeep,
      primaryHover:
          Color.lerp(primaryHover, other.primaryHover, t) ?? primaryHover,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t) ?? primarySoft,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      accentTeal: Color.lerp(accentTeal, other.accentTeal, t) ?? accentTeal,
      accentTealSoft:
          Color.lerp(accentTealSoft, other.accentTealSoft, t) ?? accentTealSoft,
      accentIndigo:
          Color.lerp(accentIndigo, other.accentIndigo, t) ?? accentIndigo,
      accentIndigoSoft: Color.lerp(accentIndigoSoft, other.accentIndigoSoft, t) ??
          accentIndigoSoft,
      background: Color.lerp(background, other.background, t) ?? background,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceMuted:
          Color.lerp(surfaceMuted, other.surfaceMuted, t) ?? surfaceMuted,
      border: Color.lerp(border, other.border, t) ?? border,
      hairline: Color.lerp(hairline, other.hairline, t) ?? hairline,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textTertiary:
          Color.lerp(textTertiary, other.textTertiary, t) ?? textTertiary,
      success: Color.lerp(success, other.success, t) ?? success,
      successSoft: Color.lerp(successSoft, other.successSoft, t) ?? successSoft,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t) ?? warningSoft,
      danger: Color.lerp(danger, other.danger, t) ?? danger,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t) ?? dangerSoft,
      info: Color.lerp(info, other.info, t) ?? info,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t) ?? infoSoft,
      neutralSoft: Color.lerp(neutralSoft, other.neutralSoft, t) ?? neutralSoft,
      shadow: Color.lerp(shadow, other.shadow, t) ?? shadow,
      shadowDark: Color.lerp(shadowDark, other.shadowDark, t) ?? shadowDark,
      highlightLight:
          Color.lerp(highlightLight, other.highlightLight, t) ?? highlightLight,
      glassFill: Color.lerp(glassFill, other.glassFill, t) ?? glassFill,
      glassSurface:
          Color.lerp(glassSurface, other.glassSurface, t) ?? glassSurface,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t) ?? glassBorder,
      neonBorder: Color.lerp(neonBorder, other.neonBorder, t) ?? neonBorder,
      neonGlow: Color.lerp(neonGlow, other.neonGlow, t) ?? neonGlow,
      neonGlowSoft:
          Color.lerp(neonGlowSoft, other.neonGlowSoft, t) ?? neonGlowSoft,
      heroOrbLight:
          Color.lerp(heroOrbLight, other.heroOrbLight, t) ?? heroOrbLight,
      heroOrbTeal: Color.lerp(heroOrbTeal, other.heroOrbTeal, t) ?? heroOrbTeal,
      heroOverlay: Color.lerp(heroOverlay, other.heroOverlay, t) ?? heroOverlay,
      heroSubtext: Color.lerp(heroSubtext, other.heroSubtext, t) ?? heroSubtext,
      badgeOverlay:
          Color.lerp(badgeOverlay, other.badgeOverlay, t) ?? badgeOverlay,
      thumbWashing:
          Color.lerp(thumbWashing, other.thumbWashing, t) ?? thumbWashing,
      thumbTv: Color.lerp(thumbTv, other.thumbTv, t) ?? thumbTv,
      thumbLaptop: Color.lerp(thumbLaptop, other.thumbLaptop, t) ?? thumbLaptop,
      thumbFridge: Color.lerp(thumbFridge, other.thumbFridge, t) ?? thumbFridge,
    );
  }
}

/// Convenience accessor for TrustTag semantic colours.
extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
