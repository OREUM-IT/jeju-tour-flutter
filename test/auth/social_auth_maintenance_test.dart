// 점검 중에는 소셜 가입 · 로그인을 막는다 (SocialAuth.tsx start →
// maintenanceNow): the service asks right before an attempt starts and,
// while it is on, reports the fixed sentence instead of opening the
// provider page.
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/auth/auth_controller.dart';
import 'package:jeju_tour_flutter/auth/social_auth.dart';
import 'package:jeju_tour_flutter/auth/social_auth_service.dart';
import 'package:jeju_tour_flutter/core/maintenance.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'social_auth_test.dart' show FakeBackend;

void main() {
  late SharedPreferences prefs;
  late FakeBackend backend;
  late List<Uri> opened;
  late int asked;
  var on = true;

  SocialAuthService service({bool hooked = true}) => SocialAuthService(
    auth: AuthController(null),
    prefs: prefs,
    backend: backend,
    client: MockClient(
      (req) async =>
          http.Response('{"external":{"google":true,"kakao":true}}', 200),
    ),
    open: (url, p) async {
      opened.add(url);
      return true;
    },
    maintenanceNow: hooked
        ? () async {
            asked++;
            return on;
          }
        : null,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    backend = FakeBackend()..user = null;
    opened = [];
    asked = 0;
    on = true;
  });

  test('start is refused while on: nothing stored, nothing opened', () async {
    final s = service();
    await s.loadProviders();
    final seen = <(SocialProvider?, String)>[];
    s.addListener(() => seen.add((s.busy, s.error)));

    await s.start(SocialProvider.google);
    expect(asked, 1);
    expect(s.error, maintenanceMessage);
    expect(s.message, '');
    expect(s.busy, isNull);
    expect(opened, isEmpty);
    expect(backend.calls, isEmpty, reason: 'no sign-in URL was requested');
    expect(prefs.containsKey(SocialAttempt.prefKey), isFalse);
    // The button showed 연결 중… while the server was asked, then the error.
    expect(seen, [(SocialProvider.google, ''), (null, maintenanceMessage)]);
  });

  test('start goes on once it is off, and asks again every time', () async {
    final s = service();
    await s.loadProviders();
    await s.start(SocialProvider.kakao);
    expect(s.error, maintenanceMessage);

    on = false;
    await s.start(SocialProvider.kakao);
    expect(asked, 2);
    expect(s.error, '');
    expect(opened.single.toString(), 'https://auth.example/login');
    expect(backend.calls.single.$1, 'signin');
    expect(s.readAttempt()?.provider, SocialProvider.kakao);
  });

  test('linking a provider to a signed-in account is refused too', () async {
    // SocialAuth.tsx start() is the same function for sign-in and linking.
    backend
      ..user = 'member-1'
      ..session = 'member-1';
    final s = service();
    await s.loadProviders();
    await s.start(SocialProvider.google);
    expect(s.error, maintenanceMessage);
    expect(backend.calls, isEmpty);
  });

  test('a provider that is off or a busy service does not ask', () async {
    final s = service();
    await s.start(SocialProvider.naver);
    expect(asked, 0, reason: 'naver is not on before any answer');
    await s.loadProviders();
    await s.start(SocialProvider.naver);
    expect(asked, 0, reason: 'naver is off');
    await s.start(SocialProvider.google, disabled: true);
    expect(asked, 0, reason: 'the form is busy');
    expect(s.error, '');
  });

  test('without the hook the service starts as before', () async {
    on = true;
    final s = service(hooked: false);
    await s.loadProviders();
    await s.start(SocialProvider.google);
    expect(asked, 0);
    expect(opened, hasLength(1));
  });
}
