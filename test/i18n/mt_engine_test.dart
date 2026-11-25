import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/i18n/locales.dart';
import 'package:jeju_tour_flutter/i18n/mt_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response ok(Object data) => http.Response.bytes(
  utf8.encode(jsonEncode({'success': true, 'data': data})),
  200,
  headers: {'content-type': 'application/json'},
);

class Server {
  Map<String, Object?> status = {
    'configured': true,
    'cacheTag': 'google',
    'engine': 'google',
  };
  final batches = <Map<String, dynamic>>[];
  int statusCalls = 0;
  bool failTranslate = false;
  Map<String, Object?> extra = {};
  List<String> missing = [];
  String? authorization;

  Future<http.Response> handle(http.Request req) async {
    if (req.url.path.endsWith('/translate/status')) {
      statusCalls++;
      return ok(status);
    }
    authorization = req.headers['Authorization'];
    if (failTranslate) {
      return http.Response.bytes(
        utf8.encode(jsonEncode({'success': false, 'message': '엔진 오류'})),
        502,
        headers: {'content-type': 'application/json'},
      );
    }
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    batches.add(body);
    final texts = (body['texts'] as List).cast<String>();
    return ok({
      'target': body['target'],
      'items': {
        for (final k in texts)
          if (!missing.contains(k)) k: '${body['target']}:$k',
      },
      'missing': missing.where(texts.contains).toList(),
      'engine': 'google',
      ...extra,
    });
  }
}

