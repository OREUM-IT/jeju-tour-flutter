import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jeju_tour_flutter/auth/account_return.dart';
import 'package:jeju_tour_flutter/auth/auth_controller.dart';
import 'package:jeju_tour_flutter/auth/supabase_bootstrap.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/features/account/account_page.dart';
import 'package:jeju_tour_flutter/features/account/entry.dart';
import 'package:jeju_tour_flutter/features/account/phone_input.dart';
import 'package:jeju_tour_flutter/features/account/profile_fields.dart';
import 'package:jeju_tour_flutter/models/member.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'wp9_harness.dart';

/// GoTrue over the mock backend (the real e-mail flows of AuthController).
AuthController realAuth(MockBackend b) => AuthController(
  GoTrueClient(
    url: '${ApiConfig.supabaseUrl}/auth/v1',
    headers: {'apikey': ApiConfig.supabasePublishableKey},
    httpClient: b.client(),
    asyncStorage: SecurePkceStorage(MemorySecretStorage()),
    autoRefreshToken: false,
  ),
);

Finder field(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(TextField),
);

Map<String, dynamic> userJson(String id) => {
  'id': id,
  'aud': 'authenticated',
  'email': 'new@example.com',
  'created_at': '2026-11-27T00:00:00Z',
  'app_metadata': {
    'providers': ['email'],
  },
  'user_metadata': {},
  'identities': [],
};

