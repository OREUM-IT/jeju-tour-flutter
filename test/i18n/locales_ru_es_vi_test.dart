// Russian · Spanish · Vietnamese as screen languages — src/shared/locales.ts,
// client/i18n/index.tsx and client/i18n/engine.ts at 2cb10b1 (web tests
// scripts/test-i18n-prebuilt.ts and scripts/test-i18n-cross-service.ts).
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/i18n/app_only_strings.dart';
import 'package:jeju_tour_flutter/i18n/dictionary_cache.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response ok(Object data) => http.Response.bytes(
  utf8.encode(jsonEncode({'success': true, 'data': data})),
  200,
  headers: {'content-type': 'application/json'},
);

/// Serves dictionary files from memory (nothing is bundled for it).
class _NoBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => throw StateError('no $key');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ru · es · vi carry the web values of every table', () {
    // UI_LOCALES order · LOCALES (name, short) · LOCALE_NAME · HTML_LANG ·
    // LOCALE_TAG.
    expect(
      [
        for (final l in AppLocale.values.skip(9))
          [l.code, l.nativeName, l.short, l.llmName, l.htmlLang, l.tag],
      ],
      [
        ['ru', 'Русский', 'RU', 'Русский (Russian)', 'ru', 'ru-RU'],
        ['es', 'Español', 'ES', 'Español (Spanish)', 'es', 'es-ES'],
        ['vi', 'Tiếng Việt', 'VI', 'Tiếng Việt (Vietnamese)', 'vi', 'vi-VN'],
      ],
    );
    expect(AppLocale.parse('ru'), AppLocale.ru);
    expect(AppLocale.parse('es'), AppLocale.es);
    expect(AppLocale.parse('vi'), AppLocale.vi);
    expect(localeName('ru'), 'Русский (Russian)');
    expect(htmlLang('vi'), 'vi');
    expect(localeTag('es'), 'es-ES');
    // Only the exact web codes are screen languages.
    for (final v in ['ES', 'VI', 'es-ES', 'vi-VN', 'vn', 'RU', 'ru-RU', '']) {
      expect(isUiLocale(v), isFalse, reason: v);
    }
    for (final l in [AppLocale.ru, AppLocale.es, AppLocale.vi]) {
      expect(l.hasDictionary, isTrue);
      expect(l.noSpaces, isFalse, reason: 'written with spaces');
      expect(l.fallback, isNull);
      expect(l.fetchPlan, [l, AppLocale.en]);
      expect(mtTargets, contains(l));
      expect(MtEngine.cacheKey(l), 'oreum-mt-${l.code}');
      expect(DictionaryLoader.uiFile(l), '${l.code}.json');
      expect(DictionaryLoader.placesFile(l), 'places.${l.code}.json');
    }
    expect(AppLocale.ru.flutterLocale.toLanguageTag(), 'ru-RU');
    expect(AppLocale.es.flutterLocale.toLanguageTag(), 'es-ES');
    expect(AppLocale.vi.flutterLocale.toLanguageTag(), 'vi-VN');
    expect(mtTargets, AppLocale.values.where((l) => l != AppLocale.ko));
  });

  test('Material and Cupertino texts exist for all twelve languages', () {
    for (final l in AppLocale.values) {
      for (final d in GlobalMaterialLocalizations.delegates) {
        expect(d.isSupported(l.flutterLocale), isTrue, reason: '${l.code} $d');
      }
    }
  });

  test('app-only strings are translated for every dictionary language', () {
    final hangul = RegExp('[가-힣]');
    expect(appOnlyStrings.keys.toSet(), {for (final l in mtTargets) l.code});
    final keys = appOnlyStrings['en']!.keys.toSet();
    expect(keys, hasLength(7));
    for (final l in mtTargets) {
      final d = appOnlyStrings[l.code]!;
      expect(d.keys.toSet(), keys, reason: l.code);
      for (final e in d.entries) {
        expect(e.value.trim(), isNotEmpty, reason: '${l.code}: ${e.key}');
        expect(hangul.hasMatch(e.value), isFalse, reason: '${l.code}: $e');
        expect(e.value.contains('오름잇'), isFalse);
      }
    }
    for (final l in ['ru', 'es', 'vi']) {
      expect(
        appOnlyStrings[l]!['닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.'],
        contains('OREUM IT'),
      );
      expect(
        appOnlyStrings[l]!['위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.'],
        contains('2'),
      );
    }
  });

  group('a partial dictionary (es · vi)', () {
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    // scripts/test-i18n-cross-service.ts 'own static dictionary → own
    // translation cache → English fallback, with isolated queues'.
    test('own dictionary → own MT cache → English, one queue per language', () {
      return _partialLookup(prefs);
    });

    test('a language the build does not bundle is downloaded, then the '
        'places file may be missing', () async {
      final asked = <String>[];
      final loader = DictionaryLoader(
        bundle: _NoBundle(),
        cache: DictionaryCache.memory(),
        refresh: false,
        client: MockClient((req) async {
          asked.add(req.url.path);
          if (req.url.path == '/assets/i18n/es.json') {
            return http.Response.bytes(
              utf8.encode(jsonEncode({'맞춤 여행 설문': 'Cuestionario'})),
              200,
              headers: {'etag': '"e1"'},
            );
          }
          return http.Response('', 404);
        }),
      );
      final es = await loader.load(AppLocale.es);
      expect(es['맞춤 여행 설문'], 'Cuestionario');
      // The app-only strings sit underneath the web dictionary.
      expect(es['기존 등반 일정 가져오기'], appOnlyStrings['es']!['기존 등반 일정 가져오기']);
      expect(asked, ['/assets/i18n/es.json', '/assets/i18n/places.es.json']);
    });
  });

  test('the bundled ru · es · vi dictionaries load merged, without the '
      'network', () async {
    final loader = DictionaryLoader(
      cache: DictionaryCache.memory(),
      refresh: false,
      client: MockClient((_) async => http.Response('', 500)),
    );
    for (final l in [AppLocale.ru, AppLocale.es, AppLocale.vi]) {
      final d = await loader.load(l);
      final ui = parseDictionary(
        await rootBundle.loadString('assets/i18n/${l.code}.json'),
      )!;
      final places = parseDictionary(
        await rootBundle.loadString('assets/i18n/places.${l.code}.json'),
      )!;
      expect(
        d.length,
        {...?appOnlyStrings[l.code], ...places, ...ui}.length,
        reason: l.code,
      );
      // Screen strings win over place strings.
      for (final k in places.keys) {
        expect(d[k], ui[k] ?? places[k], reason: '${l.code}: $k');
      }
      expect(d['맞춤 여행 설문'], ui['맞춤 여행 설문']);
      expect(d['맞춤 여행 설문'], isNotNull, reason: l.code);
    }
  });

  test('bundled first, then the site copy: a refreshed vi.json replaces the '
      'bundled one and is cached with its ETag', () async {
    final cache = DictionaryCache.memory() as MemoryDictionaryCache;
    final asked = <String, String?>{};
    MockClient site() => MockClient((req) async {
      asked[req.url.path] = req.headers['If-None-Match'];
      if (req.url.path == '/assets/i18n/vi.json') {
        return http.Response.bytes(
          utf8.encode(jsonEncode({'홈': 'Trang chủ (mới)', '새 문구': 'Câu mới'})),
          200,
          headers: {'etag': '"vi-2"', 'content-type': 'application/json'},
        );
      }
      return http.Response('', 304);
    });
    final loader = DictionaryLoader(
      cache: cache,
      client: site(),
      siteOrigin: Uri.parse('https://www.oreumit.com'),
    );
    Dict? refreshed;
    final first = await loader.load(
      AppLocale.vi,
      onRefresh: (d) => refreshed = d,
    );
    // The bundled snapshot answers at once.
    expect(first['홈'], 'Trang chủ');
    expect(first.containsKey('새 문구'), isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(asked.keys.toSet(), {
      '/assets/i18n/vi.json',
      '/assets/i18n/places.vi.json',
    });
    expect(asked.values, everyElement(isNull), reason: 'no ETag yet');
    // The site copy wins; places and the app-only strings stay underneath.
    expect(refreshed?['홈'], 'Trang chủ (mới)');
    expect(refreshed?['새 문구'], 'Câu mới');
    expect(refreshed?['기존 등반 일정 가져오기'], appOnlyStrings['vi']!['기존 등반 일정 가져오기']);
    final places = parseDictionary(
      await rootBundle.loadString('assets/i18n/places.vi.json'),
    )!;
    expect(refreshed, containsPair(places.keys.first, places.values.first));
    expect(cache.files['vi.json']?.etag, '"vi-2"');
    expect(cache.files.containsKey('places.vi.json'), isFalse);

    // The next start reads the cached copy and asks with If-None-Match.
    asked.clear();
    final next = DictionaryLoader(
      cache: cache,
      client: site(),
      siteOrigin: Uri.parse('https://www.oreumit.com'),
    );
    final second = await next.load(AppLocale.vi);
    expect(second['홈'], 'Trang chủ (mới)');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(asked['/assets/i18n/vi.json'], '"vi-2"');
  });

  test('the engine reads the bundled files: Spanish falls back to English '
      'for a key only the master has', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final i18n = I18n(
      prefs: prefs,
      loader: DictionaryLoader(
        cache: DictionaryCache.memory(),
        refresh: false,
        client: MockClient((_) async => http.Response('', 500)),
      ),
    );
    addTearDown(i18n.dispose);
    for (final l in [AppLocale.es, AppLocale.vi]) {
      await i18n.loadLocale(l);
      expect(i18n.dictReady(l), isTrue);
      expect(i18n.dictReady(AppLocale.en), isTrue);
      final en = parseDictionary(
        await rootBundle.loadString('assets/i18n/en.json'),
      )!;
      final own = parseDictionary(
        await rootBundle.loadString('assets/i18n/${l.code}.json'),
      )!;
      final places = parseDictionary(
        await rootBundle.loadString('assets/i18n/places.${l.code}.json'),
      )!;
      final onlyEnglish = en.keys.firstWhere(
        (k) => !own.containsKey(k) && !places.containsKey(k),
      );
      expect(i18n.tr(l, onlyEnglish), en[onlyEnglish], reason: l.code);
      expect(i18n.inDict(l, onlyEnglish), isFalse);
      final ownKey = own.keys.firstWhere(en.containsKey);
      expect(i18n.tr(l, ownKey), own[ownKey]);
      expect(i18n.tr(l, '사전 어디에도 없는 문구'), '사전 어디에도 없는 문구');
    }
  });
}

