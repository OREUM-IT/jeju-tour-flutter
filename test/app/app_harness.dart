import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/app/app.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every request answers an empty success envelope (meta with one hub).
MockClient mockHttp() => MockClient(
  (request) async => http.Response(
    jsonEncode({
      'success': true,
      'data': {
        'hubs': [
          {'id': 'airport', 'name': '제주국제공항'},
        ],
      },
    }),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  ),
);

/// Pumps the whole app at [width] × [height] starting at [location].
Future<void> pumpApp(
  WidgetTester tester, {
  double width = 360,
  double height = 900,
  String location = '/home',
  Map<String, Object> prefs = const {},
  http.Client? client,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues(prefs);
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        // An in-memory cookie jar: the community board's guest cookie must
        // not wait on flutter_secure_storage under fake async.
        apiClientProvider.overrideWithValue(
          ApiClient(
            client: client ?? mockHttp(),
            cookies: CommunityCookieJar(storage: MemorySecretStorage()),
          ),
        ),
        initialLocationProvider.overrideWithValue(location),
      ],
      child: const OreumApp(listenAppLinks: false),
    ),
  );
}

/// Removes the app (disposes timers) at the end of a test.
Future<void> unpumpApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}
