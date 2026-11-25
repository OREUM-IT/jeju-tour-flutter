/// i18n — web dictionaries with Korean keys (client/i18n).
///
/// ```dart
/// Text(context.t('담은 장소 · {n}', {'n': 3}))        // widget, rebuilds
/// final t = ref.watch(translatorProvider); t('코스')   // Riverpod
/// t('요청 실패')                                       // plain Dart
/// ref.read(localeProvider.notifier).set(AppLocale.en)
/// ```
library;

export 'dictionary_loader.dart' show Dict, DictionaryLoader, parseDictionary;
export 'format.dart';
export 'home_currency.dart'
    show
        HomeCurrency,
        homeCurrencies,
        localeCurrency,
        annotateKrw,
        formatCurrency;
export 'locale_controller.dart';
export 'locales.dart';
export 'msg.dart';
export 'mt_engine.dart' show MtEngine, MtInfo, MtState, TranslateStatus;
export 'public_text.dart';
export 'tr.dart';