Future<void> _partialLookup(SharedPreferences prefs) async {
  final sent = <Map<String, dynamic>>[];
  final mt = MtEngine(
    ApiClient(
      client: MockClient((req) async {
        if (req.url.path.endsWith('/translate/status')) {
          return ok({
            'configured': true,
            'cacheTag': 'openai:test',
            'engine': 'openai',
          });
        }
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        sent.add(body);
        final target = body['target'] as String;
        final texts = (body['texts'] as List).cast<String>();
        final items = {
          for (final k in texts)
            if (k == '새로운 실시간 문구')
              k: target == 'es'
                  ? 'Texto nuevo en directo'
                  : 'Nội dung mới trực tiếp',
        };
        return ok({
          'target': target,
          'items': items,
          'missing': [
            for (final k in texts)
              if (!items.containsKey(k)) k,
          ],
          'engine': 'openai',
          'translated': items.length,
        });
      }),
      baseUri: Uri.parse('https://www.oreumit.com/api/'),
      cookies: CommunityCookieJar(storage: MemorySecretStorage()),
    ),
    prefs: prefs,
    debounce: const Duration(milliseconds: 5),
  );
  final i18n = I18n(prefs: prefs, mt: mt)
    ..putDictionary(AppLocale.en, {
      '새로운 실시간 문구': 'New live text',
      '번역 실패 문구': 'Fallback text',
    });
  addTearDown(() {
    i18n.dispose();
    mt.dispose();
  });
  const own = {
    AppLocale.es: 'Cuestionario de viaje a medida',
    AppLocale.vi: 'Khảo sát chuyến đi phù hợp',
  };
  const arrived = {
    AppLocale.es: 'Texto nuevo en directo',
    AppLocale.vi: 'Nội dung mới trực tiếp',
  };
  for (final l in [AppLocale.es, AppLocale.vi]) {
    // Before the language's own dictionary arrives nothing is asked.
    expect(i18n.tr(l, '새로운 실시간 문구'), 'New live text');
    i18n.putDictionary(l, {'맞춤 여행 설문': own[l]!});
    expect(i18n.tr(l, '맞춤 여행 설문'), own[l]);
    expect(i18n.tr(l, '새로운 실시간 문구'), 'New live text');
    expect(i18n.tr(l, '번역 실패 문구'), 'Fallback text');
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(i18n.tr(l, '새로운 실시간 문구'), arrived[l]);
    expect(i18n.tr(l, '번역 실패 문구'), 'Fallback text');
  }
  expect([for (final s in sent) s['target']], ['es', 'vi']);
  expect(sent.first['source'], 'ko');
  expect(sent.first['texts'], containsAll(['새로운 실시간 문구', '번역 실패 문구']));
  expect(i18n.tr(AppLocale.es, '새로운 실시간 문구'), 'Texto nuevo en directo');
  // The cache is kept per language.
  mt.saveNow();
  expect(prefs.getString('oreum-mt-es'), contains('Texto nuevo en directo'));
  expect(prefs.getString('oreum-mt-vi'), contains('Nội dung mới trực tiếp'));
}
