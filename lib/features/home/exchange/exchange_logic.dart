/// Pure exchange-screen rules (client/features/home/ExchangeRates.tsx ·
/// BankExchangePanel.tsx · ExchangeTrendChart.tsx).
library;

import 'dart:math' as math;

import '../../../i18n/home_currency.dart' show icuNumber;
import '../../../i18n/locales.dart';
import '../../../models/exchange.dart';
import '../../../models/json.dart';

/// 참고 환율 list (currency, quoted unit).
const featuredCurrencies = <(String, int)>[
  ('USD', 1),
  ('EUR', 1),
  ('JPY', 100),
  ('CNY', 1),
  ('TWD', 1),
  ('HKD', 1),
  ('SGD', 1),
  ('THB', 1),
  ('IDR', 100),
  ('MYR', 1),
];

/// The converter's first currency per screen language.
const defaultCurrency = <AppLocale, String>{
  AppLocale.ko: 'USD',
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

const currencyNames = <String, String>{
  'USD': '미화 달러',
  'EUR': '유로',
  'JPY': '일본 엔',
  'CNY': '중국 위안',
  'TWD': '대만 달러',
  'HKD': '홍콩 달러',
  'SGD': '싱가포르 달러',
  'THB': '태국 바트',
  'IDR': '인도네시아 루피아',
  'MYR': '말레이시아 링깃',
};

/// 루피아는 100 루피아가 7원쯤이라 처음 금액을 10만 루피아로 둔다.
String defaultAmount(AppLocale locale) =>
    defaultCurrency[locale] == 'IDR' ? '100000' : '100';

final _iso3 = RegExp(r'^[A-Z]{3}$');

/// Valid reference rates (3-letter code, finite positive krw and unit).
List<ExchangeRate> validRates(ExchangeSnapshot? s) => [
  for (final r in s?.rates ?? const <ExchangeRate>[])
    if (_iso3.hasMatch(r.currency) && r.krw.isFinite && r.krw > 0 && r.unit > 0)
      r,
];

/// The converter currency: the requested one, else USD, else the first.
T? pickRate<T>(List<T> rates, String requested, String Function(T) code) {
  for (final r in rates) {
    if (code(r) == requested) return r;
  }
  for (final r in rates) {
    if (code(r) == 'USD') return r;
  }
  return rates.isEmpty ? null : rates.first;
}

/// JS `Number(amount)` for a trimmed non-empty input (NaN when invalid).
double parseAmount(String amount) {
  final s = amount.trim();
  if (s.isEmpty) return double.nan;
  return double.tryParse(s) ?? double.nan;
}

/// amount × krw / unit (NaN for an invalid or negative amount).
double convert(String amount, double krw, int unit) {
  final n = parseAmount(amount);
  if (!n.isFinite || n < 0) return double.nan;
  return n * krw / unit;
}

/// Whether the amount field shows an error.
bool invalidAmount(String amount, double converted, {bool hasRate = true}) {
  if (amount.trim().isEmpty) return false;
  final n = parseAmount(amount);
  return !n.isFinite || n < 0 || (!converted.isFinite && hasRate);
}

/// Intl currency KRW (at most [decimals] fraction digits, grouped like the
/// locale): ₩ in front, except ru-RU「1 330,8 ₩」· es-ES「1330,8 KRW」·
/// vi-VN「1.330,8 ₩」(ICU 78, a no-break space before the symbol).
String krwMoney(
  double value,
  AppLocale locale, {
  int decimals = 2,
  bool signed = false,
}) {
  final body = icuNumber(value.abs(), decimals, locale.tag);
  final sign = value < 0 || (value == 0 && value.isNegative)
      ? '-'
      : signed
      ? '+'
      : '';
  return switch (locale) {
    AppLocale.ru || AppLocale.vi => '$sign$body\u00A0₩',
    AppLocale.es => '$sign$body\u00A0KRW',
    _ => '$sign₩$body',
  };
}

/// Intl number with at most 2 fraction digits (axis labels).
String axisNumber(double value, AppLocale locale) {
  final s = icuNumber(value.abs(), 2, locale.tag);
  return value < 0 ? '-$s' : s;
}

/// Signed percent with at most 2 fraction digits ('+0.12%'; Russian and
/// Spanish put a no-break space before the sign:「+0,12 %」).
String signedPercent(double percent, AppLocale locale) {
  final s = icuNumber(percent.abs(), 2, locale.tag);
  final gap = locale == AppLocale.ru || locale == AppLocale.es ? '\u00A0' : '';
  return '${percent < 0 ? '-' : '+'}$s$gap%';
}

// ── 추세 그래프 ─────────────────────────────────────────────────────────

/// ExchangeTrendChart.tsx scale(): a padded nice-step domain with 1·2·5·10
/// steps and ticks from min to max.
class NiceScale {
  const NiceScale(this.min, this.max, this.ticks, this.step);
  final double min;
  final double max;
  final List<double> ticks;
  final double step;
}

double _log10(double x) => math.log(x) / math.ln10;

NiceScale niceScale(List<double> values) {
  final low = values.reduce(math.min), high = values.reduce(math.max);
  final padding = [(high - low) * .15, high * .001, .01].reduce(math.max);
  final raw = (high - low + padding * 2) / 4;
  // JS 10 ** Math.floor(Math.log10(raw)); Math.log10 is exact on powers of 10.
  final exp = _jsLog10Floor(raw);
  final power = math.pow(10, exp).toDouble();
  final mult = [
    1,
    2,
    5,
    10,
  ].firstWhere((v) => v * power >= raw, orElse: () => 10);
  final step = mult * power;
  final min = math.max(0.0, ((low - padding) / step).floorToDouble() * step);
  final max = ((high + padding) / step).ceilToDouble() * step;
  final n = ((max - min) / step).round() + 1;
  return NiceScale(min, max, [
    for (var i = 0; i < n; i++) min + i * step,
  ], step);
}

int _jsLog10Floor(double raw) {
  var e = _log10(raw).floor();
  // Guard binary rounding of log(): keep 10^e ≤ raw < 10^(e+1).
  if (math.pow(10, e) > raw) e--;
  if (math.pow(10, e + 1) <= raw) e++;
  return e;
}

/// One history observation.
class TrendPoint {
  const TrendPoint(this.date, this.krw);
  final String date;
  final double krw;
}

final _isoDate = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Date.parse('YYYY-MM-DDT00:00:00Z') for a valid calendar date, else NaN
/// (as ms since epoch).
double dateMs(String date) {
  if (!_isoDate.hasMatch(date)) return double.nan;
  final y = int.parse(date.substring(0, 4));
  final m = int.parse(date.substring(5, 7));
  final d = int.parse(date.substring(8, 10));
  final t = DateTime.utc(y, m, d);
  if (t.year != y || t.month != m || t.day != d) return double.nan;
  return t.millisecondsSinceEpoch.toDouble();
}

const dayMs = 86400000.0;

/// The [days]-day window of observations ending at the basis date: valid
/// positive points of the series with the rate's unit, last value per date,
/// sorted by date.
List<TrendPoint> trendPoints(ExchangeSnapshot? s, String currency, int days) {
  if (s == null) return const [];
  final end = dateMs(s.basisDate);
  if (!end.isFinite) return const [];
  final start = end - (days - 1) * dayMs;
  ExchangeRate? rate;
  for (final r in s.rates) {
    if (r.currency == currency) {
      rate = r;
      break;
    }
  }
  JsonMap? series;
  for (final h in s.history) {
    if (asString(h['currency']) == currency &&
        rate != null &&
        asInt(h['unit'], -1) == rate.unit) {
      series = h;
      break;
    }
  }
  final byDate = <String, TrendPoint>{};
  for (final p in asMaps(series?['points'])) {
    final date = asString(p['date']);
    final krw = asDouble(p['krw'], double.nan);
    final t = dateMs(date);
    if (!krw.isFinite || krw <= 0 || !t.isFinite || t < start || t > end) {
      continue;
    }
    byDate.remove(date);
    byDate[date] = TrendPoint(date, krw);
  }
  return byDate.values.toList()..sort((a, b) => a.date.compareTo(b.date));
}
