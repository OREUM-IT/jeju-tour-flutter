import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/exchange_rates_repository.dart';
import 'package:jeju_tour_flutter/i18n/home_currency.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Rates used by the web's scripts/test-home-currency.ts (2026-11-20) plus
/// the other five currencies; the golden vectors were produced by running the
/// web's client/lib/home-currency.ts in Node 24 (ICU 78) with these rates.
final fixture =
    jsonDecode(File('test/i18n/fixtures/gold-currency.json').readAsStringSync())
        as Map<String, dynamic>;

String sp(String s) => s.replaceAll(' ', ' ');

class Harness {
  Harness(this.prefs, this.repo, this.currency, this.calls);
  final SharedPreferences prefs;
  final ExchangeRatesRepository repo;
  final HomeCurrency currency;
  final List<int> calls;
}

Future<Harness> harness({
  Map<String, Object> initial = const {},
  List<Map<String, Object?>>? rates,
}) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final calls = <int>[];
  final api = ApiClient(
    client: MockClient((req) async {
      calls.add(1);
      return http.Response.bytes(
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
                'basisDate': fixture['basisDate'],
                'rates': rates ?? fixture['rates'],
              },
            },
          }),
        ),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
    baseUri: Uri.parse('https://www.oreumit.com/api/'),
    cookies: CommunityCookieJar(storage: MemorySecretStorage()),
  );
  final repo = ExchangeRatesRepository(api, prefs);
  return Harness(prefs, repo, HomeCurrency(rates: repo, prefs: prefs), calls);
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  test(
    'every web conformance vector (12k strings × locales × currencies)',
    () async {
      final h = await harness();
      expect(h.currency.annotate('1원', 'en'), '1원', reason: 'rates requested');
      await settle();
      final vectors = (fixture['vectors'] as List).cast<List<dynamic>>();
      expect(vectors.length, greaterThan(10000));
      var failures = <String>[];
      for (final v in vectors) {
        final pref = v[0] as String, locale = v[1] as String;
        final input = v[2] as String, want = v[3] as String;
        if (h.currency.pref != pref) h.currency.setPref(pref);
        final got = h.currency.annotate(input, locale);
        if (got != want) {
          failures.add('[$pref $locale] "$input" → "$got" (web "$want")');
        }
      }
      expect(
        failures.take(20).toList(),
        isEmpty,
        reason: '${failures.length} mismatches',
      );
    },
  );

  test(
    'before the rates arrive the text is unchanged; then estimates',
    () async {
      final h = await harness();
      expect(h.currency.annotate('라떼 8,000원', 'en'), '라떼 8,000원');
      await settle();
      expect(h.calls.length, 1);
      expect(h.currency.annotate('라떼 8,000원', 'en'), '라떼 8,000원 (≈ \$6)');
      expect(
        h.currency.annotate('Latte 8,000 won · KRW 12,000 · ₩5,000', 'en'),
        'Latte 8,000 won (≈ \$6) · KRW 12,000 (≈ \$9) · ₩5,000 (≈ \$3.8)',
      );
      expect(
        h.currency.annotate('성인 1.2만원 · 5천원', 'en'),
        '성인 1.2만원 (≈ \$9) · 5천원 (≈ \$3.8)',
      );
      expect(
        h.currency.annotate('12,000~15,000원', 'en'),
        '12,000~15,000원 (≈ \$9–\$11)',
      );
      expect(
        h.currency.annotate('입장료 119,000원', 'ja'),
        '입장료 119,000원 (≈ ￥14,273)',
      );
      expect(
        h.currency.annotate(
          'Children 11,000 wonGroup - Adults 12,000 won',
          'en',
        ),
        'Children 11,000 won (≈ \$8.3)Group - Adults 12,000 won (≈ \$9)',
      );
      expect(h.currency.annotate('5 wonders', 'en'), '5 wonders');
      expect(
        h.currency.annotate('成人 15,000원', 'zh-TW'),
        contains('(≈ NT\$364)'),
      );
      expect(
        h.currency.annotate('成人 12,000韓圜', 'yue'),
        '成人 12,000韓圜 (≈ HK\$70)',
      );
      expect(
        h.currency.annotate('2026년 11월 20일 · 3곳 · 10:00', 'en'),
        '2026년 11월 20일 · 3곳 · 10:00',
      );
      final once = h.currency.annotate('8,000원', 'en');
      expect(h.currency.annotate(once, 'en'), once, reason: 'never twice');
      expect(h.currency.annotate('8,000원', 'ko'), '8,000원');
    },
  );

  test(
    'Indonesian rupiah (100 Rp steps, dot grouping) and Malaysian ringgit',
    () async {
      final h = await harness();
      h.currency.annotate('1원', 'id');
      await settle();
      String a(String s, String l) => sp(h.currency.annotate(s, l));
      expect(a('Dewasa 12,000 won', 'id'), 'Dewasa 12,000 won (≈ Rp 164,400)');
      expect(a('Dewasa 12.000 won', 'id'), 'Dewasa 12.000 won (≈ Rp 164.400)');
      expect(
        a('Rp? 1.250.000 won', 'id'),
        'Rp? 1.250.000 won (≈ Rp 17.123.300)',
      );
      expect(
        a('Dewasa 12,000 won · anak 1.500 won', 'id'),
        'Dewasa 12,000 won (≈ Rp 164,400) · anak 1.500 won (≈ Rp 20,500)',
      );
      expect(a('12.5 won', 'id'), '12.5 won (≈ Rp 171)');
      expect(a('12.000 won', 'en'), '12.000 won (≈ \$0)');
      expect(
        a('Kopi 3,000 won · ₩12,000', 'ms'),
        'Kopi 3,000 won (≈ RM 9.3) · ₩12,000 (≈ RM 37)',
      );
      expect(a('12.000 won', 'ms'), '12.000 won (≈ RM 0)');
    },
  );

  test(
    'currency choice: off · explicit · on Korean screens · unknown',
    () async {
      final h = await harness();
      h.currency.annotate('1원', 'en');
      await settle();
      h.currency.setPref('off');
      expect(h.currency.annotate('8,000원', 'en'), '8,000원');
      expect(h.prefs.getString(HomeCurrency.prefKey), 'off');
      h.currency.setPref('CNY');
      expect(h.currency.annotate('8,000원', 'ko'), '8,000원 (≈ CN¥40)');
      h.currency.setPref('IDR');
      expect(sp(h.currency.annotate('8,000원', 'ko')), '8,000원 (≈ Rp 109,600)');
      h.currency.setPref('XXX');
      expect(h.currency.annotate('8,000원', 'en'), '8,000원');
      h.currency.setPref('auto');
      expect(h.prefs.containsKey(HomeCurrency.prefKey), isFalse);
      expect(h.currency.currencyFor('ja'), 'JPY');
      expect(h.currency.currencyFor('yue'), 'HKD');
      expect(h.currency.currencyFor('id'), 'IDR');
      expect(h.currency.currencyFor('ms'), 'MYR');
      expect(h.currency.currencyFor('ko'), isNull);
      expect(h.currency.currencyFor('zh-HK'), isNull);
      expect(h.currency.basisDate, '2026-11-20');
    },
  );

  test('kept rates without the chosen currency are re-fetched once', () async {
    final h = await harness(
      initial: {
        'oreum-krw-rates': jsonEncode({
          'at': DateTime.now().millisecondsSinceEpoch,
          'basisDate': '2026-11-19',
          'perUnit': {'USD': 1330.8, 'JPY': 8.3373},
        }),
      },
    );
    // The kept copy is in use from the repository's creation (the web takes
    // it on the first call and re-renders; in Flutter that first call is
    // inside a build): the very first amount has its estimate.
    final v0 = h.currency.version;
    expect(
      h.currency.annotate('Latte 8,000 won', 'en'),
      'Latte 8,000 won (≈ \$6)',
    );
    expect(h.currency.version, v0, reason: 'nothing announced');
    expect(h.currency.basisDate, '2026-11-19');
    expect(h.repo.fetched, isFalse);
    expect(h.calls, isEmpty, reason: 'cached currency: no request');
    expect(h.currency.annotate('Dewasa 12,000 won', 'ms'), 'Dewasa 12,000 won');
    await settle();
    expect(h.calls.length, 1);
    expect(
      sp(h.currency.annotate('Dewasa 12,000 won', 'ms')),
      'Dewasa 12,000 won (≈ RM 37)',
    );
    expect(h.currency.basisDate, '2026-11-20');
    final kept = jsonDecode(h.prefs.getString('oreum-krw-rates')!) as Map;
    expect((kept['perUnit'] as Map)['IDR'], greaterThan(0));
    h.currency.setPref('auto');
    h.currency.annotate('8,000 won', 'zh-HK');
    await settle();
    expect(h.calls.length, 1, reason: 'unknown locale asks nothing');
  });

  test('version bumps when rates arrive or the choice changes', () async {
    final h = await harness();
    final v0 = h.currency.version;
    h.currency.annotate('8,000원', 'en');
    await settle();
    expect(h.currency.version, greaterThan(v0));
    final v1 = h.currency.version;
    h.currency.setPref('EUR');
    expect(h.currency.version, v1 + 1);
  });

  test('ICU decimal rounding uses the shortest representation, half up', () {
    expect(icuDecimal(1.005, 2), '1.01');
    expect(icuDecimal(0.05, 1), '0.1');
    expect(icuDecimal(9.95, 1), '10');
    expect(icuDecimal(1234567.0, 0), '1,234,567');
    expect(icuDecimal(999.5, 0), '1,000');
    expect(icuDecimal(1234.5, 1, group: '.', decimal: ','), '1.234,5');
    expect(formatCurrency(12, 'TWD', 'zh-TW'), 'NT\$12');
    expect(formatCurrency(12, 'SGD', 'en'), 'SGD 12');
    expect(formatCurrency(12, 'CNY', 'ja'), '元 12');
  });
}
