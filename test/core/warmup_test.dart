// 미리 깨우기 (client/lib/warmup.ts) with the web's own vectors
// (scripts/test-warmup.ts): each function once, not again within 4 minutes,
// never throws.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/core/warmup.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late List<http.BaseRequest> calls;
  var fail = false;
  var nowMs = 0;

  ApiClient api([Future<http.Response> Function()? respond]) {
    final client = ApiClient(
      client: MockClient((req) async {
        calls.add(req);
        if (fail) throw http.ClientException('network down');
        return respond != null
            ? respond()
            : http.Response('{"success":true}', 200);
      }),
      baseUri: Uri.parse('https://www.oreumit.com/api/'),
      cookies: CommunityCookieJar(storage: MemorySecretStorage()),
    );
    // A signed-in member: the warm-up still carries no Bearer.
    client.bearer = () async => 'member-token';
    return client;
  }

  ServerWarmUp warm({
    ApiClient? client,
    SharedPreferences? store,
    bool storage = true,
    List<String> paths = ServerWarmUp.warmPaths,
  }) => ServerWarmUp(
    client ?? api(),
    prefs: storage ? store ?? prefs : null,
    paths: paths,
    clock: () => DateTime.fromMillisecondsSinceEpoch(nowMs),
  );

  List<String> urls() => [for (final c in calls) c.url.toString()]..sort();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    calls = [];
    fail = false;
  });

  test('세 함수(index · member · ai)를 한 번씩 부른다', () async {
    nowMs = 1000000;
    await warm().run();
    expect(urls(), [
      'https://www.oreumit.com/api/agent/warm',
      'https://www.oreumit.com/api/member/warm',
      'https://www.oreumit.com/api/warm',
    ]);
    expect(ServerWarmUp.warmPaths, hasLength(3));
    for (final c in calls) {
      expect(c.method, 'GET');
      expect(c.headers.containsKey('Authorization'), isFalse);
    }
    expect(prefs.getString(ServerWarmUp.prefKey), '1000000');
  });

  test('4분 안에는 다시 보내지 않고, 4분이 지나면 다시 보낸다', () async {
    final w = warm();
    nowMs = 1000000;
    await w.run();
    nowMs = 1000000 + 3 * 60000;
    await w.run();
    expect(calls, hasLength(3));
    nowMs = 1000000 + 4 * 60000;
    await w.run();
    expect(calls, hasLength(6));
  });

  test(
    'a second start inside the window sends none (the time is stored)',
    () async {
      nowMs = 2000000;
      await warm().run();
      expect(calls, hasLength(3));
      // The next app start: a new object over the same preferences.
      nowMs = 2000000 + 60000;
      await warm().run();
      expect(calls, hasLength(3));
      nowMs = 2000000 + 4 * 60000;
      await warm().run();
      expect(calls, hasLength(6));
    },
  );

  test('a stored time in the future or unreadable does not block it', () async {
    await prefs.setString(ServerWarmUp.prefKey, '9000000');
    nowMs = 1000000;
    await warm().run();
    expect(calls, hasLength(3));
    await prefs.setString(ServerWarmUp.prefKey, 'soon');
    await warm().run();
    expect(calls, hasLength(6));
  });

  test('동시에 여러 번 불러도 한 번만 보낸다', () async {
    nowMs = 5000000;
    final gate = Completer<void>();
    final w = warm(
      client: api(() async {
        await gate.future;
        return http.Response('{"success":true}', 200);
      }),
    );
    final a = w.run();
    await prefs.remove(ServerWarmUp.prefKey);
    final b = w.run();
    expect(identical(a, b), isTrue);
    gate.complete();
    await Future.wait([a, b]);
    expect(calls, hasLength(3));
  });

  test('서버에 닿지 못해도 던지지 않는다', () async {
    nowMs = 9000000;
    fail = true;
    await expectLater(warm().run(), completes);
    expect(calls, hasLength(3));
  });

  test('an error status is not a failure either', () async {
    nowMs = 9500000;
    final w = warm(client: api(() async => http.Response('nope', 500)));
    await expectLater(w.run(), completes);
    expect(calls, hasLength(3));
  });

  test('저장소가 막혀도 깨우기는 보낸다', () async {
    nowMs = 12000000;
    await warm(storage: false).run();
    expect(calls, hasLength(3));
  });

  test('without the AI function (Android · iOS until the server admits the '
      'app): index and member only', () async {
    nowMs = 15000000;
    expect(ServerWarmUp.pathsFor(agent: true), ServerWarmUp.warmPaths);
    final paths = ServerWarmUp.pathsFor(agent: false);
    expect(paths, ['/warm', '/member/warm']);
    await warm(paths: paths).run();
    expect(urls(), [
      'https://www.oreumit.com/api/member/warm',
      'https://www.oreumit.com/api/warm',
    ]);
  });
}