void main() {
  for (final width in [360.0, 1280.0]) {
    testWidgets('login screen fits at $width', (tester) async {
      await pumpWp9(tester, const AccountEntry(), width: width);
      await settle(tester);
      expect(find.text('로그인'), findsWidgets);
      expect(find.text('Google로 계속하기'), findsOneWidget);
      expect(find.text('카카오로 계속하기'), findsOneWidget);
      expectClean(tester);
      await tapIn(tester, find.byKey(const ValueKey('mode-signup')));
      await settle(tester);
      expect(find.text('1단계 · 계정 정보'), findsOneWidget);
      expect(find.text('국가번호'), findsOneWidget);
      expectClean(tester);
    });

    testWidgets('signed-in hub fits at $width', (tester) async {
      final h = await pumpWp9(
        tester,
        const AccountEntry(),
        width: width,
        auth: FakeAuth(user: 'member-1'),
      );
      await settle(tester, 20);
      expect(find.text('내 계정'), findsOneWidget);
      expect(find.text('member@example.com'), findsOneWidget);
      expect(find.text('내 여행 서버 연결 완료'), findsOneWidget);
      expect(find.text('회원 정보'), findsOneWidget);
      expect(find.text('로그아웃'), findsOneWidget);
      expect(h.backend.where('GET', '/member/profile'), isNotEmpty);
      expect(
        h.backend
            .where('GET', '/member/profile')
            .first
            .headers['Authorization'],
        'Bearer token-member-1',
      );
      expectClean(tester);
    });
  }

  testWidgets('sign-up step 1 sends oreum_profile; no session → code step '
      'with a 60 s resend countdown', (tester) async {
    final b = MockBackend([
      (r) => r.url.path.endsWith('/auth/v1/signup')
          ? jsonResponse(userJson('new-user'))
          : null,
    ]);
    await pumpWp9(tester, const AccountEntry(), backend: b, auth: realAuth(b));
    await settle(tester);
    await tapIn(tester, find.byKey(const ValueKey('mode-signup')));
    await settle(tester);
    await tester.enterText(field('member-email'), 'new@example.com');
    await tester.enterText(field('signup-nickname'), '  한라봉  ');
    await tester.enterText(field('member-password'), 'secret-pass');
    await tester.enterText(field('member-confirm'), 'secret-pass');
    await tapIn(tester, find.byKey(const ValueKey('signup-agree')));
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester);
    final signup = b.requests.where((r) => r.url.path.endsWith('/signup'));
    expect(signup, hasLength(1));
    final body = signup.first.body as Map;
    expect(body['email'], 'new@example.com');
    expect(body['data'], {
      'oreum_profile': {
        'nickname': '한라봉',
        'full_name': '',
        'nationality': '',
        'phone': '',
      },
    });
    expect(find.text('2단계 · 이메일 인증'), findsOneWidget);
    expect(field('member-token'), findsOneWidget);
    expect(find.text('이메일로 보낸 인증코드를 입력해 주세요.'), findsOneWidget);
    expect(find.text('60초 후 다시 보내기'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('59초 후 다시 보내기'), findsOneWidget);
    await tester.pump(const Duration(seconds: 59));
    expect(find.text('인증코드 다시 보내기'), findsOneWidget);
    expectClean(tester);
  });

  testWidgets('email_not_confirmed on login jumps to the code step', (
    tester,
  ) async {
    final b = MockBackend([
      (r) => r.url.path.endsWith('/auth/v1/token')
          ? jsonResponse({
              'code': 400,
              'error_code': 'email_not_confirmed',
              'msg': 'Email not confirmed',
            }, 400)
          : null,
    ]);
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: realAuth(b),
    );
    await settle(tester);
    await tester.enterText(field('member-email'), 'wait@example.com');
    await tester.enterText(field('member-password'), 'pw');
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester);
    expect(find.text('이메일 인증을 먼저 완료해 주세요.'), findsOneWidget);
    expect(find.text('2단계 · 이메일 인증'), findsOneWidget);
    expect(field('member-token'), findsOneWidget);
    expect(PendingSignup(h.prefs).read(), 'wait@example.com');
    expect(h.intents.calls, isNot(contains('signedIn')));
  });

  testWidgets('a successful login hands over to AppIntents.signedIn', (
    tester,
  ) async {
    final b = MockBackend([
      (r) => r.url.path.endsWith('/auth/v1/token')
          ? jsonResponse(jsonDecode(jsonEncode(sessionJson('u-9'))) as Object)
          : null,
    ]);
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: realAuth(b),
    );
    await settle(tester);
    await tester.enterText(field('member-email'), 'member@example.com');
    await tester.enterText(field('member-password'), 'right-password');
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester, 20);
    expect(h.intents.calls, contains('signedIn'));
  });

  testWidgets('course-save return shows the context banner', (tester) async {
    final h = await pumpWp9(
      tester,
      const AccountEntry(returnTo: AccountReturn.courseSave),
    );
    await settle(tester);
    expect(find.text('로그인하면 만들던 일정으로 돌아갑니다.'), findsOneWidget);
    await tapIn(tester, find.text('일정으로 돌아가기'));
    expect(h.intents.calls, contains('openCourse'));
  });

  testWidgets('profile save with a stale revision locks the form', (
    tester,
  ) async {
    final b = MockBackend([
      (r) => r.method == 'PUT' && r.path == '/member/profile'
          ? jsonResponse({'success': false, 'code': 'profile_conflict'}, 409)
          : null,
    ]);
    await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: FakeAuth(user: 'm-2'),
      width: 1280,
    );
    await settle(tester, 20);
    await tester.enterText(field('profile-nickname'), '한라산');
    await settle(tester);
    await tapIn(tester, find.text('회원 정보 저장'));
    await settle(tester);
    final put = b.where('PUT', '/member/profile').single.body as Map;
    expect(put['revision'], 1);
    expect(put['nickname'], '한라산');
    expect(
      find.text('다른 곳에서 회원 정보가 변경됐습니다. 최신 정보를 불러온 뒤 다시 수정해 주세요.'),
      findsOneWidget,
    );
    expect(find.text('최신 정보 불러오기'), findsOneWidget);
  });

  group('logic', () {
    test('error mapping', () {
      expect(
        accountErrorMessage('email_not_confirmed', AccountMode.login),
        '이메일 인증을 먼저 완료해 주세요.',
      );
      expect(
        profileErrorMessage(ProfileError.phone),
        '국가번호를 선택하고 올바른 전화번호를 입력해 주세요.',
      );
    });

    test('phone input keeps the E.164 value', () {
      final d = phoneFromValue('+821012345678');
      expect(d.country, 'KR');
      expect(d.text, '010-1234-5678');
      final e = editPhone('01012345678', 'KR');
      expect(e.value, '+821012345678');
      expect(e.text, '010-1234-5678');
      expect(editPhone('', 'KR').value, '');
      expect(callingCode('JP'), '81');
      expect(callingCode('+800'), '800');
      final us = editPhone('+14155552671', 'KR');
      expect(us.country, 'US');
      expect(us.value, '+14155552671');
      expect(caretAfterDigits('010-12', 4), 5);
      final r = removePhoneSeparator(
        '010-1',
        '0101',
        4,
        backward: true,
        forward: false,
      );
      expect(r.text, '010');
    });

    test('pending sign-up expires after an hour', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var now = DateTime(2026, 11, 27, 10);
      final p = PendingSignup(prefs, clock: () => now);
      p.remember('a@b.c');
      expect(p.read(), 'a@b.c');
      now = now.add(const Duration(minutes: 61));
      expect(p.read(), '');
    });
  });
}
