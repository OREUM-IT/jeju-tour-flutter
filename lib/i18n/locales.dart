import 'package:flutter/widgets.dart';

/// Screen languages — the same list as the web (src/shared/locales.ts
/// UI_LOCALES), in the same order:
/// - zh = Simplified Chinese (mainland), zh-TW = Traditional (Taiwan),
///   yue = Cantonese (Hong Kong, written in Traditional characters);
/// - id = Bahasa Indonesia, ms = Bahasa Melayu (Malaysia) — kept apart because
///   the two standards differ in words and spelling;
/// - ru = Russian, es = Spanish, vi = Vietnamese (the es/vi dictionaries are
///   partial on purpose: a missing key goes to machine translation, then
///   English — docs/cross-service-locales.md).
enum AppLocale {
  ko('ko', '한국어', 'KO', '한국어', 'ko', 'ko-KR'),
  en('en', 'English', 'EN', 'English', 'en', 'en-US'),
  ja('ja', '日本語', 'JA', '日本語', 'ja', 'ja-JP'),
  zh('zh', '简体中文', 'ZH', '简体中文', 'zh', 'zh-CN'),
  zhTW('zh-TW', '繁體中文', 'TW', '繁體中文(臺灣)', 'zh-TW', 'zh-TW'),
  yue('yue', '廣東話', 'HK', '廣東話(香港粵語，繁體字)', 'zh-HK', 'zh-HK'),
  th('th', 'ไทย', 'TH', 'ภาษาไทย (Thai)', 'th', 'th-TH'),
  id('id', 'Bahasa Indonesia', 'ID', 'Bahasa Indonesia', 'id', 'id-ID'),
  ms('ms', 'Bahasa Melayu', 'MS', 'Bahasa Melayu (Malaysia)', 'ms', 'ms-MY'),
  ru('ru', 'Русский', 'RU', 'Русский (Russian)', 'ru', 'ru-RU'),
  es('es', 'Español', 'ES', 'Español (Spanish)', 'es', 'es-ES'),
  vi('vi', 'Tiếng Việt', 'VI', 'Tiếng Việt (Vietnamese)', 'vi', 'vi-VN');

  const AppLocale(
    this.code,
    this.nativeName,
    this.short,
    this.llmName,
    this.htmlLang,
    this.tag,
  );

  /// The web's locale code ('zh-TW', 'yue' …) — dictionary file names,
  /// `oreum-locale`, `?lang=` and the MT `target`.
  final String code;

  /// Language-menu label (client/i18n/index.tsx LOCALES.name).
  final String nativeName;

  /// Compact header label (LOCALES.short).
  final String short;

  /// LOCALE_NAME — the name sent to the LLM to pick the answer language.
  final String llmName;

  /// HTML_LANG — `<html lang>`; Cantonese is zh-HK so fonts and TTS pick Hong
  /// Kong glyphs and a Cantonese voice.
  final String htmlLang;

  /// LOCALE_TAG — BCP47 for dates/numbers and device speech. th-TH uses the
  /// Buddhist year in Intl, so never render years with this tag.
  final String tag;

  /// Every locale but Korean has a dictionary and is an MT target.
  bool get hasDictionary => this != ko;

  /// Languages written without spaces between words (word-break: normal on
  /// the web; keep-all for the others).
  bool get noSpaces => const {ja, zh, zhTW, yue, th}.contains(this);

  /// The dictionary consulted before English when a key is missing — written
  /// Cantonese is close to Traditional Chinese.
  AppLocale? get fallback => this == yue ? zhTW : null;

  /// Dictionaries to download for this locale, in lookup order
  /// (index.tsx loadLocale): en → [en]; yue → [yue, zh-TW, en]; else [l, en].
  List<AppLocale> get fetchPlan => switch (this) {
    ko => const [],
    en => const [en],
    _ => [this, ?fallback, en],
  };

  /// Flutter [Locale] with the right script/region so Han glyphs render as
  /// the reader expects (ja vs zh-Hans vs zh-Hant-TW vs zh-Hant-HK).
  Locale get flutterLocale => switch (this) {
    ko => const Locale('ko', 'KR'),
    en => const Locale('en', 'US'),
    ja => const Locale('ja', 'JP'),
    zh => const Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hans',
      countryCode: 'CN',
    ),
    zhTW => const Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hant',
      countryCode: 'TW',
    ),
    yue => const Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hant',
      countryCode: 'HK',
    ),
    th => const Locale('th', 'TH'),
    id => const Locale('id', 'ID'),
    ms => const Locale('ms', 'MY'),
    ru => const Locale('ru', 'RU'),
    es => const Locale('es', 'ES'),
    vi => const Locale('vi', 'VN'),
  };

  /// Web code → locale; null for anything else ('zh-HK' is not a UI locale).
  static AppLocale? tryParse(Object? v) {
    if (v is! String) return null;
    for (final l in values) {
      if (l.code == v) return l;
    }
    return null;
  }

  /// isUiLocale(v) ? v : 'ko'.
  static AppLocale parse(Object? v) => tryParse(v) ?? ko;

  /// MaterialApp.supportedLocales.
  static List<Locale> get supportedLocales => [
    for (final l in values) l.flutterLocale,
  ];
}

/// isUiLocale.
bool isUiLocale(Object? v) => AppLocale.tryParse(v) != null;

/// localeName(l) — LLM name, Korean for unknown codes.
String localeName(String l) => AppLocale.parse(l).llmName;

/// htmlLang(l) — Korean for unknown codes.
String htmlLang(String l) => AppLocale.parse(l).htmlLang;

/// LOCALE_TAG by web code ('ko' → 'ko-KR'); null for unknown codes.
String? localeTag(String l) => AppLocale.tryParse(l)?.tag;

/// The machine-translation targets (every UI locale except Korean —
/// client/i18n/engine.ts TARGET_SET).
const mtTargets = [
  AppLocale.en,
  AppLocale.ja,
  AppLocale.zh,
  AppLocale.zhTW,
  AppLocale.yue,
  AppLocale.th,
  AppLocale.id,
  AppLocale.ms,
  AppLocale.ru,
  AppLocale.es,
  AppLocale.vi,
];
