// Shared test harness for the WP9 screens (account, 내 여행, tickets,
// community, data): a ProviderScope with a mock API, a controllable auth
// state, recorded AppIntents, and the app theme.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/app/intents.dart';
import 'package:jeju_tour_flutter/app/legacy.dart';
import 'package:jeju_tour_flutter/auth/auth_controller.dart';
import 'package:jeju_tour_flutter/auth/auth_providers.dart';
import 'package:jeju_tour_flutter/auth/social_auth_service.dart';
import 'package:jeju_tour_flutter/core/api.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A Supabase session JSON (the shape GoTrue returns).
Map<String, dynamic> sessionJson(
  String id, {
  String email = 'member@example.com',
  List<String> providers = const ['email'],
}) => {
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
    'email': email,
    'created_at': '2026-11-01T00:00:00Z',
    'app_metadata': {'providers': providers},
    'user_metadata': {},
    'identities': [
      for (final p in providers)
        {
          'id': '$p-$id',
          'identity_id': '$p-$id',
          'user_id': id,
          'provider': p,
          'identity_data': {},
          'created_at': '2026-11-01T00:00:00Z',
          'last_sign_in_at': '2026-11-25T01:00:00Z',
          'updated_at': '2026-11-25T01:00:00Z',
        },
    ],
  },
};

/// An [AuthController] whose session the test sets.
class FakeAuth extends AuthController {
  FakeAuth({String? user}) : super(null) {
    if (user != null) signIn(user);
  }

  AuthSnapshot _snap = const AuthSnapshot();

  void signIn(String id) {
    _snap = AuthSnapshot(
      session: Session.fromJson(
        jsonDecode(jsonEncode(sessionJson(id))) as Map<String, dynamic>,
      ),
    );
    notifyListeners();
  }

  void signOutNow() {
    _snap = const AuthSnapshot();
    notifyListeners();
  }

  @override
  AuthSnapshot get state => _snap;
  @override
  Session? get session => _snap.session;
  @override
  String? get userId => _snap.userId;
  @override
  Future<String?> accessToken() async => _snap.session?.accessToken;
}

/// Records intents (by member name) instead of navigating.
class FakeIntents implements AppIntents {
  final calls = <String>[];
  final args = <List<Object?>>[];

  @override
  dynamic noSuchMethod(Invocation i) {
    final name = i.memberName.toString().replaceAll(
      RegExp(r'^Symbol\("|"\)$'),
      '',
    );
    calls.add(name);
    args.add(i.positionalArguments);
    if (name == 'applyCustomTheme' || name == 'openPlaceSheet') {
      return Future<void>.value();
    }
    return null;
  }
}

/// A recorded request.
class Req {
  Req(this.method, this.url, this.body, this.headers);
  final String method;
  final Uri url;
  final Object? body;
  final Map<String, String> headers;
  String get path => url.path.replaceFirst('/api', '');
}

http.Response jsonResponse(
  Object body, [
  int status = 200,
  Map<String, String> headers = const {},
]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8', ...headers},
);

http.Response ok(Object? data) => jsonResponse({'success': true, 'data': data});

typedef MockRoute = http.Response? Function(Req r);

/// The mock backend: [routes] answer first; anything else is an empty
/// success. Every request is kept in [requests].
class MockBackend {
  MockBackend([List<MockRoute>? routes]) : routes = routes ?? [];
  final List<MockRoute> routes;
  final requests = <Req>[];

  MockClient client() => MockClient((request) async {
    Object? body;
    if (request.body.isNotEmpty) {
      try {
        body = jsonDecode(request.body);
      } catch (_) {
        body = request.body;
      }
    }
    final r = Req(request.method, request.url, body, request.headers);
    requests.add(r);
    for (final route in routes) {
      final res = route(r);
      if (res != null) return res;
    }
    if (request.url.path.endsWith('/auth/v1/settings')) {
      return jsonResponse({
        'external': {'google': true, 'kakao': true},
      });
    }
    return ok(defaultData(r));
  });

  Object? defaultData(Req r) {
    final p = r.path;
    if (p == '/course/plans' || p == '/products' || p == '/tickets') {
      return [];
    }
    if (p == '/course/places') {
      return {'generated': '', 'count': 0, 'byCat': {}, 'places': []};
    }
    if (p == '/member/profile') {
      return {
        'nickname': '한라',
        'fullName': '',
        'nationality': '',
        'phone': '',
        'revision': 1,
        'createdAt': '2026-11-01T00:00:00Z',
        'updatedAt': '2026-11-20T03:00:00Z',
        'completedAt': '2026-11-01T00:00:00Z',
      };
    }
    if (p == '/community/posts') {
      return {'posts': [], 'total': 0, 'page': 1, 'hasMore': false};
    }
    return {};
  }

  List<Req> where(String method, String path) => [
    for (final r in requests)
      if (r.method == method && r.path == path) r,
  ];
}

class Harness {
  Harness({
    required this.backend,
    required this.auth,
    required this.intents,
    required this.prefs,
    required this.api,
  });
  final MockBackend backend;
  final AuthController auth;
  final FakeIntents intents;
  final SharedPreferences prefs;
  final ApiClient api;
}

/// Pumps [child] inside a Scaffold at [width]×[height] with the WP9 overrides.
Future<Harness> pumpWp9(
  WidgetTester tester,
  Widget child, {
  double width = 360,
  double height = 900,
  MockBackend? backend,
  AuthController? auth,
  Map<String, Object> prefs = const {},
  List<Override> overrides = const [],
  ThemeChoice theme = ThemeChoice.orange,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues(prefs);
  final preferences = await SharedPreferences.getInstance();
  final b = backend ?? MockBackend();
  final a = auth ?? FakeAuth();
  final api = ApiClient(
    client: b.client(),
    baseUri: Uri.parse('https://www.oreumit.com/api/'),
    cookies: CommunityCookieJar(storage: MemorySecretStorage()),
  );
  // authControllerProvider normally hooks the Bearer (overridden here).
  api.bearer = a.accessToken;
  final intents = FakeIntents();
  final legacy = OreumApi(client: b.client());
  addTearDown(legacy.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        apiClientProvider.overrideWithValue(api),
        legacyApiProvider.overrideWithValue(legacy),
        authControllerProvider.overrideWith((ref) => a),
        appIntentsProvider.overrideWithValue(intents),
        socialAuthProvider.overrideWith(
          (ref) => SocialAuthService(
            auth: a,
            prefs: preferences,
            config: ref.read(configRepositoryProvider),
            client: b.client(),
          ),
        ),
        ...overrides,
      ],
      child: MaterialApp(
        theme: buildOreumTheme(theme),
        home: Scaffold(body: child),
      ),
    ),
  );
  return Harness(
    backend: b,
    auth: a,
    intents: intents,
    prefs: preferences,
    api: api,
  );
}

/// Lets futures and timers settle a little (no pumpAndSettle: spinners).
Future<void> settle(WidgetTester tester, [int frames = 10]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// No layout overflow or other exception was reported.
void expectClean(WidgetTester tester) => expect(tester.takeException(), isNull);

/// Scrolls [finder] into view, then taps it.
Future<void> tapIn(WidgetTester tester, Finder finder) async {
  // Let focus-driven scroll animations end: a scrolling Scrollable ignores
  // pointers on its content.
  await tester.pump(const Duration(milliseconds: 400));
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(finder.first);
}
