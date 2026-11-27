import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The web's overtourism fixture (tests/fixtures/overtourism.json).
Map<String, dynamic> overtourismFixture() =>
    (jsonDecode(
              File(
                'test/features/rules/fixtures/overtourism.json',
              ).readAsStringSync(),
            )
            as Map)
        .cast<String, dynamic>();

http.Response okJson(Object? data) => http.Response.bytes(
  utf8.encode(jsonEncode({'success': true, 'data': data})),
  200,
  headers: {'content-type': 'application/json'},
);

/// Answers /rules/overtourism with the fixture (or [overtourismStatus]).
MockClientHandler rulesHandler({int overtourismStatus = 200}) =>
    (request) async {
      if (request.url.path.endsWith('/rules/overtourism')) {
        if (overtourismStatus != 200) {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'success': false,
                'message': '오버투어리즘 진단을 만들지 못했습니다.',
              }),
            ),
            overtourismStatus,
            headers: {'content-type': 'application/json'},
          );
        }
        return okJson(overtourismFixture());
      }
      return okJson({});
    };

ApiClient fakeApi(MockClientHandler handler) => ApiClient(
  client: MockClient(handler),
  baseUri: Uri.parse('https://www.oreumit.com/api/'),
  cookies: CommunityCookieJar(storage: MemorySecretStorage()),
);

Map<String, String> dictionary(AppLocale l) =>
    (jsonDecode(File('assets/i18n/${l.code}.json').readAsStringSync()) as Map)
        .map((k, v) => MapEntry('$k', '$v'));

I18n i18nFor(AppLocale locale) {
  final i18n = I18n();
  if (locale != AppLocale.ko) {
    for (final d in locale.fetchPlan) {
      i18n.putDictionary(d, dictionary(d));
    }
    i18n.setLocale(locale);
  }
  I18n.install(i18n);
  return i18n;
}

bool _fontsLoaded = false;

/// Loads Pretendard so text is measured like on devices (Latin · Hangul).
Future<void> loadPretendard() async {
  if (_fontsLoaded) return;
  final loader = FontLoader('Pretendard')
    ..addFont(rootBundle.load('assets/fonts/PretendardVariable.ttf'));
  await loader.load();
  _fontsLoaded = true;
}

/// Pumps [child] at [width] in the app theme with i18n and providers.
Future<SharedPreferences> pumpRules(
  WidgetTester tester,
  Widget child, {
  double width = 360,
  double height = 2400,
  AppLocale locale = AppLocale.ko,
  MockClientHandler? handler,
  Map<String, Object> prefs = const {},
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues(prefs);
  final preferences = await SharedPreferences.getInstance();
  final i18n = i18nFor(locale);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        apiClientProvider.overrideWithValue(fakeApi(handler ?? rulesHandler())),
        i18nProvider.overrideWithValue(i18n),
      ],
      child: MaterialApp(
        theme: buildOreumTheme(ThemeChoice.orange),
        home: I18nScope(
          i18n: i18n,
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return preferences;
}
