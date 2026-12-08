import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import 'dictionary_loader.dart';
import 'home_currency.dart';
import 'locales.dart';
import 'msg.dart';
import 'mt_engine.dart';
import 'tr.dart';

/// The app's i18n engine. Creating it installs it as [I18n.instance] so the
/// top-level `t()` follows the same state. main() calls
/// `container.read(i18nProvider).boot()` before the first frame.
///
/// The engine is booted once and holds the loaded dictionaries, so it must
/// live as long as its real dependencies (the preferences and the API
/// client). The rate repository is a ChangeNotifierProvider: watching the
/// provider itself would rebuild this one on every `notifyListeners()` and
/// replace the engine with one that has no dictionaries — every language but
/// Korean would turn Korean when GET /api/exchange-rates answers. Watching
/// `.notifier` hands over the repository object and only rebuilds when that
/// object is replaced; [HomeCurrency] listens to its notifications itself.
final i18nProvider = Provider<I18n>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final api = ref.watch(apiClientProvider);
  final mt = MtEngine(api, prefs: prefs);
  final i18n = I18n(
    prefs: prefs,
    loader: DictionaryLoader(),
    mt: mt,
    currency: HomeCurrency(
      rates: ref.watch(exchangeRatesRepositoryProvider.notifier),
      prefs: prefs,
    ),
  );
  I18n.install(i18n);
  ref.onDispose(() {
    if (identical(I18n.instance, i18n)) I18n.install(I18n());
    i18n.dispose();
    mt.dispose();
    i18n.currency.dispose();
  });
  return i18n;
});

/// The screen language, persisted as `oreum-locale`.
/// `ref.read(localeProvider.notifier).set(AppLocale.en)`.
class LocaleController extends Notifier<AppLocale> {
  @override
  AppLocale build() {
    final i18n = ref.watch(i18nProvider);
    void sync() {
      if (i18n.locale != state) state = i18n.locale;
    }

    i18n.addListener(sync);
    ref.onDispose(() => i18n.removeListener(sync));
    return i18n.locale;
  }

  void set(AppLocale l) => ref.read(i18nProvider).setLocale(l);
}

final localeProvider = NotifierProvider<LocaleController, AppLocale>(
  LocaleController.new,
);

/// Counts i18n changes so [translatorProvider] rebuilds its watchers.
class _I18nVersion extends Notifier<int> {
  @override
  int build() {
    final i18n = ref.watch(i18nProvider);
    void bump() => state = i18n.version;
    i18n.addListener(bump);
    ref.onDispose(() => i18n.removeListener(bump));
    return i18n.version;
  }
}

final _i18nVersionProvider = NotifierProvider<_I18nVersion, int>(
  _I18nVersion.new,
);

/// A t() bound to one i18n version — a new instance (≠ the previous one)
/// after every locale / dictionary / MT / rate change, like the web's useT().
@immutable
class Translator {
  const Translator(this._i18n, this.version);
  final I18n _i18n;
  final int version;

  AppLocale get locale => _i18n.locale;

  String call(String key, [Map<String, Object?>? vars]) => _i18n.t(key, vars);

  /// Untranslated text with the home-currency estimate (useKrw).
  String krw(String text) => _i18n.krw(text);

  /// A [Msg] rendered with this translator.
  String msg(Msg m) => formatMsg(call, m);

  /// As a plain function (public_text helpers, formatMsg).
  Translate get fn => call;

  @override
  bool operator ==(Object other) =>
      other is Translator &&
      identical(other._i18n, _i18n) &&
      other.version == version;

  @override
  int get hashCode => Object.hash(_i18n, version);
}

/// `final t = ref.watch(translatorProvider); Text(t('코스 빌더'))`.
final translatorProvider = Provider<Translator>((ref) {
  final v = ref.watch(_i18nVersionProvider);
  return Translator(ref.watch(i18nProvider), v);
});

/// Machine-translation status for the language menu (useMt).
final mtInfoProvider = Provider<MtInfo?>((ref) {
  ref.watch(_i18nVersionProvider);
  return ref.watch(i18nProvider).mt?.info;
});

/// Puts [I18n] in the widget tree so `context.t` works and rebuilds.
class I18nScope extends InheritedNotifier<I18n> {
  const I18nScope({super.key, required I18n i18n, required super.child})
    : super(notifier: i18n);

  static I18n of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<I18nScope>();
    return scope?.notifier ?? I18n.instance;
  }
}

extension I18nContext on BuildContext {
  /// Translates [key] and rebuilds this widget when i18n changes.
  String t(String key, [Map<String, Object?>? vars]) =>
      I18nScope.of(this).t(key, vars);

  /// The translator for this build (pass to helpers that take a [Translate]).
  Translator get translator {
    final i = I18nScope.of(this);
    return Translator(i, i.version);
  }

  AppLocale get appLocale => I18nScope.of(this).locale;
}
