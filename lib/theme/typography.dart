import 'package:flutter/material.dart';

/// Type scale from tailwind.config.ts `fontSize` (px → logical px):
/// display 28/1.3 (-0.02em) · title 26/1.35 (-0.02em) · headline 19/1.4
/// (-0.01em) · body-lg 17/1.5 · body 16/1.6 · label 15/1.5 · caption 13/1.45 ·
/// micro 12/1.4.
///
/// The bundled font is Pretendard Variable (assets/fonts/PretendardVariable.ttf,
/// SIL OFL 1.1). Variable fonts need the `wght` axis set explicitly, so use
/// [OreumType.w] (or [OreumTypeX.weight]) instead of a bare `fontWeight`.
abstract final class OreumType {
  static const family = 'Pretendard';

  /// index.html: "Pretendard Variable", Pretendard, "Apple SD Gothic Neo",
  /// "Malgun Gothic", sans-serif (+ CJK/Thai system fonts for other locales).
  static const fallback = <String>[
    'Apple SD Gothic Neo',
    'Malgun Gothic',
    'Noto Sans KR',
    'Noto Sans JP',
    'Noto Sans SC',
    'Noto Sans TC',
    'Noto Sans Thai',
    'sans-serif',
  ];

  static const w400 = FontWeight.w400;
  static const w500 = FontWeight.w500;
  static const w600 = FontWeight.w600;
  static const w700 = FontWeight.w700;
  static const w800 = FontWeight.w800;

  static TextStyle _s(
    double size,
    double height,
    double trackingEm,
    FontWeight weight,
  ) => w(
    TextStyle(
      fontFamily: family,
      fontFamilyFallback: fallback,
      fontSize: size,
      height: height,
      letterSpacing: trackingEm * size,
      leadingDistribution: TextLeadingDistribution.even,
    ),
    weight,
  );

  static final display = _s(28, 1.3, -0.02, w800);
  static final title = _s(26, 1.35, -0.02, w800);
  static final headline = _s(19, 1.4, -0.01, w700);
  static final bodyLg = _s(17, 1.5, 0, w400);
  static final body = _s(16, 1.6, 0, w400);
  static final label = _s(15, 1.5, 0, w400);
  static final caption = _s(13, 1.45, 0, w400);
  static final micro = _s(12, 1.4, 0, w400);

  /// Sets both `fontWeight` and the variable font's `wght` axis.
  static TextStyle w(TextStyle style, FontWeight weight) => style.copyWith(
    fontWeight: weight,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
  );

  /// Thai combines vowels/tone marks with letters; widened tracking scatters
  /// them (index.html `:lang(th) [class*="tracking-"]`), so tracking is off.
  static TextStyle forLocale(TextStyle style, String? languageCode) =>
      languageCode == 'th' ? style.copyWith(letterSpacing: 0) : style;

  /// Material text theme mapped onto the OREUM scale.
  static TextTheme textTheme(Color fg, Color muted, {String? languageCode}) {
    TextStyle c(TextStyle s, Color color) =>
        forLocale(s.copyWith(color: color), languageCode);
    return TextTheme(
      displayLarge: c(display, fg),
      displayMedium: c(display, fg),
      displaySmall: c(title, fg),
      headlineLarge: c(display, fg),
      headlineMedium: c(title, fg),
      headlineSmall: c(headline, fg),
      titleLarge: c(headline, fg),
      titleMedium: c(w(bodyLg, w700), fg),
      titleSmall: c(w(label, w700), fg),
      bodyLarge: c(bodyLg, fg),
      bodyMedium: c(body, fg),
      bodySmall: c(caption, muted),
      labelLarge: c(w(label, w600), fg),
      labelMedium: c(w(caption, w600), fg),
      labelSmall: c(w(micro, w500), muted),
    );
  }
}

extension OreumTypeX on TextStyle {
  /// `style.weight(FontWeight.w700)` — weight + variable axis.
  TextStyle weight(FontWeight w) => OreumType.w(this, w);
}
