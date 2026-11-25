import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/prefs.dart';
import 'tokens.dart';

/// 화면 모드 (client/lib/theme.ts) — stored in prefs 'oreum-theme' as
/// light | dark | orange. First visit and the legacy 'system' value mean
/// 한라봉 (orange).
class ThemeController extends Notifier<ThemeChoice> {
  static const key = 'oreum-theme';
  static const defaultTheme = ThemeChoice.orange;

  /// Previous Flutter client key ('system' | 'light' | 'dark'); a saved
  /// light/dark choice is carried over once.
  static const legacyKey = 'oreum.flutter.theme';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  ThemeChoice build() {
    final choice = read(_prefs);
    applySystemBars(choice);
    return choice;
  }

  /// readTheme.
  static ThemeChoice read(SharedPreferences prefs) {
    final saved = prefs.getString(key);
    if (saved != null) return ThemeChoice.parse(saved);
    final legacy = prefs.getString(legacyKey);
    return legacy == 'light' || legacy == 'dark'
        ? ThemeChoice.parse(legacy)
        : defaultTheme;
  }

  /// setTheme — persists, recolours the system bars and rebuilds listeners.
  void set(ThemeChoice choice) {
    _prefs.setString(key, choice.name).catchError((_) => false);
    applySystemBars(choice);
    state = choice;
  }

  /// index.html meta theme-color: #16171A in dark, else #FFFFFF.
  static void applySystemBars(ThemeChoice choice) {
    final t = OreumTokens.of(choice);
    final dark = t.isDark;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: t.systemBar,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: t.systemBar,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarDividerColor: t.line,
      ),
    );
  }
}

final themeControllerProvider = NotifierProvider<ThemeController, ThemeChoice>(
  ThemeController.new,
);
