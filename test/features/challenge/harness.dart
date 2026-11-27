import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:latlong2/latlong.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/challenge/checkin.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A recorded request.
class Sent {
  Sent(this.method, this.url, this.body);
  final String method;
  final Uri url;
  final Object? body;
}

/// Handler: (method, path without /api, query, body) → (status, envelope).
typedef ApiRoute =
    (int, Object?) Function(
      String method,
      String path,
      Map<String, String> query,
      Object? body,
    );

String fixture(String rel) => File('test/features/$rel').readAsStringSync();
Object? fixtureData(String rel) => (jsonDecode(fixture(rel)) as Map)['data'];

Map<String, Object?> ok(Object? data, {String? message}) => {
  'success': true,
  'data': data,
  'message': ?message,
};
Map<String, Object?> failEnv(String message, [Object? data]) => {
  'success': false,
  'message': message,
  'data': ?data,
};

MockClient mockApi(ApiRoute route, List<Sent> log) => MockClient((req) async {
  final path = req.url.path.replaceFirst(RegExp(r'^/api'), '');
  final body = req.body.isEmpty ? null : jsonDecode(req.body);
  log.add(Sent(req.method, req.url, body));
  final (status, env) = route(req.method, path, req.url.queryParameters, body);
  return http.Response(
    jsonEncode(env),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
});

/// Pumps [child] in a ProviderScope + themed MaterialApp at [width].
Future<List<Sent>> pumpFeature(
  WidgetTester tester,
  Widget child, {
  required ApiRoute route,
  double width = 360,
  double height = 900,
  Map<String, Object> prefs = const {},
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues(prefs);
  final preferences = await SharedPreferences.getInstance();
  final log = <Sent>[];
  debugMapBuilder =
      ({
        required controller,
        required layers,
        required semanticLabel,
        onTap,
        onLongPress,
        initialCenter = const LatLng(33.38, 126.55),
        initialZoom = 10,
      }) => Semantics(
        label: semanticLabel,
        child: const ColoredBox(
          color: Colors.black12,
          child: SizedBox.expand(),
        ),
      );
  addTearDown(() => debugMapBuilder = null);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...overrides,
        sharedPreferencesProvider.overrideWithValue(preferences),
        apiClientProvider.overrideWithValue(
          ApiClient(
            client: mockApi(route, log),
            baseUri: Uri.parse('https://www.oreumit.com/api/'),
          ),
        ),
      ],
      child: MaterialApp(
        theme: buildOreumTheme(ThemeChoice.light),
        home: Scaffold(body: child),
      ),
    ),
  );
  return log;
}

/// Lets fetches resolve.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
