// Home-currency estimates for the three languages added after the first port
// (Russian · Spanish · Vietnamese) and for the unit spellings their
// dictionaries use (вон · wones) — client/lib/home-currency.ts at 2cb10b1.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/exchange_rates_repository.dart';
import 'package:jeju_tour_flutter/features/home/exchange/exchange_logic.dart';
import 'package:jeju_tour_flutter/i18n/home_currency.dart';
import 'package:jeju_tour_flutter/i18n/locales.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Golden vectors made by running the web's home-currency.ts in Node (ICU 78)
/// with the rates of gold-currency.json: every preference × ru/es/vi × 152
/// strings, plus the вон / wones strings on the nine earlier languages.
final fixture =
    jsonDecode(
          File(
            'test/i18n/fixtures/gold-currency-ru-es-vi.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>;

/// Intl puts a no-break space between number and symbol; compare with a
/// plain one (the web's test does the same).
String sp(String s) => s.replaceAll(' ', ' ');

/// The rates of the web's scripts/test-home-currency.ts (EUR 1,500).
const webTestRates = [
  {'currency': 'USD', 'unit': 1, 'krw': 1330.8},
  {'currency': 'JPY', 'unit': 100, 'krw': 833.73},
  {'currency': 'CNY', 'unit': 1, 'krw': 199.65},
  {'currency': 'TWD', 'unit': 1, 'krw': 41.2},
  {'currency': 'THB', 'unit': 1, 'krw': 38.5},
  {'currency': 'HKD', 'unit': 1, 'krw': 171.2},
  {'currency': 'IDR', 'unit': 100, 'krw': 7.3},
  {'currency': 'MYR', 'unit': 1, 'krw': 323.6},
  {'currency': 'EUR', 'unit': 1, 'krw': 1500},
];

Future<HomeCurrency> currency(List<dynamic> rates) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(
    client: MockClient(
      (req) async => http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'success': true,
            'data': {
              'status': 'ok',
              'stale': false,
              'checkedAt': null,
              'snapshot': {
                'provider': 'bok',
                'rateType': 'reference',
                'basisDate': '2026-11-20',
                'rates': rates,
              },
            },
          }),
        ),
        200,
        headers: {'content-type': 'application/json'},
      ),
    ),
    baseUri: Uri.parse('https://www.oreumit.com/api/'),
    cookies: CommunityCookieJar(storage: MemorySecretStorage()),
  );
  final c = HomeCurrency(
    rates: ExchangeRatesRepository(api, prefs),
    prefs: prefs,
  );
  c.annotate('1원', 'en'); // asks for the rates
  await Future<void>.delayed(const Duration(milliseconds: 20));
  return c;
}

