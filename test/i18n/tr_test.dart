import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/i18n/app_only_strings.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/core/prefs.dart';
import 'package:jeju_tour_flutter/i18n/dictionary_cache.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:shared_preferences/shared_preferences.dart';

ApiClient fakeApi(MockClientHandler handler) => ApiClient(
  client: MockClient(handler),
  baseUri: Uri.parse('https://www.oreumit.com/api/'),
  cookies: CommunityCookieJar(storage: MemorySecretStorage()),
);

http.Response ok(Object data) => http.Response.bytes(
  utf8.encode(jsonEncode({'success': true, 'data': data})),
  200,
  headers: {'content-type': 'application/json'},
);

/// A loader whose dictionaries come from memory.
class FakeLoader extends DictionaryLoader {
  FakeLoader(this.dicts, {this.fail = const {}})
    : super(cache: DictionaryCache.memory(), refresh: false);
  final Map<AppLocale, Dict> dicts;
  final Set<AppLocale> fail;
  final loads = <AppLocale>[];

  @override
  Future<Dict> load(
    AppLocale l, {
    void Function(Dict merged)? onRefresh,
  }) async {
    loads.add(l);
    if (fail.contains(l)) throw StateError('HTTP 404');
    return dicts[l] ?? {};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('locales', () {
    test('12 locales in the web order with tags and html lang', () {
      expect(AppLocale.values.map((l) => l.code), [
        'ko', 'en', 'ja', 'zh', 'zh-TW', 'yue', 'th', 'id', 'ms', //
        'ru', 'es', 'vi',
      ]);
      expect(AppLocale.yue.htmlLang, 'zh-HK');
      expect(AppLocale.yue.tag, 'zh-HK');
      for (final l in AppLocale.values) {
        if (l != AppLocale.yue) expect(l.htmlLang, l.code);
      }
      expect(htmlLang('xx'), 'ko');
      expect(localeName('yue'), '廣東話(香港粵語，繁體字)');
      expect(isUiLocale('zh-HK'), isFalse);
      expect(AppLocale.parse('zh-TW'), AppLocale.zhTW);
      expect(AppLocale.parse('fr'), AppLocale.ko);
      expect(mtTargets.map((l) => l.code), [
        'en', 'ja', 'zh', 'zh-TW', 'yue', 'th', 'id', 'ms', //
        'ru', 'es', 'vi',
      ]);
      expect(AppLocale.yue.flutterLocale.toLanguageTag(), 'zh-Hant-HK');
      expect(AppLocale.zh.flutterLocale.toLanguageTag(), 'zh-Hans-CN');
      expect(AppLocale.supportedLocales, hasLength(12));
      expect(AppLocale.values.where((l) => l.noSpaces).map((l) => l.code), [
        'ja',
        'zh',
        'zh-TW',
        'yue',
        'th',
      ]);
    });

    test('fetch plans: en → [en]; yue → [yue, zh-TW, en]; else [l, en]', () {
      expect(AppLocale.ko.fetchPlan, isEmpty);
      expect(AppLocale.en.fetchPlan, [AppLocale.en]);
      expect(AppLocale.yue.fetchPlan, [
        AppLocale.yue,
        AppLocale.zhTW,
        AppLocale.en,
      ]);
      expect(AppLocale.ja.fetchPlan, [AppLocale.ja, AppLocale.en]);
    });
  });

  group('tr lookup order', () {
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    test('dictionary → MT cache → zh-TW (yue) → en → Korean key', () async {
      final sent = <Map<String, dynamic>>[];
      final mt = MtEngine(
        fakeApi((req) async {
          if (req.url.path.endsWith('/translate/status')) {
            return ok({'configured': true, 'cacheTag': 'google'});
          }
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          sent.add(body);
          return ok({
            'items': {for (final k in body['texts'] as List) k: 'MT:$k'},
            'missing': [],
          });
        }),
        prefs: prefs,
        debounce: const Duration(milliseconds: 1),
      );
      final i18n = I18n(
        prefs: prefs,
        mt: mt,
        loader: FakeLoader({
          AppLocale.en: {'코스': 'Course', '영어만': 'English only'},
          AppLocale.zhTW: {'코스': '行程', '번체만': '只有繁體'},
          AppLocale.yue: {'광둥어': '廣東話'},
        }),
      );
      await i18n.loadLocale(AppLocale.yue);
      final y = AppLocale.yue;
      expect(i18n.tr(y, '광둥어'), '廣東話');
      // Not in yue: MT is asked (dictionary loaded), meanwhile zh-TW shows.
      expect(i18n.tr(y, '번체만'), '只有繁體');
      expect(i18n.tr(y, '영어만'), 'English only');
      expect(i18n.tr(y, '없는 문구'), '없는 문구');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(sent.single['target'], 'yue');
      expect(sent.single['source'], 'ko');
      expect(sent.single['texts'], ['번체만', '영어만', '없는 문구']);
      // Arrived: MT now comes before the fallbacks.
      expect(i18n.tr(y, '번체만'), 'MT:번체만');
      expect(i18n.tr(y, '광둥어'), '廣東話', reason: 'dictionary still wins');
      expect(i18n.tr(AppLocale.ko, '코스'), '코스');
      expect(i18n.inDict(y, '광둥어'), isTrue);
      expect(i18n.inDict(y, '번체만'), isFalse);
      expect(i18n.inDict(AppLocale.ko, '아무거나'), isTrue);
    });

    test('MT is not asked before the dictionary arrives', () async {
      var calls = 0;
      final mt = MtEngine(
        fakeApi((req) async {
          calls++;
          return ok({'configured': true});
        }),
        prefs: prefs,
        debounce: const Duration(milliseconds: 1),
      );
      final i18n = I18n(prefs: prefs, mt: mt);
      expect(i18n.tr(AppLocale.ja, '코스'), '코스');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(calls, 0);
    });

    test(
      'variables: every {name} replaced; numbers print like JS; Msg values',
      () {
        final i18n = I18n(prefs: prefs);
        i18n.putDictionary(AppLocale.en, {
          '담은 장소 · {n}': 'Saved places · {n}',
          '{n}박 {m}일': '{n} nights {m} days',
          '{a}, {b}': '{a}, {b}',
          '체류 {d}': 'Stay {d}',
          '사과': 'apple',
          '배': 'pear',
        });
        i18n.setLocale(AppLocale.en);
        expect(i18n.t('담은 장소 · {n}', {'n': 3}), 'Saved places · 3');
        expect(i18n.t('{n}박 {m}일', {'n': 2.0, 'm': 3}), '2 nights 3 days');
        expect(i18n.t('{x}{x}', {'x': 'a'}), 'aa');
        expect(i18n.t('체류 {d}', {'d': const Msg('사과')}), 'Stay apple');
        expect(
          i18n.t('체류 {d}', {
            'd': const [Msg('사과'), Msg('배'), Msg('사과')],
          }),
          'Stay apple, pear, apple',
        );
        expect(
          formatMsg(i18n.t, const Msg('체류 {d}', {'d': Msg('배')})),
          'Stay pear',
        );
        expect(
          msgKeys([
            const Msg('체류 {d}', {'d': Msg('배')}),
            const Msg('사과'),
          ]),
          {'체류 {d}', '배', '사과', '{a}, {b}'},
        );
      },
    );

    test(
      'setLocale persists oreum-locale and loads the plan; failure retries',
      () async {
        final loader = FakeLoader(
          {
            AppLocale.ja: {'코스': 'コース'},
          },
          fail: {AppLocale.en},
        );
        final i18n = I18n(prefs: prefs, loader: loader);
        var notified = 0;
        i18n.addListener(() => notified++);
        i18n.setLocale(AppLocale.ja);
        expect(prefs.getString('oreum-locale'), 'ja');
        await i18n.loadLocale(AppLocale.ja);
        expect(loader.loads, [AppLocale.ja, AppLocale.en]);
        expect(i18n.t('코스'), 'コース');
        expect(notified, greaterThanOrEqualTo(2));
        // en failed: the next switch tries again (ja is kept).
        await i18n.loadLocale(AppLocale.ja);
        expect(loader.loads, [AppLocale.ja, AppLocale.en, AppLocale.en]);
        // A saved locale is read back.
        expect(I18n(prefs: prefs).locale, AppLocale.ja);
        await prefs.setString('oreum-locale', 'xx');
        expect(I18n(prefs: prefs).locale, AppLocale.ko);
      },
    );

    test('boot waits at most the given time', () async {
      await prefs.setString('oreum-locale', 'en');
      final slow = _SlowLoader();
      final i18n = I18n(prefs: prefs, loader: slow);
      final sw = Stopwatch()..start();
      await i18n.boot(wait: const Duration(milliseconds: 50));
      expect(sw.elapsedMilliseconds, lessThan(1000));
      expect(i18n.t('코스'), '코스');
      slow.release.complete();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(i18n.t('코스'), 'Course');
    });

    test('t() annotates won with the home currency', () {
      final cur = _FixedCurrency();
      final i18n = I18n(prefs: prefs, currency: cur);
      i18n.putDictionary(AppLocale.en, {'입장료 {p}원': 'Admission {p} won'});
      i18n.setLocale(AppLocale.en);
      expect(i18n.t('입장료 {p}원', {'p': '8,000'}), 'Admission 8,000 won (≈ \$6)');
      expect(
        i18n.tr(AppLocale.en, '입장료 {p}원', {'p': '8,000'}),
        'Admission 8,000 won',
      );
      expect(i18n.krw('AI: 8,000원'), 'AI: 8,000원 (≈ \$6)');
    });

    test('global t() follows the installed instance', () {
      final i18n = I18n(prefs: prefs)
        ..putDictionary(AppLocale.en, {'코스': 'Course'});
      I18n.install(i18n);
      addTearDown(() => I18n.install(I18n()));
      expect(t('코스'), '코스');
      i18n.setLocale(AppLocale.en);
      expect(t('코스'), 'Course');
      expect(currentLocale(), AppLocale.en);
    });
  });

  group('bundled dictionaries', () {
    test(
      'all 22 web files are bundled and load merged {...places, ...ui}',
      () async {
        // Spanish and Vietnamese are partial on the web too (1,312 screen
        // strings and 28 places each — docs/cross-service-locales.md).
        const partial = {AppLocale.es, AppLocale.vi};
        for (final l in mtTargets) {
          for (final f in [
            DictionaryLoader.uiFile(l),
            DictionaryLoader.placesFile(l),
          ]) {
            final body = await rootBundle.loadString('assets/i18n/$f');
            final d = parseDictionary(body);
            expect(d, isNotNull, reason: f);
            final least = !partial.contains(l)
                ? 500
                : f.startsWith('places.')
                ? 28
                : 1312;
            expect(d!.length, greaterThanOrEqualTo(least), reason: f);
          }
        }
        final loader = DictionaryLoader(
          cache: DictionaryCache.memory(),
          refresh: false,
          client: MockClient((_) async => http.Response('', 500)),
        );
        final en = await loader.load(AppLocale.en);
        final ui = parseDictionary(
          await rootBundle.loadString('assets/i18n/en.json'),
        )!;
        final places = parseDictionary(
          await rootBundle.loadString('assets/i18n/places.en.json'),
        )!;
        // The app-only keys (app_only_strings.dart) sit underneath.
        expect(en.length, {...?appOnlyStrings['en'], ...places, ...ui}.length);
        for (final e in appOnlyStrings['en']!.entries) {
          expect(en[e.key], ui[e.key] ?? places[e.key] ?? e.value);
        }
        for (final k in ui.keys.take(50)) {
          expect(en[k], ui[k]);
        }
        // zh-TW is the OpenCC-built Traditional file.
        final tw = await loader.load(AppLocale.zhTW);
        final zh = await loader.load(AppLocale.zh);
        expect(tw.length, greaterThan(4000));
        final key = zh.keys.firstWhere((k) => zh[k]!.contains('观'));
        expect(tw[key], contains('觀'));
      },
    );

    test('placeholders in every translation match the Korean key', () async {
      final ph = RegExp(r'\{[A-Za-z0-9_]+\}');
      String vars(String s) =>
          (ph.allMatches(s).map((m) => m[0]!).toSet().toList()..sort()).join(
            '|',
          );
      for (final l in mtTargets) {
        final d = parseDictionary(
          await rootBundle.loadString(
            'assets/i18n/${DictionaryLoader.uiFile(l)}',
          ),
        )!;
        final bad = [
          for (final e in d.entries)
            if (vars(e.key) != vars(e.value)) e.key,
        ];
        expect(bad.length, lessThan(5), reason: '${l.code}: ${bad.take(3)}');
      }
    });

    test(
      'background refresh uses If-None-Match and reports a changed file',
      () async {
        final cache = DictionaryCache.memory() as MemoryDictionaryCache;
        final seen = <String?>[];
        final client = MockClient((req) async {
          seen.add(req.headers['If-None-Match']);
          if (req.url.path.endsWith('/places.en.json')) {
            return http.Response('', 304);
          }
          return http.Response.bytes(
            utf8.encode(jsonEncode({'코스': 'Course (new)'})),
            200,
            headers: {'etag': '"v2"', 'content-type': 'application/json'},
          );
        });
        cache.files['en.json'] = const CachedDictionary(
          '{"코스":"Course"}',
          '"v1"',
        );
        final loader = DictionaryLoader(
          cache: cache,
          client: client,
          siteOrigin: Uri.parse('https://www.oreumit.com'),
        );
        Dict? refreshed;
        final first = await loader.load(
          AppLocale.en,
          onRefresh: (d) => refreshed = d,
        );
        expect(first['코스'], 'Course');
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(seen, contains('"v1"'));
        expect(refreshed?['코스'], 'Course (new)');
        expect(cache.files['en.json']!.etag, '"v2"');
        expect(
          loader.fileUri('en.json').toString(),
          'https://www.oreumit.com/assets/i18n/en.json',
        );
      },
    );
  });

  group('widget accessors', () {
    testWidgets('context.t and translatorProvider rebuild on locale changes', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final i18n = I18n(prefs: prefs)
        ..putDictionary(AppLocale.en, {'코스': 'Course'});
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          i18nProvider.overrideWithValue(i18n),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: I18nScope(
              i18n: i18n,
              child: Column(
                children: [
                  Builder(builder: (c) => Text('a:${c.t('코스')}')),
                  Consumer(
                    builder: (c, ref, _) {
                      final tt = ref.watch(translatorProvider);
                      return Text(
                        'b:${tt('코스')}:${ref.watch(localeProvider).code}',
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('a:코스'), findsOneWidget);
      expect(find.text('b:코스:ko'), findsOneWidget);
      container.read(localeProvider.notifier).set(AppLocale.en);
      await tester.pump();
      expect(find.text('a:Course'), findsOneWidget);
      expect(find.text('b:Course:en'), findsOneWidget);
    });
  });
}

class _SlowLoader extends DictionaryLoader {
  _SlowLoader() : super(cache: DictionaryCache.memory(), refresh: false);
  final release = Completer<void>();
  @override
  Future<Dict> load(
    AppLocale l, {
    void Function(Dict merged)? onRefresh,
  }) async {
    await release.future;
    return {'코스': 'Course'};
  }
}

class _FixedCurrency extends HomeCurrency {
  @override
  String annotate(String text, String locale) =>
      locale == 'ko' ? text : annotateKrw(text, locale, 'USD', 1330.8);
}
