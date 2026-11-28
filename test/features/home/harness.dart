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
import 'package:jeju_tour_flutter/core/api.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

/// Requests the mock server saw (method, path, decoded body).
final List<({String method, String path, Object? body})> requests = [];

http.Response _json(Object? data, {int status = 200}) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Routes /api/* to the captured fixtures; [extra] answers other paths.
MockClient wp1Http([
  http.Response? Function(http.Request r)? extra,
]) => MockClient((r) async {
  final body = r.body.isEmpty ? null : jsonDecode(r.body);
  requests.add((method: r.method, path: r.url.path, body: body));
  final custom = extra?.call(r);
  if (custom != null) return custom;
  String file(String f) => File(fixturePath(f)).readAsStringSync();
  return switch (r.url.path) {
    '/api/course/places' => http.Response(
      file('course_places.json'),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    ),
    '/api/exchange-rates' => http.Response(
      file('exchange-rates.json'),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    ),
    '/api/exchange-rates/bank' => http.Response(
      file('exchange-rates_bank.json'),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    ),
    '/api/duty-free' => http.Response(
      file('duty-free.json'),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    ),
    _ => _json({
      'success': true,
      'data': {
        'hubs': [
          {'id': 'airport', 'name': '제주국제공항'},
        ],
      },
    }),
  };
});

/// Pumps the whole app at [width] starting at [location] with the WP1
/// fixtures behind the API.
Future<SharedPreferences> pumpWp1(
  WidgetTester tester, {
  double width = 360,
  double height = 900,
  String location = '/home',
  Map<String, Object> prefs = const {},
  http.Response? Function(http.Request r)? extra,
}) async {
  ShellState.resetForTest();
  ShellState.introSeen = true;
  ShellState.welcomeHandled = true;
  requests.clear();
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues(prefs);
  final preferences = await SharedPreferences.getInstance();
  final client = wp1Http(extra);
  final legacy = OreumApi(client: client);
  addTearDown(legacy.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        apiClientProvider.overrideWithValue(ApiClient(client: client)),
        legacyApiProvider.overrideWithValue(legacy),
        initialLocationProvider.overrideWithValue(location),
      ],
      child: const OreumApp(listenAppLinks: false),
    ),
  );
  await settle(tester);
  return preferences;
}

/// Lets the fixtures arrive and the frames settle without waiting on the
/// endless hero slider.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> unpumpWp1(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 4));
}

/// A plain themed app (no router) for dialogs and single widgets.
Widget themed(
  Widget child, {
  required SharedPreferences prefs,
  http.Client? client,
}) => ProviderScope(
  overrides: [
    sharedPreferencesProvider.overrideWithValue(prefs),
    apiClientProvider.overrideWithValue(ApiClient(client: client ?? wp1Http())),
  ],
  child: MaterialApp(
    theme: buildOreumTheme(ThemeChoice.light),
    home: Scaffold(body: child),
  ),
);

/// No overflow / exception was reported.
void expectClean(WidgetTester tester) => expect(tester.takeException(), isNull);

/// The vertical position of the first [text] (for order checks).
double topOf(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;