void main() {
  test('every web vector for ru · es · vi and for вон · wones', () async {
    final c = await currency(fixture['rates'] as List);
    final vectors = (fixture['vectors'] as List).cast<List<dynamic>>();
    expect(vectors.length, greaterThan(8000));
    final failures = <String>[];
    for (final v in vectors) {
      final pref = v[0] as String, locale = v[1] as String;
      final input = v[2] as String, want = v[3] as String;
      if (c.pref != pref) c.setPref(pref);
      final got = c.annotate(input, locale);
      if (got != want) {
        failures.add('[$pref $locale] "$input" → "$got" (web "$want")');
      }
    }
    expect(
      failures.take(20).toList(),
      isEmpty,
      reason: '${failures.length} mismatches',
    );
  });

  test('the screen language picks USD · EUR · USD (homeCurrency)', () async {
    final c = await currency(fixture['rates'] as List);
    (fixture['homeCurrency'] as Map<String, dynamic>).forEach((locale, want) {
      expect(c.currencyFor(locale), want, reason: locale);
    });
    expect(localeCurrency[AppLocale.ru], 'USD');
    expect(localeCurrency[AppLocale.es], 'EUR');
    expect(localeCurrency[AppLocale.vi], 'USD');
    expect(localeCurrency.keys.toSet(), AppLocale.values.toSet());
    // A chosen currency wins over the language's.
    c.setPref('JPY');
    expect(c.currencyFor('es'), 'JPY');
    expect(c.currencyFor('vi'), 'JPY');
    c.setPref('auto');
  });

  // scripts/test-home-currency.ts — the two tests added with ru and es/vi.
  test('Russian: USD estimate, вон is a unit, вонами is a word', () async {
    final c = await currency(webTestRates);
    expect(
      c.annotate('Взрослые 12,000 вон', 'ru'),
      matches(RegExp(r'^Взрослые 12,000 вон \(≈ .*9.*\$\)$')),
    );
    expect(
      sp(c.annotate('Взрослые 12,000 вон', 'ru')),
      'Взрослые 12,000 вон (≈ 9 \$)',
    );
    expect(c.annotate('5 вонами', 'ru'), '5 вонами');
  });

  test('es/vi dot-grouped won amounts keep their value; wones works', () async {
    final c = await currency(webTestRates);
    expect(c.currencyFor('es'), 'EUR');
    expect(c.currencyFor('vi'), 'USD');
    for (final lang in ['es', 'vi']) {
      String? suffix(String text) =>
          RegExp(r'\(≈.*\)$').firstMatch(sp(c.annotate(text, lang)))?[0];
      expect(suffix('12.000 won'), isNotNull);
      expect(suffix('12.000 won'), suffix('12,000 won'), reason: lang);
      expect(suffix('12.000 won'), suffix('1.2만원'), reason: lang);
      expect(suffix('12.5 won'), isNot(suffix('12.500 won')), reason: lang);
      expect(
        suffix('12.000~15.000 won'),
        suffix('12,000~15,000 won'),
        reason: lang,
      );
    }
    expect(sp(c.annotate('12.000 wones', 'es')), '12.000 wones (≈ 8 €)');
    expect(c.annotate('5 wonders', 'es'), '5 wonders');
    // English keeps reading a single dot group as a decimal.
    expect(c.annotate('12.000 won', 'en'), '12.000 won (≈ \$0)');
  });

  test('symbol after the number, separators and grouping (ICU 78)', () {
    // new Intl.NumberFormat(tag, {style:'currency', currency, …}) in Node.
    expect(sp(formatCurrency(1234.5, 'USD', 'ru')), '1 235 \$');
    expect(formatCurrency(1234567, 'USD', 'ru'), '1 234 567 \$');
    expect(sp(formatCurrency(9.02, 'EUR', 'ru')), '9 €');
    expect(sp(formatCurrency(9.5, 'EUR', 'ru')), '9,5 €');
    expect(sp(formatCurrency(12, 'TWD', 'ru')), '12 NT\$');
    expect(sp(formatCurrency(12, 'AUD', 'ru')), '12 A\$');
    // Spanish groups from five digits (minimumGroupingDigits 2).
    expect(sp(formatCurrency(1234, 'EUR', 'es')), '1234 €');
    expect(sp(formatCurrency(12345, 'EUR', 'es')), '12.345 €');
    expect(sp(formatCurrency(9999.6, 'EUR', 'es')), '10.000 €');
    expect(sp(formatCurrency(9.5, 'USD', 'es')), '9,5 US\$');
    expect(sp(formatCurrency(1439, 'JPY', 'es')), '1439 JPY');
    expect(sp(formatCurrency(164383.56, 'IDR', 'es')), '164.400 Rp');
    expect(sp(formatCurrency(1234, 'USD', 'vi')), '1.234 US\$');
    expect(sp(formatCurrency(9.5, 'GBP', 'vi')), '9,5 £');
    expect(sp(formatCurrency(37, 'MYR', 'vi')), '37 RM');
    expect(sp(formatCurrency(12, 'AUD', 'vi')), '12 AU\$');
    for (final tag in ['ru-RU', 'es-ES', 'vi-VN']) {
      expect(icuCurrencySuffix[tag]!.keys.toSet(), homeCurrencies.toSet());
    }
    expect(icuDecimal(1234.0, 0, group: '.', minGrouping: 2), '1234');
    expect(icuDecimal(12345.0, 0, group: '.', minGrouping: 2), '12.345');
    expect(icuNumber(1330.5, 2, 'ru-RU'), '1 330,5');
    expect(icuNumber(1330.5, 2, 'es-ES'), '1330,5');
    expect(icuNumber(12345.25, 2, 'es-ES'), '12.345,25');
    expect(icuNumber(1330.5, 2, 'vi-VN'), '1.330,5');
    expect(icuNumber(1330.5, 2, 'en-US'), '1,330.5');
    expect(icuNumber(1330.5, 2, 'id-ID'), '1.330,5');
  });

  test(
    'converter and chart figures (ExchangeRates.tsx, ExchangeTrendChart.tsx)',
    () {
      // Intl.NumberFormat(LOCALE_TAG, {style:'currency', currency:'KRW',
      // maximumFractionDigits}) and its signed / percent / plain forms.
      expect(sp(krwMoney(1330.8, AppLocale.ru)), '1 330,8 ₩');
      expect(sp(krwMoney(133080, AppLocale.ru, decimals: 0)), '133 080 ₩');
      expect(sp(krwMoney(-3.2, AppLocale.ru, signed: true)), '-3,2 ₩');
      expect(sp(krwMoney(3.2, AppLocale.ru, signed: true)), '+3,2 ₩');
      expect(sp(krwMoney(1330.8, AppLocale.es)), '1330,8 KRW');
      expect(sp(krwMoney(12345.67, AppLocale.es)), '12.345,67 KRW');
      expect(sp(krwMoney(1234.5, AppLocale.es, signed: true)), '+1234,5 KRW');
      expect(sp(krwMoney(1330.8, AppLocale.vi)), '1.330,8 ₩');
      expect(sp(krwMoney(-3.2, AppLocale.vi, signed: true)), '-3,2 ₩');
      expect(krwMoney(1330.8, AppLocale.vi), '1.330,8 ₩');
      expect(krwMoney(1330.8, AppLocale.ms), '₩1,330.8');
      expect(signedPercent(0.12, AppLocale.ru), '+0,12 %');
      expect(signedPercent(-3.45, AppLocale.es), '-3,45 %');
      expect(signedPercent(0.12, AppLocale.vi), '+0,12%');
      expect(signedPercent(0.12, AppLocale.id), '+0,12%');
      expect(signedPercent(0.12, AppLocale.en), '+0.12%');
      expect(sp(axisNumber(1330.5, AppLocale.ru)), '1 330,5');
      expect(axisNumber(1330.5, AppLocale.es), '1330,5');
      expect(axisNumber(12345.25, AppLocale.vi), '12.345,25');
      expect(axisNumber(-0.75, AppLocale.ru), '-0,75');
      expect(defaultCurrency[AppLocale.ru], 'USD');
      expect(defaultCurrency[AppLocale.es], 'EUR');
      expect(defaultCurrency[AppLocale.vi], 'USD');
      expect(defaultCurrency.keys.toSet(), AppLocale.values.toSet());
      expect(defaultAmount(AppLocale.es), '100');
    },
  );
}
