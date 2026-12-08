// A second start within 12 hours: the kept rates ('oreum-krw-rates') are in
// the repository from its creation, so the first won amount is drawn with
// its estimate and nothing is announced while widgets build. Before, the
// first t() of an amount called ensure(), which took the kept copy and
// notified inside the build: 'Tried to modify a provider while the widget
// tree was building' and 'setState() or markNeedsBuild() called during
// build', and that amount stayed without its estimate
// (client/lib/home-currency.ts ensureRates emits during render, where
// React's external-store hook tolerates it).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/exchange_rates_repository.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/rules/harness.dart';

/// Counts GET /api/exchange-rates; answers one USD rate (1,000 won).
({ApiClient api, int Function() rateCalls}) _api() {
  var calls = 0;
  final api = ApiClient(
    client: MockClient((request) async {
      if (request.url.path.endsWith('/exchange-rates')) calls++;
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
                'basisDate': '2026-12-08',
                'rates': [
                  {'currency': 'USD', 'unit': 1, 'krw': 1000},
                ],
              },
            },
          }),
        ),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
    baseUri: Uri.parse('https://www.oreumit.com/api/'),
    cookies: CommunityCookieJar(storage: MemorySecretStorage()),
  );
  return (api: api, rateCalls: () => calls);
}

String _kept(DateTime at) => jsonEncode({
  'at': at.millisecondsSinceEpoch,
  'basisDate': '2026-12-07',
  'perUnit': {'USD': 1200.0},
});

String _sp(String s) => s.replaceAll(' ', ' ');

void main() {
  tearDown(() => I18n.install(I18n()));

  testWidgets('kept rates and a Russian screen: no error during the first '
      'build, and the first won amount has its estimate', (tester) async {
    SharedPreferences.setMockInitialValues({
      I18n.localeKey: 'ru',
      ExchangeRatesRepository.key: _kept(DateTime.now()),
    });
    final prefs = await SharedPreferences.getInstance();
    final fake = _api();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWithValue(fake.api),
      ],
    );
    // The app's own engine, not an override.
    final i18n = container.read(i18nProvider);
    for (final d in AppLocale.ru.fetchPlan) {
      i18n.putDictionary(d, dictionary(d));
    }
    var announced = 0;
    container.read(exchangeRatesRepositoryProvider).addListener(() {
      announced++;
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) => Directionality(
            textDirection: TextDirection.ltr,
            child: I18nScope(
              i18n: ref.watch(i18nProvider),
              child: Builder(
                builder: (context) => Column(
                  children: [
                    Text(context.t('커뮤니티')),
                    Text(context.t('12,000원')),
                    Text(ref.watch(translatorProvider)('입장료 5,000원')),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    List<String> texts() => [
      for (final e in find.byType(Text).evaluate())
        _sp((e.widget as Text).data!),
    ];
    const want = ['Сообщество', '12,000원 (≈ 10 \$)', '입장료 5,000원 (≈ 4,2 \$)'];
    expect(texts(), want, reason: 'the first frame');
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(texts(), want);
    expect(announced, 0, reason: 'nothing changed after creation');
    expect(fake.rateCalls(), 0, reason: 'the kept copy is fresh: no request');
    expect(identical(container.read(i18nProvider), i18n), isTrue);
    expect(identical(I18n.instance, i18n), isTrue);

    // Ends the machine-translation queue's timers under the test clock.
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  group('the kept copy is read when the repository is created', () {
    Future<
      ({
        ExchangeRatesRepository repo,
        int Function() rateCalls,
        int Function() announced,
      })
    >
    repoWith(Map<String, Object> initial, {DateTime Function()? clock}) async {
      SharedPreferences.setMockInitialValues(initial);
      final prefs = await SharedPreferences.getInstance();
      final fake = _api();
      final repo = ExchangeRatesRepository(fake.api, prefs, clock: clock);
      addTearDown(repo.dispose);
      var announced = 0;
      repo.addListener(() => announced++);
      return (
        repo: repo,
        rateCalls: fake.rateCalls,
        announced: () => announced,
      );
    }

    test(
      'a copy younger than 12 hours is in use at once; neither a request '
      'nor a notification, and the session has not asked the server',
      () async {
        final now = DateTime(2026, 12, 8, 12);
        final r = await repoWith({
          ExchangeRatesRepository.key: _kept(
            now.subtract(const Duration(hours: 11, minutes: 59)),
          ),
        }, clock: () => now);
        expect(r.repo.perUnit, {'USD': 1200.0});
        expect(r.repo.value?.basisDate, '2026-12-07');
        expect(r.repo.basisDate, '2026-12-07');
        expect(r.repo.fetched, isFalse);
        await r.repo.ensure();
        expect(r.rateCalls(), 0);
        expect(r.announced(), 0);
        expect(r.repo.fetched, isFalse);

        // The one-time re-fetch for a currency the kept rates lack still runs.
        await r.repo.ensure(fresh: true);
        expect(r.rateCalls(), 1);
        expect(r.announced(), 1);
        expect(r.repo.fetched, isTrue);
        expect(r.repo.perUnit, {'USD': 1000.0});
        expect(r.repo.basisDate, '2026-12-08');
      },
    );

    test('a copy of 12 hours or older is not used: the first ensure() asks '
        'the server', () async {
      final now = DateTime(2026, 12, 8, 12);
      final r = await repoWith({
        ExchangeRatesRepository.key: _kept(
          now.subtract(const Duration(hours: 12)),
        ),
      }, clock: () => now);
      expect(r.repo.perUnit, isNull);
      expect(r.repo.fetched, isFalse);
      await r.repo.ensure();
      expect(r.rateCalls(), 1);
      expect(r.announced(), 1);
      expect(r.repo.perUnit, {'USD': 1000.0});
    });

    test('an unreadable or invalid copy is ignored', () async {
      for (final bad in [
        'not json',
        '{"at":"x","perUnit":{"USD":1200}}',
        jsonEncode({
          'at': DateTime.now().millisecondsSinceEpoch,
          'basisDate': '2026-12-07',
          'perUnit': {'USD': 0},
        }),
      ]) {
        final r = await repoWith({ExchangeRatesRepository.key: bad});
        expect(r.repo.perUnit, isNull, reason: bad);
        await r.repo.ensure();
        expect(r.rateCalls(), 1, reason: bad);
        expect(r.repo.perUnit, {'USD': 1000.0}, reason: bad);
      }
    });
  });
}
