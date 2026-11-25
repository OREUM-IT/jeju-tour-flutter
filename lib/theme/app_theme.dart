import 'package:flutter/material.dart';

import 'tokens.dart';
import 'typography.dart';

/// Material theme built from [OreumTokens] — flat surfaces, no shadows, 1 px
/// `line` rings instead of elevation (the web's "clean travel" look).
ThemeData buildOreumTheme(ThemeChoice choice, {String? languageCode}) {
  final t = OreumTokens.of(choice);
  final brightness = t.isDark ? Brightness.dark : Brightness.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: t.primary,
    onPrimary: Colors.white,
    primaryContainer: t.primaryWeak,
    onPrimaryContainer: t.primaryStrong,
    secondary: t.primaryBright,
    onSecondary: Colors.white,
    secondaryContainer: t.fill,
    onSecondaryContainer: t.fg,
    tertiary: t.success,
    onTertiary: Colors.white,
    tertiaryContainer: t.successWeak,
    onTertiaryContainer: t.success,
    error: t.danger,
    onError: Colors.white,
    errorContainer: t.dangerWeak,
    onErrorContainer: t.danger,
    surface: t.surface,
    onSurface: t.fg,
    onSurfaceVariant: t.fgMuted,
    surfaceContainerLowest: t.surface,
    surfaceContainerLow: t.fillWeak,
    surfaceContainer: t.fillWeak,
    surfaceContainerHigh: t.fill,
    surfaceContainerHighest: t.fill,
    outline: t.line,
    outlineVariant: t.line,
    shadow: Colors.transparent,
    scrim: Colors.black54,
    inverseSurface: t.fg,
    onInverseSurface: t.surface,
    inversePrimary: t.primaryWeak,
    surfaceTint: Colors.transparent,
  );
  final text = OreumType.textTheme(t.fg, t.fgMuted, languageCode: languageCode);
  final ring = BorderSide(color: t.line);
  RoundedRectangleBorder rounded(
    double r, [
    BorderSide side = BorderSide.none,
  ]) => RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(r),
    side: side,
  );
  final labelStyle = OreumType.w(OreumType.label, OreumType.w700);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [t],
    fontFamily: OreumType.family,
    fontFamilyFallback: OreumType.fallback,
    textTheme: text,
    primaryTextTheme: text,
    scaffoldBackgroundColor: t.surface,
    canvasColor: t.surface,
    dividerColor: t.line,
    splashFactory: InkSparkle.splashFactory,
    visualDensity: VisualDensity.standard,
    dividerTheme: DividerThemeData(color: t.line, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: t.surface,
      foregroundColor: t.fg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
      shape: Border(bottom: ring),
    ),
    cardTheme: CardThemeData(
      color: t.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: rounded(OreumRadii.card, ring),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: t.fill,
        disabledForegroundColor: t.fgDisabled,
        textStyle: labelStyle,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: rounded(OreumRadii.md),
        elevation: 0,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        textStyle: labelStyle,
        minimumSize: const Size(48, 48),
        shape: rounded(OreumRadii.md),
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: t.fg,
        side: ring,
        textStyle: labelStyle,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: rounded(OreumRadii.md),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: t.textPrimary,
        textStyle: labelStyle,
        shape: rounded(OreumRadii.sm),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: t.fgMuted),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: t.surface,
      selectedColor: t.primaryWeak,
      disabledColor: t.fill,
      side: ring,
      labelStyle: OreumType.w(
        OreumType.caption,
        OreumType.w600,
      ).copyWith(color: t.fgMuted),
      secondaryLabelStyle: OreumType.w(
        OreumType.caption,
        OreumType.w700,
      ).copyWith(color: t.primaryStrong),
      shape: const StadiumBorder(),
      elevation: 0,
      pressElevation: 0,
      showCheckmark: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: t.surface,
      hintStyle: OreumType.body.copyWith(color: t.fgDisabled),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(OreumRadii.md),
        borderSide: ring,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(OreumRadii.md),
        borderSide: ring,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(OreumRadii.md),
        borderSide: BorderSide(color: t.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(OreumRadii.md),
        borderSide: BorderSide(color: t.danger),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: t.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: t.primaryWeak,
      elevation: 0,
      height: 56,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) =>
            OreumType.w(
              OreumType.micro,
              s.contains(WidgetState.selected)
                  ? OreumType.w700
                  : OreumType.w500,
            ).copyWith(
              color: s.contains(WidgetState.selected)
                  ? t.textPrimary
                  : t.fgSubtle,
            ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: t.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      showDragHandle: true,
      dragHandleColor: t.line,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(OreumRadii.xxl),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: t.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: rounded(OreumRadii.xxl, ring),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: t.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: rounded(OreumRadii.lg, ring),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: t.isDark ? t.fill : OreumTokens.ink,
      contentTextStyle: OreumType.label.copyWith(
        color: t.isDark ? t.fg : Colors.white,
      ),
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      shape: rounded(OreumRadii.md),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: t.primary,
      linearTrackColor: t.fill,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : t.fgDisabled,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? t.primary : t.fill,
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: OreumTokens.ink,
        borderRadius: BorderRadius.circular(OreumRadii.sm),
      ),
      textStyle: OreumType.caption.copyWith(color: Colors.white),
    ),
  );
}
