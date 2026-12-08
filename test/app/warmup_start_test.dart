// App start (App.tsx `warmServers()` · main.tsx `installAppMaintenance()`):
// the warm-up GETs and the maintenance question go out once while the app
// starts; a second start inside the 4-minute window sends no warm-up.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/app/app.dart';
import 'package:jeju_tour_flutter/app/intro_splash.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/core/warmup.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/questionnaire/data/agent_recommendation.dart'
    show AgentClient;
import 'package:shared_preferences/shared_preferences.dart';

import 'app_harness.dart';

void main() {
  setUp(ShellState.resetForTest);

  testWidgets('warm-up and maintenance go out once at start, without waiting '
      'for them; a second start inside 4 minutes warms nothing', (
    tester,
  ) async {
    final requests = <http.BaseRequest>[];
    http.Client recording() => MockClient((request) async {
      requests.add(request);
      return mockHttp().send(request).then(http.Response.fromStream);
    });
    List<String> warm() => [
      for (final r in requests)
        if (r.url.path.endsWith('/warm')) r.url.path,
    ]..sort();
    int maintenance() =>
        requests.where((r) => r.url.path == '/api/maintenance').length;

    await pumpApp(tester, client: recording());
    await tester.pump();
    // Sent while the intro is still showing.
    expect(find.byType(IntroSplash), findsOneWidget);
    // Tests run as the device app without AGENT_NATIVE_ORIGIN: the `ai`
    // function is woken all the same, as the web and its Capacitor app do
    // (it also serves the planner, the assistant and the taste chat).
    expect(kIsWeb, isFalse);
    expect(AgentClient.nativeAllowed, isFalse);
    expect(warm(), ['/api/agent/warm', '/api/member/warm', '/api/warm']);
    expect(maintenance(), 1);
    for (final r in requests.where(
      (r) => r.url.path.endsWith('/warm') || r.url.path == '/api/maintenance',
    )) {
      expect(r.method, 'GET');
      expect(r.headers.containsKey('Authorization'), isFalse);
    }
    final prefs = await SharedPreferences.getInstance();
    final stamp = prefs.getString(ServerWarmUp.prefKey);
    expect(int.tryParse(stamp ?? ''), isNotNull);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(warm(), hasLength(3), reason: 'once per start');
    await unpumpApp(tester);

    // The next start of the app a moment later: the stored time holds the
    // warm-up back; maintenance is asked on every start.
    requests.clear();
    await pumpApp(
      tester,
      client: recording(),
      prefs: {ServerWarmUp.prefKey: stamp!},
    );
    await tester.pumpAndSettle();
    expect(warm(), isEmpty);
    expect(maintenance(), 1);
    await unpumpApp(tester);

    // More than 4 minutes later it is sent again.
    requests.clear();
    final old =
        DateTime.now().millisecondsSinceEpoch -
        ServerWarmUp.every.inMilliseconds -
        1000;
    await pumpApp(
      tester,
      client: recording(),
      prefs: {ServerWarmUp.prefKey: '$old'},
    );
    await tester.pumpAndSettle();
    expect(warm(), ['/api/agent/warm', '/api/member/warm', '/api/warm']);
    await unpumpApp(tester);
  });

  testWidgets('an unreachable server changes nothing: the intro ends on time', (
    tester,
  ) async {
    http.Client offline() => MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/warm') || path == '/api/maintenance') {
        throw http.ClientException('offline');
      }
      return mockHttp().send(request).then(http.Response.fromStream);
    });
    await pumpApp(tester, client: offline());
    await tester.pump();
    expect(find.byType(IntroSplash), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(IntroSplash), findsNothing);
    expect(tester.takeException(), isNull);
    await unpumpApp(tester);
  });

  test('the app warms index · member · ai on a device build too '
      '(no AGENT_NATIVE_ORIGIN), each with a GET without a token', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final seen = <http.BaseRequest>[];
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWithValue(
          ApiClient(
            client: MockClient((request) async {
              seen.add(request);
              return http.Response(jsonEncode({'success': true}), 200);
            }),
            baseUri: Uri.parse('https://www.oreumit.com/api/'),
            cookies: CommunityCookieJar(storage: MemorySecretStorage()),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    expect(kIsWeb, isFalse);
    expect(AgentClient.nativeAllowed, isFalse);
    // A signed-in member: the warm-up still carries no Bearer.
    container.read(apiClientProvider).bearer = () async => 'member-token';
    await container.read(serverWarmUpProvider).run();
    expect([for (final r in seen) r.url.path]..sort(), [
      '/api/agent/warm',
      '/api/member/warm',
      '/api/warm',
    ]);
    for (final r in seen) {
      expect(r.method, 'GET');
      expect(r.headers.containsKey('Authorization'), isFalse);
    }
  });
}
