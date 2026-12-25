import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'tokens.dart';

/// Typography styles matching `docs/05-DESIGN_THEME.md` section 4.
/// Base styles are cached once so widget rebuilds do not repeatedly invoke
/// `GoogleFonts` font lookups on the UI thread.
class AppTypography {
  const AppTypography._();

  static TextStyle? _displayBase;
  static TextStyle? _titleBase;
  static TextStyle? _headingBase;
  static TextStyle? _bodyBase;
  static TextStyle? _bodySmallBase;
  static TextStyle? _labelBase;
  static TextStyle? _captionBase;
  static TextStyle? _chipLabelBase;
  static TextStyle? _monoBase;

  static TextStyle display(Color color) =>
      (_displayBase ??= GoogleFonts.ibmPlexSans(
        fontSize: 28,
        height: 36 / 28,
        fontWeight: FontWeight.w600,
      ))
          .copyWith(color: color);

  static TextStyle title(Color color) =>
      (_titleBase ??= GoogleFonts.ibmPlexSans(
        fontSize: 22,
        height: 28 / 22,
        fontWeight: FontWeight.w600,
      ))
          .copyWith(color: color);

  static TextStyle heading(Color color) =>
      (_headingBase ??= GoogleFonts.ibmPlexSans(
        fontSize: 18,
        height: 24 / 18,
        fontWeight: FontWeight.w600,
      ))
          .copyWith(color: color);

  static TextStyle body(Color color) =>
      (_bodyBase ??= GoogleFonts.ibmPlexSans(
        fontSize: 16,
        height: 24 / 16,
        fontWeight: FontWeight.w400,
      ))
          .copyWith(color: color);

  static TextStyle bodySmall(Color color) =>
      (_bodySmallBase ??= GoogleFonts.ibmPlexSans(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w400,
      ))
          .copyWith(color: color);

  static TextStyle label(Color color) =>
      (_labelBase ??= GoogleFonts.ibmPlexSans(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w500,
      ))
          .copyWith(color: color);

  static TextStyle caption(Color color) =>
      (_captionBase ??= GoogleFonts.ibmPlexSans(
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w400,
      ))
          .copyWith(color: color);

  static TextStyle chipLabel(Color color) =>
      (_chipLabelBase ??= GoogleFonts.ibmPlexSans(
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w500,
      ))
          .copyWith(color: color);

  static TextStyle mono(Color color) =>
      (_monoBase ??= GoogleFonts.ibmPlexMono(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w500,
      ))
          .copyWith(color: color);

  static TextTheme textTheme(AppPalette palette) {
    return TextTheme(
      displayLarge: display(palette.textPrimary),
      displayMedium: display(palette.textPrimary),
      displaySmall: title(palette.textPrimary),
      headlineLarge: display(palette.textPrimary),
      headlineMedium: title(palette.textPrimary),
      headlineSmall: heading(palette.textPrimary),
      titleLarge: title(palette.textPrimary),
      titleMedium: heading(palette.textPrimary),
      titleSmall: label(palette.textPrimary),
      bodyLarge: body(palette.textPrimary),
      bodyMedium: bodySmall(palette.textSecondary),
      bodySmall: caption(palette.textTertiary),
      labelLarge: label(palette.textPrimary),
      labelMedium: chipLabel(palette.textSecondary),
      labelSmall: caption(palette.textTertiary),
    );
  }
}

/// Light and dark `ThemeData` built lazily and strictly from `AppPalette` tokens.
class AppTheme {
  const AppTheme._();

  static ThemeData? _lightTheme;
  static ThemeData? _darkTheme;

  static ThemeData light() =>
      _lightTheme ??= _build(Brightness.light, AppPalette.light);

  static ThemeData dark() =>
      _darkTheme ??= _build(Brightness.dark, AppPalette.dark);

  static ThemeData _build(Brightness brightness, AppPalette palette) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.primary,
      onPrimary: palette.onPrimary,
      primaryContainer: palette.primarySoft,
      onPrimaryContainer: palette.primary,
      secondary: palette.primaryHover,
      onSecondary: palette.onPrimary,
      secondaryContainer: palette.primarySoft,
      onSecondaryContainer: palette.textPrimary,
      error: palette.danger,
      onError: palette.onPrimary,
      errorContainer: palette.dangerSoft,
      onErrorContainer: palette.danger,
      surface: palette.surface,
      onSurface: palette.textPrimary,
      onSurfaceVariant: palette.textSecondary,
      outline: palette.border,
      outlineVariant: palette.border,
      surfaceContainerLowest: palette.background,
      surfaceContainerLow: palette.background,
      surfaceContainer: palette.surface,
      surfaceContainerHigh: palette.neutralSoft,
      surfaceContainerHighest: palette.neutralSoft,
    );

    final textTheme = AppTypography.textTheme(palette);

    return ThemeData(
      useMaterial3: true,
      visualDensity: VisualDensity.standard,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surface,
        foregroundColor: palette.textPrimary,
        elevation: AppSizes.cardElevation,
        scrolledUnderElevation: AppSizes.cardElevation,
        centerTitle: false,
        titleTextStyle: AppTypography.title(palette.textPrimary),
        shape: Border(
          bottom: BorderSide(
            color: palette.border,
            width: AppSizes.borderWidth,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: AppSizes.cardElevation,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(
            color: palette.border,
            width: AppSizes.borderWidth,
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: AppSizes.borderWidth,
        space: AppSizes.borderWidth,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceMuted,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.m,
          vertical: AppSpace.m,
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: AppSizes.touchTarget,
          minHeight: AppSizes.inputHeight,
        ),
        labelStyle: AppTypography.label(palette.textSecondary),
        hintStyle: AppTypography.bodySmall(palette.textTertiary),
        errorStyle: AppTypography.caption(palette.danger),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(
            color: palette.border,
            width: AppSizes.neonBorderWidth,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(
            color: palette.border,
            width: AppSizes.neonBorderWidth,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(
            color: palette.neonBorder,
            width: AppSizes.focusBorderWidth,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(
            color: palette.danger,
            width: AppSizes.borderWidth,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(
            color: palette.danger,
            width: AppSizes.focusBorderWidth,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          disabledBackgroundColor: palette.neutralSoft,
          disabledForegroundColor: palette.textTertiary,
          minimumSize: const Size(0, AppSizes.buttonDesktopHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
          textStyle: AppTypography.label(palette.onPrimary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          elevation: AppSizes.cardElevation,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: palette.surface,
          foregroundColor: palette.textPrimary,
          minimumSize: const Size(0, AppSizes.buttonDesktopHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
          textStyle: AppTypography.label(palette.textPrimary),
          side: BorderSide(
            color: palette.border,
            width: AppSizes.neonBorderWidth,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? palette.textPrimary : palette.textSecondary,
            size: AppSizes.iconDefault,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return AppTypography.chipLabel(
            selected ? palette.textPrimary : palette.textSecondary,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.surfaceMuted,
        selectedColor: palette.textPrimary,
        labelStyle: AppTypography.label(palette.textPrimary),
        secondaryLabelStyle: AppTypography.label(palette.background),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        showCheckmark: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        elevation: AppSizes.dialogElevation,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
          side: BorderSide(
            color: palette.border,
            width: AppSizes.neonBorderWidth,
          ),
        ),
      ),
    );
  }
}
