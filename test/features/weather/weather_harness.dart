import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/app/intents.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Object? fixture(String name) => jsonDecode(
  File('test/features/weather/fixtures/$name.json').readAsStringSync(),
);

http.Response envelope(Object? body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Answers /api/kma/* and /api/weather from the captured fixtures and records
/// every request path (with query). [overrides] replaces a path's body
/// (keyed by the path without query, e.g. '/kma/warnings').
class WeatherApi {
  WeatherApi({this.overrides = const {}});
  final Map<String, Object?> overrides;
  final calls = <String>[];

  MockClient get client => MockClient((request) async {
    final path = request.url.path.replaceFirst(RegExp(r'^.*/api'), '');
    calls.add(request.url.hasQuery ? '$path?${request.url.query}' : path);
    if (overrides.containsKey(path)) return envelope(overrides[path]);
    return switch (path) {
      '/kma/status' => envelope(fixture('kma_status')),
      '/kma/aws' => envelope(fixture('kma_aws')),
      '/kma/warnings' => envelope(fixture('kma_warnings')),
      '/kma/now' => envelope(fixture('kma_now')),
      '/weather' => envelope(fixture('weather')),
      _ => envelope({'success': false, 'message': 'not found'}, 404),
    };
  });

  Iterable<String> get nowCalls => calls.where((c) => c.startsWith('/kma/now'));
}

class FakeIntents implements AppIntents {
  HikeTab? hike;
  bool hikeCalled = false;
  @override
  void goHike([HikeTab? tab]) {
    hikeCalled = true;
    hike = tab;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Pumps [child] at [width] × [height] inside the app theme and providers.
Future<WeatherApi> pumpWeather(
  WidgetTester tester,
  Widget child, {
  double width = 360,
  double height = 900,
  WeatherApi? api,
  FakeIntents? intents,
  ThemeChoice theme = ThemeChoice.light,
  bool scroll = false,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final cache = Directory.systemTemp.createTempSync('wx-test');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (call) async => cache.path,
  );
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final a = api ?? WeatherApi();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWithValue(
          ApiClient(
            client: a.client,
            baseUri: Uri.parse('https://test.local/api/'),
          ),
        ),
        appIntentsProvider.overrideWithValue(intents ?? FakeIntents()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildOreumTheme(theme),
        home: Scaffold(
          body: scroll ? SingleChildScrollView(child: child) : child,
        ),
      ),
    ),
  );
  return a;
}

/// Text / Text.rich whose plain text contains [s].
Finder textContaining(String s) => find.byWidgetPredicate(
  (w) =>
      w is Text &&
      ((w.data?.contains(s) ?? false) ||
          (w.textSpan?.toPlainText().contains(s) ?? false)),
);

/// Lets fetches and short timers settle.
Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 400));
  }
}

/// Removes the widget (disposes timers).
Future<void> unpump(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}
