// 점검 모드 (client/lib/maintenance.ts) with the web's own vectors
// (scripts/test-maintenance.ts «app: …»): the app asks GET /api/maintenance
// and follows the answer; no answer or a strange answer keeps the last
// known state.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/core/maintenance.dart';

http.Response answer(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

ApiClient apiOf(MockClientHandler handler) => ApiClient(
  client: MockClient(handler),
  baseUri: Uri.parse('https://www.oreumit.com/api/'),
  cookies: CommunityCookieJar(storage: MemorySecretStorage()),
);

void main() {
  test('the fixed sentences are the web\'s (src/shared/maintenance.ts)', () {
    expect(maintenanceCode, 'MAINTENANCE');
    expect(
      maintenanceMessage,
      '서비스 점검 중이에요. 보기는 그대로 되고, 가입 · 로그인 · 저장은 점검이 끝난 뒤(약 20분) 다시 해 주세요.',
    );
    expect(
      maintenanceMessageEn,
      'Scheduled maintenance (about 20 min): browsing works; sign-up, '
      'sign-in and saving are paused.',
    );
    expect(MaintenanceNotifier.timeout, const Duration(seconds: 4));
  });

  test('asks the server and follows its answer', () async {
    final asked = <http.BaseRequest>[];
    var on = true;
    final api = apiOf((req) async {
      asked.add(req);
      return answer({
        'success': true,
        'data': {'on': on},
      });
    });
    // A signed-in member: the question still goes out without the Bearer.
    api.bearer = () async => 'member-token';
    final m = MaintenanceNotifier(api);
    var notified = 0;
    m.addListener(() => notified++);
    expect(m.on, isFalse, reason: 'off until the first answer');

    expect(await m.check(), isTrue);
    expect(asked.single.method, 'GET');
    expect(
      asked.single.url.toString(),
      'https://www.oreumit.com/api/maintenance',
    );
    expect(asked.single.headers.containsKey('Authorization'), isFalse);
    expect(m.on, isTrue);
    expect(notified, 1);

    // Asked again with the same answer: nothing to redraw.
    expect(await m.check(), isTrue);
    expect(notified, 1);

    // 점검이 끝나면 (앱을 켜 둔 채 돌아옴) 띠를 뗀다.
    on = false;
    expect(await m.check(), isFalse);
    expect(m.on, isFalse);
    expect(notified, 2);
    expect(asked, hasLength(3));
  });

  test('no answer or a strange answer keeps the last known state', () async {
    http.Response Function() next = () => answer({
      'success': true,
      'data': {'on': true},
    });
    final m = MaintenanceNotifier(apiOf((req) async => next()));
    expect(await m.check(), isTrue);

    next = () => throw http.ClientException('Failed to fetch');
    expect(await m.check(), isTrue);
    next = () => answer({'success': false}, 500);
    expect(await m.check(), isTrue);
    // 503 with the right shape is still not an answer (r.ok only).
    next = () => answer({
      'success': true,
      'data': {'on': false},
    }, 503);
    expect(await m.check(), isTrue);
    for (final odd in <Object?>['yes', 1, 0, null, <String, Object?>{}]) {
      next = () => answer({
        'success': true,
        'data': {'on': odd},
      });
      expect(await m.check(), isTrue, reason: 'data.on = $odd');
    }
    next = () => answer({'success': true});
    expect(await m.check(), isTrue);
    next = () => answer({'success': true, 'data': 'on'});
    expect(await m.check(), isTrue);
    next = () => answer(['on']);
    expect(await m.check(), isTrue);
    next = () => http.Response('<html>proxy error</html>', 200);
    expect(await m.check(), isTrue);
    expect(m.on, isTrue);

    next = () => answer({
      'success': true,
      'data': {'on': false},
    });
    expect(await m.check(), isFalse);
    next = () => throw http.ClientException('Failed to fetch');
    expect(await m.check(), isFalse);
    next = () => answer({
      'success': true,
      'data': {'on': 'yes'},
    });
    expect(await m.check(), isFalse);
  });

  // testWidgets: the binding's fake clock moves the 4 s / 1 s timers.
  testWidgets('gives up after 4 s and keeps the last known state', (
    tester,
  ) async {
    final never = Completer<http.Response>();
    var hang = false;
    final m = MaintenanceNotifier(
      apiOf(
        (req) => hang
            ? never.future
            : Future.value(
                answer({
                  'success': true,
                  'data': {'on': true},
                }),
              ),
      ),
    );
    expect(await m.check(), isTrue);

    hang = true;
    bool? result;
    unawaited(m.check().then((v) => result = v));
    await tester.pump(const Duration(milliseconds: 3900));
    expect(result, isNull);
    await tester.pump(const Duration(milliseconds: 200));
    expect(result, isTrue);
    expect(m.on, isTrue);
  });

  group('install (installAppMaintenance)', () {
    (MaintenanceNotifier, List<Uri>) counted() {
      final asked = <Uri>[];
      final m = MaintenanceNotifier(
        apiOf((req) async {
          asked.add(req.url);
          return answer({
            'success': true,
            'data': {'on': false},
          });
        }),
      );
      return (m, asked);
    }

    testWidgets('the app asks at once and again each time it is resumed', (
      tester,
    ) async {
      final (m, asked) = counted();
      m.install(web: false);
      m.install(web: false);
      await tester.pump();
      expect(asked, hasLength(1), reason: 'installed once');

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(asked, hasLength(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(asked, hasLength(2));

      m.dispose();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(asked, hasLength(2), reason: 'no longer listening');
    });

    testWidgets('the web build asks once, 1 s after start', (tester) async {
      final (m, asked) = counted();
      m.install(web: true);
      await tester.pump(const Duration(milliseconds: 900));
      expect(asked, isEmpty);
      await tester.pump(const Duration(milliseconds: 200));
      expect(asked, hasLength(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(asked, hasLength(1));
      m.dispose();
    });

    testWidgets('a web start torn down within the second asks nothing', (
      tester,
    ) async {
      final (m, asked) = counted();
      m.install(web: true);
      m.dispose();
      await tester.pump(const Duration(seconds: 2));
      expect(asked, isEmpty);
    });
  });
}
