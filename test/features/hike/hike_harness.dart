import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/app/app.dart';
import 'package:jeju_tour_flutter/app/legacy.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/auth/auth_providers.dart';
import 'package:jeju_tour_flutter/auth/supabase_bootstrap.dart';
import 'package:jeju_tour_flutter/core/api.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/core/kst.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/hike/plan/route_map.dart';
import 'package:jeju_tour_flutter/features/hike/records/hike_record_panel.dart';
import 'package:jeju_tour_flutter/features/hike/records/records_store.dart';
import 'package:jeju_tour_flutter/features/hike/widgets.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:jeju_tour_flutter/ui/page_scroll.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 2026-11-26 09:00 KST (the fixture's hike day).
final fixedNow = DateTime.utc(2026, 11, 26, 0);

JsonFixture loadPlanFixture() => JsonFixture(
  jsonDecode(
        File('test/features/hike/fixtures/hike-plan.json').readAsStringSync(),
      )
      as Map<String, dynamic>,
);

class JsonFixture {
  JsonFixture(this.json);
  final Map<String, dynamic> json;
}

http.Response okJson(Object? data, [int status = 200, Object? extra]) =>
    http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'success': status < 400,
          if (status < 400) 'data': data,
          if (extra is Map) ...extra,
        }),
      ),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

http.Response failJson(int status, String? message, {String? code}) =>
    http.Response.bytes(
      utf8.encode(
        jsonEncode({'success': false, 'message': ?message, 'code': ?code}),
      ),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

const metaJson = {
  'hubs': [
    {'id': 'airport', 'name': '제주국제공항', 'lat': 33.507, 'lon': 126.493},
    {'id': 'jejuport', 'name': '제주항 연안여객터미널'},
  ],
};

Map<String, dynamic> sessionJson(String id) => {
  'access_token': 'token-$id',
  'token_type': 'bearer',
  'expires_in': 3600,
  'expires_at':
      DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
      1000,
  'refresh_token': 'refresh-$id',
  'user': {
    'id': id,
    'aud': 'authenticated',
    'created_at': '2026-11-01T00:00:00Z',
    'app_metadata': {'providers': <String>[]},
    'user_metadata': {},
  },
};

GoTrueClient fakeGoTrue() => GoTrueClient(
  url: '${ApiConfig.supabaseUrl}/auth/v1',
  headers: {'apikey': ApiConfig.supabasePublishableKey},
  httpClient: MockClient((_) async => okJson({})),
  asyncStorage: SecurePkceStorage(MemorySecretStorage()),
  autoRefreshToken: false,
);

Future<void> signIn(GoTrueClient auth, String id) async {
  await auth.setInitialSession(jsonEncode(sessionJson(id)));
  await Future<void>.delayed(Duration.zero);
}

/// Records each request the API mock saw.
class Seen {
  final requests = <http.Request>[];
  Iterable<http.Request> to(String path) =>
      requests.where((r) => r.url.path == '/api$path');
  Map<String, dynamic> bodyOf(http.Request r) =>
      jsonDecode(r.body) as Map<String, dynamic>;
}

typedef Handler = FutureOr<http.Response?> Function(http.Request r);

/// Test seams of the hike slot (no network, fixed KST clock).
void setUpHikeSeams({List<String>? opened}) {
  hikeClock = () => fixedNow;
  hikeOnlineEvents = () => const Stream<void>.empty();
  hikeOpenUrl = (url) async => opened?.add(url);
  RouteMap.debugBuilder = (context, map) =>
      const ColoredBox(key: ValueKey('route-map'), color: Color(0xFFEEEEEE));
}

/// Pumps the whole app at [width] starting at [location]; [api] answers
/// every /api call (null → empty success), [records] the hike-records
/// calls.
Future<({Seen seen, Seen records})> pumpHike(
  WidgetTester tester, {
  double width = 360,
  double height = 900,
  String location = '/theme/hike/plan',
  Handler? api,
  Handler? records,
  GoTrueClient? auth,
}) async {
  ShellState.resetForTest();
  ShellState.introSeen = true;
  ShellState.welcomeHandled = true;
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final seen = Seen(), recSeen = Seen();
  final client = MockClient((r) async {
    seen.requests.add(r);
    final custom = await api?.call(r);
    if (custom != null) return custom;
    if (r.url.path == '/api/meta') return okJson(metaJson);
    if (r.url.path == '/api/products') return okJson(<Object>[]);
    return okJson(<String, dynamic>{});
  });
  final recClient = MockClient((r) async {
    recSeen.requests.add(r);
    final custom = await records?.call(r);
    if (custom != null) return custom;
    return okJson(<Object>[]);
  });
  final legacy = OreumApi(client: client);
  addTearDown(legacy.close);
  final overrides = [
    sharedPreferencesProvider.overrideWithValue(prefs),
    apiClientProvider.overrideWithValue(
      ApiClient(
        client: client,
        baseUri: Uri.parse('https://www.oreumit.com/api/'),
        cookies: CommunityCookieJar(storage: MemorySecretStorage()),
      ),
    ),
    legacyApiProvider.overrideWithValue(legacy),
    initialLocationProvider.overrideWithValue(location),
    goTrueClientProvider.overrideWithValue(auth),
    hikeRecordsHttpProvider.overrideWithValue(recClient),
    kstClockProvider.overrideWith(
      (ref) => KstClock(clock: () => hikeClock(), observeLifecycle: false),
    ),
  ];
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: const OreumApp(listenAppLinks: false),
    ),
  );
  await settle(tester);
  return (seen: seen, records: recSeen);
}

Future<void> unpumpHike(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

/// Scrolls the planner until [finder] is built and visible.
Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find
        .descendant(
          of: find.byType(PageScroll),
          matching: find.byType(Scrollable),
        )
        .first,
    maxScrolls: 200,
  );
  await settle(tester);
}

/// Pumps [child] alone (theme + providers, no shell) — for embedded
/// entries such as HikeRecordsSectionEntry.
Future<Seen> pumpSection(
  WidgetTester tester, {
  required Widget child,
  double width = 360,
  double height = 900,
  Handler? records,
  GoTrueClient? auth,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final recSeen = Seen();
  final recClient = MockClient((r) async {
    recSeen.requests.add(r);
    final custom = await records?.call(r);
    return custom ?? okJson(<Object>[]);
  });
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      apiClientProvider.overrideWithValue(
        ApiClient(
          client: MockClient((_) async => okJson({})),
          baseUri: Uri.parse('https://www.oreumit.com/api/'),
          cookies: CommunityCookieJar(storage: MemorySecretStorage()),
        ),
      ),
      goTrueClientProvider.overrideWithValue(auth),
      hikeRecordsHttpProvider.overrideWithValue(recClient),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildOreumTheme(ThemeChoice.orange),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ),
      ),
    ),
  );
  await settle(tester);
  return recSeen;
}

/// pumpAndSettle that fails after 20 s instead of 10 minutes.
Future<void> settle(WidgetTester tester) => tester.pumpAndSettle(
  const Duration(milliseconds: 100),
  EnginePhase.sendSemanticsUpdate,
  const Duration(seconds: 20),
);
