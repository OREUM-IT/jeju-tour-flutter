import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/exchange_rates_repository.dart';
import '../models/json.dart';
import 'locales.dart';

/// Currencies a traveller can pick — the server's rate list
/// (src/exchange-service.ts CURRENCIES).
const homeCurrencies = [
  'USD',
  'EUR',
  'JPY',
  'CNY',
  'TWD',
  'HKD',
  'THB',
  'IDR',
  'MYR',
  'SGD',
  'GBP',
  'AUD',
  'CAD',
];

/// The screen language's currency ('auto'); Korean shows none. Russian and
/// Vietnamese estimate in USD — neither the rouble nor the dong is in the rate
/// list ([homeCurrencies]) — and Spanish in EUR (home-currency.ts
/// LOCALE_CURRENCY). A currency the user picked always wins.
const localeCurrency = <AppLocale, String?>{
  AppLocale.ko: null,
  AppLocale.en: 'USD',
  AppLocale.ja: 'JPY',
  AppLocale.zh: 'CNY',
  AppLocale.zhTW: 'TWD',
  AppLocale.yue: 'HKD',
  AppLocale.th: 'THB',
  AppLocale.id: 'IDR',
  AppLocale.ms: 'MYR',
  AppLocale.ru: 'USD',
  AppLocale.es: 'EUR',
  AppLocale.vi: 'USD',
};

/// Home-currency estimates next to won amounts (client/lib/home-currency.ts).
///
/// On foreign-language screens「12,000원」becomes「12,000원 (≈ $9)」using one
/// daily reference rate per currency (GET /api/exchange-rates, cached 12 h in
/// prefs `oreum-krw-rates` by [ExchangeRatesRepository]). The choice is kept
/// in prefs `oreum-display-currency` ('auto' when absent, 'off', or a code).
/// Applied to every t() output and to AI answers that bypass t() (krw()).
class HomeCurrency extends ChangeNotifier {
  HomeCurrency({ExchangeRatesRepository? rates, SharedPreferences? prefs})
    : _rates = rates,
      _prefs = prefs {
    try {
      final v = prefs?.getString(prefKey);
      _pref = v == null || v.isEmpty ? 'auto' : v;
    } catch (_) {}
    _rates?.addListener(_ratesChanged);
  }

  static const prefKey = 'oreum-display-currency';

  final ExchangeRatesRepository? _rates;
  final SharedPreferences? _prefs;
  String _pref = 'auto';
  int _version = 0;
  bool _disposed = false;

  int get version => _version;

  void _emit() {
    _version++;
    if (!_disposed) notifyListeners();
  }

  void _ratesChanged() => _emit();

  /// 'auto' | 'off' | an ISO code.
  String get pref => _pref;

  void setPref(String v) {
    _pref = v;
    try {
      if (v == 'auto') {
        _prefs?.remove(prefKey);
      } else {
        _prefs?.setString(prefKey, v);
      }
    } catch (_) {}
    _emit();
  }

  /// The currency shown next to won on [locale] screens; null when off.
  String? currencyFor(String locale) {
    if (_pref == 'off') return null;
    if (_pref != 'auto') return homeCurrencies.contains(_pref) ? _pref : null;
    final l = AppLocale.tryParse(locale);
    return l == null ? null : localeCurrency[l];
  }

  /// Basis date of the rates in use ('' before they arrive).
  String get basisDate => _rates?.basisDate ?? '';

  /// Appends「(≈ home currency)」to every won amount in [text]. Unchanged when
  /// no currency applies or the rates have not arrived yet (they are
  /// requested; the arrival bumps [version]).
  String annotate(String text, String locale) {
    final cur = currencyFor(locale);
    if (cur == null || text.isEmpty || !_digit.hasMatch(text)) return text;
    final repo = _rates;
    if (repo == null) return text;
    final perUnit = repo.perUnit;
    if (perUnit == null) {
      unawaited(repo.ensure());
      return text;
    }
    final rate = perUnit[cur];
    if (rate == null || rate <= 0) {
      // Rates kept from before the currency list grew: ask the server once.
      if (!repo.fetched) unawaited(repo.ensure(fresh: true));
      return text;
    }
    return annotateKrw(text, locale, cur, rate);
  }

  @override
  void dispose() {
    _rates?.removeListener(_ratesChanged);
    _disposed = true;
    super.dispose();
  }
}

final _digit = RegExp(r'\d');

// Numbers — comma-grouped (12,000) · dot-grouped twice or more (1.250.000,
// thousands in every language) · anything else (12000 · 1.2).
const _num =
    r'\d{1,3}(?:,\d{3})+(?:\.\d+)?|\d{1,3}(?:\.\d{3}){2,}|\d+(?:\.\d+)?';

