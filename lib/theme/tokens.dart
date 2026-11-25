import 'package:flutter/material.dart';

import '../models/categories.dart' show BadgeTone;

/// 화면 모드 — 화이트 · 블랙 · 한라봉 (client/lib/theme.ts ThemeChoice).
enum ThemeChoice {
  light,
  dark,
  orange;

  /// i18n key shown in the theme switch.
  String get label => switch (this) {
    ThemeChoice.light => '화이트',
    ThemeChoice.dark => '블랙',
    ThemeChoice.orange => '한라봉',
  };

  bool get isDark => this == ThemeChoice.dark;

  /// readTheme — unknown/legacy values (incl. 'system') become orange.
  static ThemeChoice parse(Object? v) => switch (v) {
    'light' => ThemeChoice.light,
    'dark' => ThemeChoice.dark,
    _ => ThemeChoice.orange,
  };
}

/// Design tokens copied from the web index.html `--c-*` variables.
///
/// | token | light | dark | orange |
/// The dark theme keeps the light `primary` (button fill) for white-text
/// contrast; orange keeps light values except fill/line/primary*.
@immutable
class OreumTokens extends ThemeExtension<OreumTokens> {
  const OreumTokens({
    required this.choice,
    required this.surface,
    required this.fill,
    required this.fillWeak,
    required this.line,
    required this.fg,
    required this.fgMuted,
    required this.fgSubtle,
    required this.fgDisabled,
    required this.primary,
    required this.primaryStrong,
    required this.primaryBright,
    required this.primaryWeak,
    required this.success,
    required this.successWeak,
    required this.danger,
    required this.dangerWeak,
    required this.warning,
    required this.warningWeak,
  });

  final ThemeChoice choice;
  final Color surface;
  final Color fill;
  final Color fillWeak;
  final Color line;
  final Color fg;
  final Color fgMuted;
  final Color fgSubtle;
  final Color fgDisabled;
  final Color primary;
  final Color primaryStrong;
  final Color primaryBright;
  final Color primaryWeak;
  final Color success;
  final Color successWeak;
  final Color danger;
  final Color dangerWeak;
  final Color warning;
  final Color warningWeak;

  /// Tailwind `ink` — #191F28 in every theme.
  static const ink = Color(0xFF191F28);

  bool get isDark => choice.isDark;

  /// `.text-primary` — on dark surfaces blue text uses primary-bright.
  Color get textPrimary => isDark ? primaryBright : primary;

  /// Status/navigation bar colour (index.html meta theme-color).
  Color get systemBar =>
      isDark ? const Color(0xFF16171A) : const Color(0xFFFFFFFF);

  /// `:root` (화이트).
  static const light = OreumTokens(
    choice: ThemeChoice.light,
    surface: Color(0xFFFFFFFF),
    fill: Color(0xFFF2F4F6),
    fillWeak: Color(0xFFF9FAFB),
    line: Color(0xFFE5E8EB),
    fg: Color(0xFF191F28),
    fgMuted: Color(0xFF4E5968),
    fgSubtle: Color(0xFF6B7684),
    fgDisabled: Color(0xFF8B95A1),
    primary: Color(0xFF1D6CE3),
    primaryStrong: Color(0xFF1B64DA),
    primaryBright: Color(0xFF3182F6),
    primaryWeak: Color(0xFFE8F3FF),
    success: Color(0xFF15803D),
    successWeak: Color(0xFFE6F6EC),
    danger: Color(0xFFC62828),
    dangerWeak: Color(0xFFFDECEC),
    warning: Color(0xFFB45309),
    warningWeak: Color(0xFFFEF3E2),
  );

  /// `:root[data-theme="dark"]` (블랙).
  static const dark = OreumTokens(
    choice: ThemeChoice.dark,
    surface: Color(0xFF16171A),
    fill: Color(0xFF24262B),
    fillWeak: Color(0xFF0B0C0E),
    line: Color(0xFF2F3238),
    fg: Color(0xFFF2F4F6),
    fgMuted: Color(0xFFC4CAD3),
    fgSubtle: Color(0xFF9AA3AE),
    fgDisabled: Color(0xFF6B7684),
    primary: Color(0xFF1D6CE3),
    primaryStrong: Color(0xFF8CBCFF),
    primaryBright: Color(0xFF4C94FF),
    primaryWeak: Color(0xFF13284A),
    success: Color(0xFF6ED696),
    successWeak: Color(0xFF10301F),
    danger: Color(0xFFFF7B72),
    dangerWeak: Color(0xFF3A1D22),
    warning: Color(0xFFF0A33A),
    warningWeak: Color(0xFF3A2C12),
  );

