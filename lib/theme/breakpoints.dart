import 'package:flutter/widgets.dart';

/// Tailwind breakpoints used by the web (min-width, logical px) plus the
/// narrow-phone steps the components test (390/400/440/460).
abstract final class Breakpoints {
  static const xs390 = 390.0;
  static const xs400 = 400.0;
  static const xs440 = 440.0;
  static const xs460 = 460.0;
  static const sm = 640.0;
  static const md = 768.0;
  static const lg = 1024.0;
  static const xl = 1280.0;

  /// Page content max width (max-w-[1212px]).
  static const contentMax = 1212.0;

  /// AppScreen column width.
  static const appColumn = 480.0;

  /// Header height: 56, or 64 from lg.
  static double headerHeight(double width) => width >= lg ? 64 : 56;

  /// Bottom navigation height (below xl).
  static const bottomNavHeight = 56.0;

  /// Side gutter: 16, or 24 from md.
  static double gutter(double width) => width >= md ? 24 : 16;

  /// Desktop header menu replaces the bottom navigation from xl.
  static bool desktopMenu(double width) => width >= xl;
}

/// `context.screen.sm` etc. — evaluated against the current width.
class ScreenSize {
  const ScreenSize(this.width);
  final double width;
  bool get sm => width >= Breakpoints.sm;
  bool get md => width >= Breakpoints.md;
  bool get lg => width >= Breakpoints.lg;
  bool get xl => width >= Breakpoints.xl;
  bool atLeast(double min) => width >= min;
  double get gutter => Breakpoints.gutter(width);
  double get headerHeight => Breakpoints.headerHeight(width);
  bool get desktopMenu => Breakpoints.desktopMenu(width);
}

extension ScreenSizeContext on BuildContext {
  ScreenSize get screen => ScreenSize(MediaQuery.sizeOf(this).width);
}
