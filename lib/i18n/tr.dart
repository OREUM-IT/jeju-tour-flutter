import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dictionary_loader.dart';
import 'home_currency.dart';
import 'locales.dart';
import 'msg.dart';
import 'mt_engine.dart';

/// The i18n engine (client/i18n/index.tsx). Korean UI text is the key
/// (`t('코스 빌더')`); the chosen language's dictionary is looked up, then the
/// machine-translation cache, then (Cantonese only) Traditional Chinese, then
/// English, then the Korean key itself. Variables are written `{n}`.
///
/// One instance is installed as [I18n.instance] so plain Dart code can call
/// the top-level [t] without a BuildContext. Widgets use `context.t` /
/// `ref.watch(translatorProvider)` (lib/i18n/i18n.dart), which rebuild when the
/// locale, a dictionary, a machine translation or the exchange rate changes —
/// every such change bumps [version] and notifies listeners.
class I18n extends ChangeNotifier {
  I18n({
    SharedPreferences? prefs,
    DictionaryLoader? loader,
    this.mt,
    HomeCurrency? currency,
  }) : _prefs = prefs,
       _loader = loader,
       currency = currency ?? HomeCurrency(prefs: prefs) {
    _locale = readLocale();
    mt?.addListener(_bump);
    this.currency.addListener(_bump);
  }

  static const localeKey = 'oreum-locale';

  /// How long boot waits for the dictionaries before drawing in Korean/English
  /// fallbacks (the UI redraws when they arrive).
  static const bootWait = Duration(milliseconds: 1500);

  static I18n _instance = I18n();

  /// The engine used by the top-level [t]. Inert (Korean keys) until
  /// [install] is called by the app or a test.
  static I18n get instance => _instance;
  static void install(I18n i18n) => _instance = i18n;

  final SharedPreferences? _prefs;
  final DictionaryLoader? _loader;
  final MtEngine? mt;
  final HomeCurrency currency;

  final _dict = <AppLocale, Dict>{};
  final _pending = <AppLocale, Future<void>>{};
  late AppLocale _locale;
  int _version = 0;
  bool _disposed = false;

  AppLocale get locale => _locale;

  /// Changes with every redraw-worthy event (locale, dictionary, MT, rates).
  int get version => _version;

  void _bump() {
    _version++;
    if (!_disposed) notifyListeners();
  }

  /// readLocale — prefs `oreum-locale`, Korean when unset/unknown.
  AppLocale readLocale() {
    try {
      return AppLocale.parse(_prefs?.getString(localeKey));
    } catch (_) {
      return AppLocale.ko;
    }
  }

  /// Loads the current locale's dictionaries, waiting at most [bootWait].
  Future<void> boot({Duration wait = bootWait}) async {
    final f = loadLocale(_locale);
    try {
      await f.timeout(wait);
    } on TimeoutException {
      // Draw now; the arrival redraws.
    }
  }

  /// Downloads (or reads the bundled copy of) the locale's dictionaries —
  /// Korean has none; non-English locales also load English as the fallback
  /// (Cantonese also Traditional Chinese). A failure is forgotten so the next
  /// switch retries.
  Future<void> loadLocale(AppLocale l) {
    if (l == AppLocale.ko) return Future.value();
    return _pending[l] ??= () async {
      final loader = _loader;
      var failed = loader == null;
      if (loader != null) {
        final results = await Future.wait(
          l.fetchPlan.map((d) async {
            if (_dict.containsKey(d)) return true;
            try {
              _dict[d] = await loader.load(
                d,
                onRefresh: (fresh) {
                  _dict[d] = fresh;
                  _bump();
                },
              );
              return true;
            } catch (e) {
              debugPrint('i18n: 사전을 내려받지 못했습니다 ${d.code} $e');
              return false;
            }
          }),
        );
        failed = results.contains(false);
      }
      if (failed) _pending.remove(l);
      _bump();
    }();
  }

  /// setLocale — saves `oreum-locale`, redraws, loads the dictionaries.
  void setLocale(AppLocale l) {
    try {
      _prefs?.setString(localeKey, l.code);
    } catch (_) {}
    _locale = l;
    _bump();
    unawaited(loadLocale(l));
  }

  /// Whether the locale's own dictionary has arrived (MT waits for it).
  bool dictReady(AppLocale l) => _dict.containsKey(l);

  /// Translation without the currency annotation (index.tsx tr):
  /// dictionary → MT cache (once the dictionary is loaded; a miss is queued)
  /// → zh-TW (yue only) → en (non-en) → the Korean key.
  String tr(AppLocale locale, String key, [Map<String, Object?>? vars]) {
    var s = key;
    if (locale != AppLocale.ko) {
      final fb = locale.fallback;
      String? from(AppLocale? d) => d == null ? null : _dict[d]?[key];
      s =
          from(locale) ??
          (dictReady(locale) ? mt?.lookup(locale, key) : null) ??
          from(fb) ??
          (locale != AppLocale.en ? from(AppLocale.en) : null) ??
          key;
    }
    if (vars != null) {
      vars.forEach((k, v) {
        s = s.replaceAll('{$k}', _value(locale, v));
      });
    }
    return s;
  }

  String _value(AppLocale locale, Object? v) {
    Translate tt() =>
        (k, [vv]) => tr(locale, k, vv);
    if (v is Msg) return formatMsg(tt(), v);
    if (v is List && v.isNotEmpty && v.every((e) => e is Msg)) {
      return joinList(tt(), [for (final m in v) formatMsg(tt(), m as Msg)]);
    }
    return jsString(v);
  }

  /// In the dictionary itself (no MT request) — Korean is always "in".
  bool inDict(AppLocale locale, String key) =>
      locale == AppLocale.ko || (_dict[locale]?.containsKey(key) ?? false);

  /// t() for the current locale, with the home-currency estimate (useT).
  String t(String key, [Map<String, Object?>? vars]) =>
      currency.annotate(tr(_locale, key, vars), _locale.code);

  /// useKrw — the currency estimate for text that bypasses t() (AI answers).
  String krw(String text) => currency.annotate(text, _locale.code);

  /// Installs a dictionary directly (tests, previews).
  @visibleForTesting
  void putDictionary(AppLocale l, Dict dict) {
    _dict[l] = dict;
    _bump();
  }

  @override
  void dispose() {
    mt?.removeListener(_bump);
    currency.removeListener(_bump);
    _disposed = true;
    super.dispose();
  }
}

/// t() without a BuildContext — current locale of [I18n.instance]. Widgets
/// should prefer `context.t` so they rebuild on changes.
String t(String key, [Map<String, Object?>? vars]) =>
    I18n.instance.t(key, vars);

/// tr() for an explicit locale (no currency annotation).
String tr(AppLocale locale, String key, [Map<String, Object?>? vars]) =>
    I18n.instance.tr(locale, key, vars);

/// The current locale of [I18n.instance] (readLocale()).
AppLocale currentLocale() => I18n.instance.locale;