/// 12,000원 · 12,000 원 · 1.2만원 · 5천원 · 12,000~15,000원 · ₩12,000 ·
/// KRW 12,000 · 12,000 won · 12,000 KRW · 12.000 wones · 12,000 вон, in
/// translated text too (the Spanish dictionary writes wones, the Russian one
/// вон). A unit followed by another word still matches (「11,000 wonGroup」in
/// tourism data) unless lowercase letters continue it (wonder · вонами).
final krwPattern = RegExp(
  '(?:(?:₩|KRW)\\s?($_num)|($_num)(?:\\s?[~〜\\-–]\\s?($_num))?(\\s?(?:만|천))?\\s?'
  '(?:원|[Ww]on(?:es)?(?![a-z])|WON(?![A-Z])|KRW(?![A-Za-z])|韓国ウォン|ウォン|韩元|韓元|韓圜|韓圓|วอน|вон(?![а-яё])))'
  '(?!\\s?\\(≈)',
);

final _dotThousands2 = RegExp(r'^\d{1,3}(?:\.\d{3}){2,}$');
final _dotThousands1 = RegExp(r'^\d{1,3}\.\d{3}$');

/// toNum — [dotGroups]: Indonesian, Spanish and Vietnamese text groups
/// thousands with dots (12.000 won = 12,000원); only exact 3-digit dot groups
/// read that way (12.5 stays a decimal).
double krwNumber(String s, {bool dotGroups = false}) {
  final dots =
      _dotThousands2.hasMatch(s) || (dotGroups && _dotThousands1.hasMatch(s));
  final clean = dots ? s.replaceAll('.', '') : s.replaceAll(',', '');
  return double.tryParse(clean) ?? double.nan;
}

/// Screen languages whose text groups thousands with a dot
/// (home-currency.ts annotateKrw `dots`).
const _dotGroupLocales = {'id', 'es', 'vi'};

final _idDot = RegExp(r'\d\.\d{3}(?!\d)');
final _idComma = RegExp(r'\d,\d{3}(?!\d)');

/// annotateKrw with a known currency and KRW-per-unit [rate].
String annotateKrw(String text, String locale, String currency, double rate) {
  // Indonesian: dot-grouped text gets id-ID figures (Rp 164.400), otherwise
  // commas like the dictionary (Rp 164,400) — never mixed on one line.
  final tag = locale == 'id'
      ? (_idDot.hasMatch(text) && !_idComma.hasMatch(text) ? 'id-ID' : 'en-US')
      : null;
  return text.replaceAllMapped(krwPattern, (m) {
    final pre = m.group(1), a = m.group(2), b = m.group(3), scale = m.group(4);
    final mul = scale != null && scale.contains('만')
        ? 10000
        : scale != null && scale.contains('천')
        ? 1000
        : 1;
    final dots = _dotGroupLocales.contains(locale) && scale == null;
    final lo = krwNumber(pre ?? a ?? '0', dotGroups: dots) * mul;
    final hi = b != null ? krwNumber(b, dotGroups: dots) * mul : null;
    if (!(lo > 0)) return m[0]!;
    final out = hi != null && hi > lo
        ? '${formatCurrency(lo / rate, currency, locale, tag)}–${formatCurrency(hi / rate, currency, locale, tag)}'
        : formatCurrency(lo / rate, currency, locale, tag);
    return '${m[0]} (≈ $out)';
  });
}

/// The approximate figure, as Intl.NumberFormat(tag, {style:'currency'})
/// prints it in Chrome / Node (ICU 78). ≥10 → integer, <10 → one decimal;
/// JPY and IDR always integers; IDR ≥1000 rounded to 100. IDR and MYR use the
/// narrow symbol (Rp · RM). A bare「$」for a non-USD currency is reprinted
/// with en-US (NT$ · HK$ · A$ · CA$).
String formatCurrency(
  double value,
  String currency,
  String locale, [
  String? tag,
]) {
  if (currency == 'IDR' && value >= 1000) {
    value = (jsRound(value / 100) * 100).toDouble();
  }
  final digits = value >= 10 || currency == 'JPY' || currency == 'IDR' ? 0 : 1;
  final t = tag ?? localeTag(locale) ?? 'en-US';
  final out = _icuCurrency(value, currency, digits, t);
  if (out == null) return '${value.toStringAsFixed(digits)} $currency';
  if (currency != 'USD' && RegExp(r'(^|[^A-Za-z])\$').hasMatch(out)) {
    return _icuCurrency(value, currency, digits, 'en-US') ?? out;
  }
  return out;
}

const _nbsp = ' ';