Future<void> tick([int ms = 30]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  late SharedPreferences prefs;
  late Server server;
  late DateTime now;
  MtEngine engine() => MtEngine(
    ApiClient(
      client: MockClient(server.handle),
      baseUri: Uri.parse('https://www.oreumit.com/api/'),
      cookies: CommunityCookieJar(storage: MemorySecretStorage()),
      bearer: () async => 'member-token',
    ),
    prefs: prefs,
    debounce: const Duration(milliseconds: 5),
    saveDelay: const Duration(milliseconds: 5),
    clock: () => now,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    server = Server();
    now = DateTime(2026, 11, 25, 12);
  });

  test('translatable: letters outside {vars}, at most 500 chars', () {
    expect(MtEngine.translatable('코스'), isTrue);
    expect(MtEngine.translatable('{n}'), isFalse);
    expect(MtEngine.translatable('12:30 · {n}'), isFalse);
    expect(MtEngine.translatable(''), isFalse);
    expect(MtEngine.translatable('가' * 500), isTrue);
    expect(MtEngine.translatable('가' * 501), isFalse);
  });

  test(
    'lookups are queued, debounced, batched ≤200 per target, then cached',
    () async {
      final mt = engine();
      for (var i = 0; i < 250; i++) {
        expect(mt.lookup(AppLocale.en, '문구 $i'), isNull);
      }
      mt.lookup(AppLocale.ja, '문구 1');
      expect(mt.lookup(AppLocale.en, '문구 1'), isNull, reason: 'already queued');
      await tick();
      expect(server.statusCalls, 1);
      final en = server.batches.where((b) => b['target'] == 'en').toList();
      expect(en.map((b) => (b['texts'] as List).length), [200, 50]);
      expect(server.batches.where((b) => b['target'] == 'ja').single['texts'], [
        '문구 1',
      ]);
      expect(server.batches.first['source'], 'ko');
      expect(server.authorization, isNull, reason: 'public route, no Bearer');
      expect(mt.lookup(AppLocale.en, '문구 3'), 'en:문구 3');
      expect(mt.state, MtState.ready);
      expect(mt.info.cached, 251);
      expect(mt.info.pending, 0);
      // Saved as {v:1, items} per target.
      await tick();
      final saved = jsonDecode(prefs.getString('oreum-mt-en')!) as Map;
      expect(saved['v'], 1);
      expect((saved['items'] as Map)['문구 3'], 'en:문구 3');
      // A new engine (next launch) reads the cache without asking.
      final again = engine();
      expect(again.lookup(AppLocale.en, '문구 3'), 'en:문구 3');
      await tick();
      expect(server.statusCalls, 1);
    },
  );

  test('missing and failed texts wait 30 s before another try', () async {
    final mt = engine();
    server.missing = ['안 됨'];
    mt.lookup(AppLocale.en, '안 됨');
    await tick();
    expect(server.batches, hasLength(1));
    mt.lookup(AppLocale.en, '안 됨');
    await tick();
    expect(server.batches, hasLength(1));
    now = now.add(const Duration(seconds: 31));
    mt.lookup(AppLocale.en, '안 됨');
    await tick();
    expect(server.batches, hasLength(2));
    server.failTranslate = true;
    mt.lookup(AppLocale.th, '실패');
    await tick();
    // Like the web, the error is noted and the state settles back to ready.
    expect(mt.state, MtState.ready);
    expect(mt.info.note, '엔진 오류');
    mt.lookup(AppLocale.th, '실패');
    await tick();
    expect(server.batches, hasLength(2));
  });

  test('a new server cache tag wipes every device cache', () async {
    await prefs.setString(
      'oreum-mt-en',
      jsonEncode({
        'v': 1,
        'items': {'코스': 'old'},
      }),
    );
    await prefs.setString('oreum-mt-tag', 'google');
    server.status = {'configured': true, 'cacheTag': 'gemini:flash'};
    final mt = engine();
    expect(mt.lookup(AppLocale.en, '코스'), 'old');
    mt.lookup(AppLocale.en, '새 문구');
    await tick();
    expect(prefs.getString('oreum-mt-tag'), 'gemini:flash');
    expect(mt.cached(AppLocale.en, '코스'), isNull);
    expect(mt.cached(AppLocale.en, '새 문구'), 'en:새 문구');
  });

  test(
    'not configured → off and queues cleared; disabled reply → off',
    () async {
      server.status = {'configured': false};
      final mt = engine();
      mt.lookup(AppLocale.en, '코스');
      await tick();
      expect(mt.state, MtState.off);
      expect(server.batches, isEmpty);
      expect(mt.lookup(AppLocale.en, '다른 문구'), isNull);
      await tick();
      expect(server.batches, isEmpty);

      server.status = {'configured': true};
      server.extra = {'disabled': true, 'note': '한도 초과'};
      final mt2 = engine();
      mt2.lookup(AppLocale.en, '코스');
      await tick();
      expect(mt2.state, MtState.off);
      expect(mt2.info.configured, isFalse);
      expect(mt2.info.note, '한도 초과');
    },
  );

  test(
    'user switch oreum-mt=off stops requests; cached results still show',
    () async {
      final mt = engine();
      mt.lookup(AppLocale.en, '코스');
      await tick();
      mt.setPref(false);
      expect(prefs.getString('oreum-mt'), 'off');
      expect(mt.info.on, isFalse);
      expect(mt.lookup(AppLocale.en, '코스'), 'en:코스');
      mt.lookup(AppLocale.en, '다른 문구');
      await tick();
      expect(server.batches, hasLength(1));
      mt.setPref(true);
      mt.lookup(AppLocale.en, '다른 문구');
      await tick();
      expect(server.batches, hasLength(2));
    },
  );

  test('at most 3000 entries per target are kept (oldest dropped)', () async {
    await prefs.setString(
      'oreum-mt-en',
      jsonEncode({
        'v': 1,
        'items': {for (var i = 0; i < 3000; i++) 'k$i': 'v$i'},
      }),
    );
    final mt = engine();
    expect(mt.lookup(AppLocale.en, 'k0'), 'v0');
    mt.lookup(AppLocale.en, '새 문구');
    await tick(60);
    final items =
        (jsonDecode(prefs.getString('oreum-mt-en')!) as Map)['items'] as Map;
    expect(items.length, 3000);
    expect(items.containsKey('k0'), isFalse);
    expect(items['새 문구'], 'en:새 문구');
  });

  test('Korean has no MT; the status is probed once', () async {
    final mt = engine();
    expect(mt.lookup(AppLocale.ko, '코스'), isNull);
    mt.probe();
    mt.probe();
    await tick();
    expect(server.statusCalls, 1);
    expect(mt.server?.engine, 'google');
  });
}
