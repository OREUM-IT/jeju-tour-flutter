// Shared harness for the WP4 widget tests: a ProviderScope with a routed
// MockClient API, mock prefs, the OREUM theme and the i18n scope.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/core/kst.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/place/media.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef FakeRoute = Object? Function(http.Request request);

/// Records every request; [routes] maps a path (without /api) to the data
/// of the success envelope, or a function returning it. Unknown paths answer
/// 503 like an optional service.
class FakeApi {
  FakeApi(this.routes);
  final Map<String, Object?> routes;
  final requests = <http.Request>[];

  List<String> get paths => [for (final r in requests) r.url.path];
  int count(String path) => paths.where((p) => p == '/api$path').length;

  MockClient client() => MockClient((request) async {
    requests.add(request);
    final path = request.url.path.replaceFirst('/api', '');
    if (!routes.containsKey(path)) {
      return http.Response(
        jsonEncode({
          'success': false,
          'message': 'Optional service unavailable',
        }),
        503,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    var data = routes[path];
    if (data is FakeRoute) data = data(request);
    if (data is http.Response) return data;
    return http.Response(
      jsonEncode({'success': true, 'data': data}),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
}

/// A fixed Jeju clock (no timers).
class FixedClock extends KstClock {
  FixedClock(DateTime at)
    : super(
        clock: () => at,
        tick: const Duration(days: 1),
        observeLifecycle: false,
      );
}

class FakeSpeech implements SpeechEngine {
  final spoken = <List<String>>[];
  int stops = 0;
  bool canSpeak = true;
  @override
  Future<bool> available(String lang) async => canSpeak;
  @override
  Future<void> speak(List<String> parts, String lang) async =>
      spoken.add(parts);
  @override
  Future<void> stop() async => stops++;
}

class FakeAudio implements AudioEngine {
  static final all = <FakeAudio>[];
  FakeAudio() {
    all.add(this);
  }
  final played = <String>[];
  int pauses = 0;
  @override
  Stream<bool> get playingStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<Duration?> get durationStream => const Stream.empty();
  @override
  Future<void> play(String url) async => played.add(url);
  @override
  Future<void> pause() async => pauses++;
  @override
  Future<void> seek(Duration to) async {}
  @override
  Future<void> dispose() async {}
}

/// Sets the test view to [width] × [height] logical px.
void setView(WidgetTester tester, double width, [double height = 900]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Pumps [child] (built with a context below the app) inside the providers.
Future<ProviderContainer> pumpWithProviders(
  WidgetTester tester, {
  required FakeApi api,
  required Widget child,
  Map<String, Object> prefs = const {},
  DateTime? now,
  List<Override> overrides = const [],
  SharedPreferences? preferences,
}) async {
  // flutter_map's tile cache asks path_provider for a directory.
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => Directory.systemTemp.path,
      );
  SharedPreferences.setMockInitialValues(prefs);
  final p = preferences ?? await SharedPreferences.getInstance();
  final at = now ?? DateTime.utc(2026, 11, 24, 3); // 12:00 KST
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(p),
      apiClientProvider.overrideWithValue(ApiClient(client: api.client())),
      kstClockProvider.overrideWith((ref) => FixedClock(at)),
      ...overrides,
    ],
  );
  _last = container;
  final i18n = container.read(i18nProvider);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildOreumTheme(ThemeChoice.orange),
        builder: (context, c) => I18nScope(i18n: i18n, child: c!),
        home: Scaffold(body: child),
      ),
    ),
  );
  return container;
}

/// Lets real async work (compute isolates for big JSON) finish, then pumps.
Future<void> settle(WidgetTester tester, {int rounds = 4}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

ProviderContainer? _last;

/// Unmounts the tree and disposes the providers so timers stop.
Future<void> unpump(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 3));
  _last?.dispose();
  _last = null;
  await tester.pump(const Duration(seconds: 1));
}

/// A minimal valid place JSON.
Map<String, Object?> placeJson(
  String id, {
  String name = '테스트 장소',
  String cat = 'sea',
  double lat = 33.45,
  double lon = 126.56,
  String zone = 'JC',
  List<String> badges = const [],
  int? popRank,
  Map<String, Object?>? extra,
}) => {
  'id': id,
  'name': name,
  'cat': cat,
  'kind': null,
  'lat': lat,
  'lon': lon,
  'zone': zone,
  'stay': 60,
  'hours': null,
  'open': null,
  'close': null,
  'indoor': false,
  'nature': true,
  'pop': null,
  'popRank': popRank,
  'phone': null,
  'web': null,
  'kid': null,
  'nid': null,
  'badges': badges,
  'auto': true,
  ...?extra,
};

/// Asserts no RenderFlex overflow (or other) exception was reported.
void expectNoOverflow(WidgetTester tester) {
  final e = tester.takeException();
  expect(e, isNull, reason: '$e');
}