/// Currency prefix per BCP47 tag (ICU 78, currencyDisplay 'symbol', narrow for
/// IDR/MYR). Every pattern here is prefix + number; the tags that write the
/// symbol after the number are in [icuCurrencySuffix].
const icuCurrencyPrefix = <String, Map<String, String>>{
  'ko-KR': {
    'USD': r'US$', 'EUR': '€', 'JPY': 'JP¥', 'CNY': 'CN¥', 'TWD': r'NT$', //
    'HKD': r'HK$', 'THB': 'THB$_nbsp', 'IDR': 'Rp$_nbsp', 'MYR': 'RM$_nbsp',
    'SGD': 'SGD$_nbsp', 'GBP': '£', 'AUD': r'AU$', 'CAD': r'CA$',
  },
  'en-US': {
    'USD': r'$', 'EUR': '€', 'JPY': '¥', 'CNY': 'CN¥', 'TWD': r'NT$', //
    'HKD': r'HK$', 'THB': 'THB$_nbsp', 'IDR': 'Rp$_nbsp', 'MYR': 'RM$_nbsp',
    'SGD': 'SGD$_nbsp', 'GBP': '£', 'AUD': r'A$', 'CAD': r'CA$',
  },
  'ja-JP': {
    'USD': r'$', 'EUR': '€', 'JPY': '￥', 'CNY': '元$_nbsp', 'TWD': r'NT$', //
    'HKD': r'HK$', 'THB': 'THB$_nbsp', 'IDR': 'Rp$_nbsp', 'MYR': 'RM$_nbsp',
    'SGD': 'SGD$_nbsp', 'GBP': '£', 'AUD': r'A$', 'CAD': r'CA$',
  },
  'zh-CN': {
    'USD': r'US$', 'EUR': '€', 'JPY': 'JP¥', 'CNY': '¥', 'TWD': r'NT$', //
    'HKD': r'HK$', 'THB': 'THB$_nbsp', 'IDR': 'Rp$_nbsp', 'MYR': 'RM$_nbsp',
    'SGD': 'SGD$_nbsp', 'GBP': '£', 'AUD': r'AU$', 'CAD': r'CA$',
  },
  'zh-TW': {
    'USD': r'US$', 'EUR': '€', 'JPY': '¥', 'CNY': 'CN¥', 'TWD': r'$', //
    'HKD': r'HK$', 'THB': 'THB$_nbsp', 'IDR': 'Rp$_nbsp', 'MYR': 'RM$_nbsp',
    'SGD': 'SGD$_nbsp', 'GBP': '£', 'AUD': r'AU$', 'CAD': r'CA$',
  },
  'zh-HK': {
    'USD': r'US$', 'EUR': '€', 'JPY': '¥', 'CNY': 'CN¥', 'TWD': r'NT$', //
    'HKD': r'HK$', 'THB': 'THB$_nbsp', 'IDR': 'Rp$_nbsp', 'MYR': 'RM$_nbsp',
    'SGD': 'SGD$_nbsp', 'GBP': '£', 'AUD': r'AU$', 'CAD': r'CA$',
  },
  'th-TH': {
    'USD': r'US$', 'EUR': '€', 'JPY': '¥', 'CNY': 'CN¥', 'TWD': r'NT$', //
    'HKD': r'HK$', 'THB': '฿', 'IDR': 'Rp$_nbsp', 'MYR': 'RM$_nbsp',
    'SGD': 'SGD$_nbsp', 'GBP': '£', 'AUD': r'AU$', 'CAD': r'CA$',
  },
  'id-ID': {
    'USD': r'US$', 'EUR': '€', 'JPY': 'JP¥', 'CNY': 'CN¥', 'TWD': r'NT$', //
    'HKD': r'HK$', 'THB': '฿', 'IDR': 'Rp$_nbsp', 'MYR': 'RM$_nbsp',
    'SGD': 'SGD$_nbsp', 'GBP': '£', 'AUD': r'AU$', 'CAD': r'CA$',
  },
  'ms-MY': {
    'USD': 'USD$_nbsp',
    'EUR': '€',
    'JPY': 'JP¥',
    'CNY': 'CN¥',
    'TWD': r'NT$', //
    'HKD': r'HK$', 'THB': 'THB$_nbsp', 'IDR': 'Rp$_nbsp', 'MYR': 'RM$_nbsp',
    'SGD': 'SGD$_nbsp', 'GBP': '£', 'AUD': r'A$', 'CAD': 'CAD$_nbsp',
  },
};

