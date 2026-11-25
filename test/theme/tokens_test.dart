import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/core/prefs.dart';
import 'package:jeju_tour_flutter/models/categories.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/breakpoints.dart';
import 'package:jeju_tour_flutter/theme/theme_controller.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:jeju_tour_flutter/theme/typography.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reads the `--c-*` RGB triples of one CSS block from the web index.html.
Map<String, Color> cssTokens(String css, String selector) {
  final start = css.indexOf(selector);
  final block = css.substring(start, css.indexOf('}', start));
  return {
    for (final m in RegExp(
      r'--c-([a-z-]+):\s*(\d+) (\d+) (\d+);',
    ).allMatches(block))
      m[1]!: Color.fromARGB(
        255,
        int.parse(m[2]!),
        int.parse(m[3]!),
        int.parse(m[4]!),
      ),
  };
}

Map<String, Color> asMap(OreumTokens t) => {
  'surface': t.surface,
  'fill': t.fill,
  'fill-weak': t.fillWeak,
  'line': t.line,
  'fg': t.fg,
  'fg-muted': t.fgMuted,
  'fg-subtle': t.fgSubtle,
  'fg-disabled': t.fgDisabled,
  'primary': t.primary,
  'primary-strong': t.primaryStrong,
  'primary-bright': t.primaryBright,
  'primary-weak': t.primaryWeak,
  'success': t.success,
  'success-weak': t.successWeak,
  'danger': t.danger,
  'danger-weak': t.dangerWeak,
  'warning': t.warning,
  'warning-weak': t.warningWeak,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('tokens match the hex table in plan.json', () {
    expect(OreumTokens.orange.primary, const Color(0xFFE04C00));
    expect(OreumTokens.orange.fill, const Color(0xFFFFDCBE));
    expect(OreumTokens.dark.surface, const Color(0xFF16171A));
    expect(OreumTokens.dark.primary, const Color(0xFF1D6CE3));
    expect(OreumTokens.dark.textPrimary, const Color(0xFF4C94FF));
    expect(OreumTokens.light.primaryWeak, const Color(0xFFE8F3FF));
    expect(OreumTokens.ink, const Color(0xFF191F28));
    expect(OreumTokens.dark.systemBar, const Color(0xFF16171A));
    expect(OreumTokens.orange.systemBar, const Color(0xFFFFFFFF));
  });

  // The web source sits next to the Flutter repo in the porting workspace;
  // skip when it is not there (CI).
  final index = File('../oreum-web/prototype/index.html');
  test('tokens equal index.html exactly (light, dark, orange cascade)', () {
    final css = index.readAsStringSync();
    final light = cssTokens(css, ':root {');
    final dark = {...light, ...cssTokens(css, ':root[data-theme="dark"]')};
    final orange = {...light, ...cssTokens(css, ':root[data-theme="orange"]')};
    expect(light.length, 18);
    expect(asMap(OreumTokens.light), light);
    expect(asMap(OreumTokens.dark), dark);
    expect(asMap(OreumTokens.orange), orange);
  }, skip: index.existsSync() ? false : 'web source not available');

  test('ThemeChoice.parse: default and legacy system → orange', () {
    expect(ThemeChoice.parse(null), ThemeChoice.orange);
    expect(ThemeChoice.parse('system'), ThemeChoice.orange);
    expect(ThemeChoice.parse('dark'), ThemeChoice.dark);
    expect(ThemeChoice.parse('light'), ThemeChoice.light);
    expect(ThemeChoice.values.map((c) => c.label), ['화이트', '블랙', '한라봉']);
  });

  test('ThemeController persists oreum-theme', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    expect(container.read(themeControllerProvider), ThemeChoice.orange);
    container.read(themeControllerProvider.notifier).set(ThemeChoice.dark);
    expect(container.read(themeControllerProvider), ThemeChoice.dark);
    expect(prefs.getString('oreum-theme'), 'dark');

    SharedPreferences.setMockInitialValues({'oreum-theme': 'system'});
    expect(
      ThemeController.read(await SharedPreferences.getInstance()),
      ThemeChoice.orange,
    );
    SharedPreferences.setMockInitialValues({'oreum.flutter.theme': 'dark'});
    expect(
      ThemeController.read(await SharedPreferences.getInstance()),
      ThemeChoice.dark,
    );
  });

  test('theme carries the token extension, Pretendard and no shadows', () {
    for (final c in ThemeChoice.values) {
      final theme = buildOreumTheme(c);
      expect(theme.extension<OreumTokens>()!.choice, c);
      expect(theme.colorScheme.primary, OreumTokens.of(c).primary);
      expect(theme.brightness, c.isDark ? Brightness.dark : Brightness.light);
      expect(theme.cardTheme.elevation, 0);
      expect(theme.textTheme.bodyMedium!.fontFamily, 'Pretendard');
    }
  });

  test('type scale and Thai tracking', () {
    expect(OreumType.display.fontSize, 28);
    expect(OreumType.display.height, 1.3);
    expect(OreumType.display.letterSpacing, closeTo(-0.56, 1e-9));
    expect(OreumType.micro.fontSize, 12);
    expect(
      OreumType.w(OreumType.body, FontWeight.w700).fontVariations!.single.value,
      700,
    );
    expect(OreumType.forLocale(OreumType.title, 'th').letterSpacing, 0);
    expect(
      OreumType.forLocale(OreumType.title, 'ko').letterSpacing,
      closeTo(-0.52, 1e-9),
    );
  });

  test('badge tones and day colours', () {
    final b = OreumTokens.orange.badge(BadgeTone.blue);
    expect(b.bg, OreumTokens.orange.primaryWeak);
    expect(b.fg, OreumTokens.orange.primaryStrong);
    expect(
      OreumTokens.dark.badge(BadgeTone.purple).bg,
      OreumTokens.dark.primaryWeak,
    );
    expect(DayColors.courseDay(7), const Color(0xFF3182F6));
    expect(DayColors.plannerDay(0), const Color(0xFF0284C7));
  });

  test('breakpoints', () {
    expect(Breakpoints.gutter(767), 16);
    expect(Breakpoints.gutter(768), 24);
    expect(Breakpoints.headerHeight(1023), 56);
    expect(Breakpoints.headerHeight(1024), 64);
    expect(Breakpoints.desktopMenu(1279), isFalse);
    expect(Breakpoints.desktopMenu(1280), isTrue);
    expect(const ScreenSize(640).sm, isTrue);
  });

  test('Pretendard font and licence are bundled', () {
    expect(
      File('assets/fonts/PretendardVariable.ttf').lengthSync(),
      greaterThan(1000000),
    );
    expect(
      File('assets/fonts/Pretendard-LICENSE.txt').readAsStringSync(),
      contains('SIL Open Font License'),
    );
  });
}