  /// `:root[data-theme="orange"]` (한라봉, default).
  static const orange = OreumTokens(
    choice: ThemeChoice.orange,
    surface: Color(0xFFFFFFFF),
    fill: Color(0xFFFFDCBE),
    fillWeak: Color(0xFFFFEAD6),
    line: Color(0xFFFAC498),
    fg: Color(0xFF191F28),
    fgMuted: Color(0xFF4E5968),
    fgSubtle: Color(0xFF6B7684),
    fgDisabled: Color(0xFF8B95A1),
    primary: Color(0xFFE04C00),
    primaryStrong: Color(0xFFB03400),
    primaryBright: Color(0xFFF05C00),
    primaryWeak: Color(0xFFFFCEA8),
    success: Color(0xFF15803D),
    successWeak: Color(0xFFE6F6EC),
    danger: Color(0xFFC62828),
    dangerWeak: Color(0xFFFDECEC),
    warning: Color(0xFFB45309),
    warningWeak: Color(0xFFFEF3E2),
  );

  static OreumTokens of(ThemeChoice c) => switch (c) {
    ThemeChoice.light => light,
    ThemeChoice.dark => dark,
    ThemeChoice.orange => orange,
  };

  /// Tokens from the ambient theme (orange when missing, e.g. in tests).
  static OreumTokens read(BuildContext context) =>
      Theme.of(context).extension<OreumTokens>() ?? orange;

  /// components/ui.tsx BADGE_TONE — (background, foreground).
  ({Color bg, Color fg}) badge(BadgeTone tone) => switch (tone) {
    BadgeTone.slate => (bg: fill, fg: fgMuted),
    BadgeTone.green => (bg: successWeak, fg: success),
    BadgeTone.amber => (bg: warningWeak, fg: warning),
    BadgeTone.red => (bg: dangerWeak, fg: danger),
    BadgeTone.blue => (bg: primaryWeak, fg: primaryStrong),
    // bg-violet-50 text-violet-800; dark mode maps them to primary-weak/strong.
    BadgeTone.purple =>
      isDark
          ? (bg: primaryWeak, fg: primaryStrong)
          : (bg: const Color(0xFFF5F3FF), fg: const Color(0xFF5B21B6)),
  };

  @override
  OreumTokens copyWith({ThemeChoice? choice}) => of(choice ?? this.choice);

  @override
  OreumTokens lerp(OreumTokens? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return OreumTokens(
      choice: t < 0.5 ? choice : other.choice,
      surface: c(surface, other.surface),
      fill: c(fill, other.fill),
      fillWeak: c(fillWeak, other.fillWeak),
      line: c(line, other.line),
      fg: c(fg, other.fg),
      fgMuted: c(fgMuted, other.fgMuted),
      fgSubtle: c(fgSubtle, other.fgSubtle),
      fgDisabled: c(fgDisabled, other.fgDisabled),
      primary: c(primary, other.primary),
      primaryStrong: c(primaryStrong, other.primaryStrong),
      primaryBright: c(primaryBright, other.primaryBright),
      primaryWeak: c(primaryWeak, other.primaryWeak),
      success: c(success, other.success),
      successWeak: c(successWeak, other.successWeak),
      danger: c(danger, other.danger),
      dangerWeak: c(dangerWeak, other.dangerWeak),
      warning: c(warning, other.warning),
      warningWeak: c(warningWeak, other.warningWeak),
    );
  }
}

/// Corner radii (8 / 12 / 16 / 20 / 24). `card`/`travel` = 20.
abstract final class OreumRadii {
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const card = 20.0;
}

/// Day colours.
abstract final class DayColors {
  /// Planner (client/lib/api.ts DAY_COLORS).
  static const planner = [
    Color(0xFF0284C7),
    Color(0xFFEA580C),
    Color(0xFF059669),
    Color(0xFF9333EA),
    Color(0xFFDC2626),
  ];

  /// Course builder (course/jeju.ts DAY_COLORS).
  static const course = [
    Color(0xFF3182F6),
    Color(0xFFF04452),
    Color(0xFF1AA36A),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
    Color(0xFF0EA5A4),
    Color(0xFFEC4899),
  ];

  static Color plannerDay(int i) => planner[i % planner.length];

  /// jeju.ts dayColor.
  static Color courseDay(int i) => course[i % course.length];
}

/// Context shortcut: `context.tokens.primary`.
extension OreumTokensContext on BuildContext {
  OreumTokens get tokens => OreumTokens.read(this);
}
