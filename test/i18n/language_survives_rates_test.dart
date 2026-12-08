// The chosen language outlives data updates: the i18n engine is built once
// (main() boots it once) and must not be replaced when the exchange-rate
// repository — a ChangeNotifierProvider — announces new rates. Before the fix
// i18nProvider watched that provider, so GET /api/exchange-rates 200 swapped
// in a fresh engine without dictionaries and every non-Korean screen turned
// Korean (client/i18n/index.tsx keeps one module-level state on the web).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/app/app.dart';
import 'package:jeju_tour_flutter/app/bottom_nav.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_harness.dart';
import '../features/rules/harness.dart';

http.Response _json(Object? data) => http.Response.bytes(
  utf8.encode(jsonEncode({'success': true, 'data': data})),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// GET /api/exchange-rates answers 200 with one USD rate (1,200 won); every
/// other request gets the app harness's empty success envelope.
({ApiClient api, int Function() rateCalls}) _api() {
  var calls = 0;
  final api = ApiClient(
    client: MockClient((request) async {
      if (request.url.path.endsWith('/exchange-rates')) {
        calls++;
        return _json({
          'status': 'ok',
          'stale': false,
          'checkedAt': null,
          'snapshot': {
            'provider': 'bok',
            'rateType': 'reference',
            'basisDate': '2026-11-20',
            'rates': [
              {'currency': 'USD', 'unit': 1, 'krw': 1200},
            ],
          },
        });
      }
      return _json({
        'hubs': [
          {'id': 'airport', 'name': '제주국제공항'},
        ],
      });
    }),
    baseUri: Uri.parse('https://www.oreumit.com/api/'),
    cookies: CommunityCookieJar(storage: MemorySecretStorage()),
  );
  return (api: api, rateCalls: () => calls);
}

final _dictionaries = <AppLocale, Map<String, String>>{};

/// A container whose own i18n engine (not an override) starts in Russian with
/// the bundled dictionaries in place, as after main()'s boot().
Future<({ProviderContainer container, I18n i18n, int Function() rateCalls})>
_russianContainer() async {
  SharedPreferences.setMockInitialValues({I18n.localeKey: 'ru'});
  final prefs = await SharedPreferences.getInstance();
  final fake = _api();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      apiClientProvider.overrideWithValue(fake.api),
      initialLocationProvider.overrideWithValue('/home'),
    ],
  );
  final i18n = container.read(i18nProvider);
  for (final d in AppLocale.ru.fetchPlan) {
    i18n.putDictionary(d, _dictionaries[d] ??= dictionary(d));
  }
  return (container: container, i18n: i18n, rateCalls: fake.rateCalls);
}

void main() {
  tearDown(() => I18n.install(I18n()));

  test('the i18n engine is the same object after the rate repository '
      'notified twice, and it is still Russian', () async {
    final c = await _russianContainer();
    addTearDown(c.container.dispose);
    final i18n = c.i18n;
    expect(i18n.locale, AppLocale.ru);
    expect(i18n.t('커뮤니티'), 'Сообщество');
    expect(identical(I18n.instance, i18n), isTrue);
    // Keep the provider listened to, as the app's root widget does.
    final seen = <I18n>[];
    final sub = c.container.listen(i18nProvider, (_, next) => seen.add(next));
    addTearDown(sub.close);

    final repo = c.container.read(exchangeRatesRepositoryProvider);
    var notified = 0;
    repo.addListener(() => notified++);
    await repo.ensure(fresh: true);
    await repo.ensure(fresh: true);
    await Future<void>.delayed(Duration.zero);
    expect(c.rateCalls(), 2);
    expect(notified, 2);

    expect(identical(c.container.read(i18nProvider), i18n), isTrue);
    expect(seen, isEmpty, reason: 'no new engine was announced');
    expect(identical(I18n.instance, i18n), isTrue);
    expect(i18n.locale, AppLocale.ru);
    expect(i18n.dictReady(AppLocale.ru), isTrue);
    expect(I18n.instance.t('커뮤니티'), 'Сообщество');
    expect(c.container.read(translatorProvider)('커뮤니티'), 'Сообщество');
    // The estimate uses the rates that arrived (HomeCurrency listens itself).
    expect(i18n.t('12,000원').replaceAll('\u00a0', ' '), '12,000원 (≈ 10 \$)');
  });

  testWidgets('a screen in Russian keeps its Russian text when the rates '
      'arrive, and its won amount gains the estimate', (tester) async {
    final c = await _russianContainer();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c.container,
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
                    Text(ref.watch(translatorProvider)('내 여행')),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Сообщество'), findsOneWidget);
    expect(find.text('Мои поездки'), findsOneWidget);
    // No rates yet: the amount alone (drawing it asked for them).
    expect(find.text('12,000원'), findsOneWidget);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(c.rateCalls(), 1);
    expect(find.text('Сообщество'), findsOneWidget);
    expect(find.text('커뮤니티'), findsNothing);
    expect(find.text('Мои поездки'), findsOneWidget);
    expect(find.text('12,000원'), findsNothing);
    expect(find.textContaining('12,000원 (≈ 10'), findsOneWidget);
    expect(identical(I18n.instance, c.i18n), isTrue);

    // Ends the machine-translation queue's timers under the test clock.
    await tester.pumpWidget(const SizedBox.shrink());
    c.container.dispose();
  });

  testWidgets('the whole app started in Russian stays Russian after '
      'GET /api/exchange-rates answered 200', (tester) async {
    ShellState.resetForTest();
    ShellState.introSeen = true;
    ShellState.welcomeHandled = true;
    addTearDown(ShellState.resetForTest);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadPretendard();
    final c = await _russianContainer();
    addTearDown(c.container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c.container,
        child: const OreumApp(listenAppLinks: false),
      ),
    );
    await tester.pumpAndSettle();
    Finder inNav(String text) => find.descendant(
      of: find.byType(AppBottomNav),
      matching: find.text(text),
    );
    expect(inNav('Сообщество'), findsOneWidget);

    // The rates arrive (twice: a fresh answer after the first one).
    final repo = c.container.read(exchangeRatesRepositoryProvider);
    await repo.ensure(fresh: true);
    await tester.pumpAndSettle();
    await repo.ensure(fresh: true);
    await tester.pumpAndSettle();
    expect(c.rateCalls(), greaterThanOrEqualTo(2));
    expect(repo.perUnit, {'USD': 1200.0});

    expect(tester.takeException(), isNull);
    expect(identical(c.container.read(i18nProvider), c.i18n), isTrue);
    expect(identical(I18n.instance, c.i18n), isTrue);
    expect(inNav('Сообщество'), findsOneWidget);
    expect(inNav('커뮤니티'), findsNothing);
    expect(inNav('Мои поездки'), findsOneWidget);
    await unpumpApp(tester);
  });
}