/// Currency symbol per BCP47 tag for the languages that write number + no-break
/// space + symbol (ICU 78: ru-RU「9 $」· es-ES「8 €」· vi-VN「9 US$」).
const icuCurrencySuffix = <String, Map<String, String>>{
  'ru-RU': {
    'USD': r'$', 'EUR': '€', 'JPY': '¥', 'CNY': 'CN¥', 'TWD': r'NT$', //
    'HKD': r'HK$', 'THB': '฿', 'IDR': 'Rp', 'MYR': 'RM',
    'SGD': 'SGD', 'GBP': '£', 'AUD': r'A$', 'CAD': r'CA$',
  },
  'es-ES': {
    'USD': r'US$', 'EUR': '€', 'JPY': 'JPY', 'CNY': 'CNY', 'TWD': 'TWD', //
    'HKD': 'HKD', 'THB': '฿', 'IDR': 'Rp', 'MYR': 'RM',
    'SGD': 'SGD', 'GBP': 'GBP', 'AUD': 'AUD', 'CAD': 'CAD',
  },
  'vi-VN': {
    'USD': r'US$', 'EUR': '€', 'JPY': '¥', 'CNY': 'CN¥', 'TWD': r'NT$', //
    'HKD': r'HK$', 'THB': '฿', 'IDR': 'Rp', 'MYR': 'RM',
    'SGD': 'SGD', 'GBP': '£', 'AUD': r'AU$', 'CAD': r'CA$',
  },
};

/// Number shape of a BCP47 tag: group and decimal separators and the smallest
/// integer length that is grouped at all (CLDR minimumGroupingDigits — es-ES
/// writes 1234 but 12.345).
typedef IcuNumberShape = ({String group, String decimal, int minGrouping});

const _shapes = <String, IcuNumberShape>{
  'id-ID': (group: '.', decimal: ',', minGrouping: 1),
  'ru-RU': (group: _nbsp, decimal: ',', minGrouping: 1),
  'es-ES': (group: '.', decimal: ',', minGrouping: 2),
  'vi-VN': (group: '.', decimal: ',', minGrouping: 1),
};

/// Separators of [tag] as Intl.NumberFormat prints them (comma thousands and
/// a decimal point unless listed: id-ID · ru-RU · es-ES · vi-VN).
IcuNumberShape icuNumberShape(String tag) =>
    _shapes[tag] ?? (group: ',', decimal: '.', minGrouping: 1);

String? _icuCurrency(double value, String currency, int digits, String tag) {
  final prefix = icuCurrencyPrefix[tag]?[currency];
  final suffix = icuCurrencySuffix[tag]?[currency];
  if (prefix == null && suffix == null) return null;
  final n = icuNumber(value, digits, tag);
  return prefix != null ? '$prefix$n' : '$n$_nbsp$suffix';
}

/// [icuDecimal] with the separators of [tag].
String icuNumber(double value, int digits, String tag) {
  final shape = icuNumberShape(tag);
  return icuDecimal(
    value,
    digits,
    group: shape.group,
    decimal: shape.decimal,
    minGrouping: shape.minGrouping,
  );
}

/// Formats a non-negative [value] like ICU: rounds the shortest decimal
/// representation half away from zero to at most [digits] fraction digits,
/// drops trailing zeros (minimumFractionDigits 0) and groups thousands — only
/// when the integer part has at least 3 + [minGrouping] digits.
String icuDecimal(
  double value,
  int digits, {
  String group = ',',
  String decimal = '.',
  int minGrouping = 1,
}) {
  var s = value.abs().toString();
  if (s.contains('e') || s.contains('E')) s = value.abs().toStringAsFixed(20);
  final dot = s.indexOf('.');
  var intPart = dot < 0 ? s : s.substring(0, dot);
  var frac = dot < 0 ? '' : s.substring(dot + 1);
  if (frac.length > digits) {
    final roundUp = frac.codeUnitAt(digits) >= 0x35; // '5'
    frac = frac.substring(0, digits);
    if (roundUp) {
      final all = _increment('$intPart$frac');
      intPart = all.substring(0, all.length - digits);
      frac = all.substring(all.length - digits);
    }
  }
  frac = frac.replaceFirst(RegExp(r'0+$'), '');
  final grouped = StringBuffer();
  final groups = intPart.length >= 3 + minGrouping;
  for (var i = 0; i < intPart.length; i++) {
    if (groups && i > 0 && (intPart.length - i) % 3 == 0) grouped.write(group);
    grouped.write(intPart[i]);
  }
  return frac.isEmpty ? '$grouped' : '$grouped$decimal$frac';
}

String _increment(String digits) {
  final c = digits.codeUnits.toList();
  var i = c.length - 1;
  while (i >= 0) {
    if (c[i] == 0x39) {
      c[i] = 0x30;
      i--;
    } else {
      c[i]++;
      return String.fromCharCodes(c);
    }
  }
  return '1${String.fromCharCodes(c)}';
}
