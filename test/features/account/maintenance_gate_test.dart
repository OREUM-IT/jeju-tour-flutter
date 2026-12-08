// 점검 중에는 가입 · 로그인 · 비밀번호 변경을 막는다 (AccountPage.tsx submit ·
// SocialAuth.tsx start → maintenanceNow): the account screen asks
// GET /api/maintenance right before each of those and shows the fixed
// sentence instead of calling Supabase. Resending a code and signing out
// are not gated on the web, so they are not gated here.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/auth/auth_controller.dart';
import 'package:jeju_tour_flutter/auth/auth_providers.dart';
import 'package:jeju_tour_flutter/auth/social_auth.dart';
import 'package:jeju_tour_flutter/core/maintenance.dart';
import 'package:jeju_tour_flutter/features/account/account_page.dart';
import 'package:jeju_tour_flutter/features/account/entry.dart';

import 'account_page_test.dart' show field, realAuth, userJson;
import 'wp9_harness.dart';

/// A backend whose maintenance switch the test flips; Supabase answers a
/// session to a password sign-in and a user without a session to a sign-up.
class Switched {
  bool on = true;
  late final backend = MockBackend([
    (r) => r.path == '/maintenance' ? ok({'on': on}) : null,
    (r) => r.url.path.endsWith('/auth/v1/token')
        ? jsonResponse(jsonDecode(jsonEncode(sessionJson('u-9'))) as Object)
        : null,
    (r) => r.url.path.endsWith('/auth/v1/signup')
        ? jsonResponse(userJson('new-user'))
        : null,
  ]);

  /// Requests to Supabase auth, without the provider-settings read.
  List<String> get supabase => [
    for (final r in backend.requests)
      if (r.url.path.contains('/auth/v1/') && !r.url.path.endsWith('/settings'))
        r.url.path.split('/auth/v1/').last,
  ];

  int get asked => backend.where('GET', '/maintenance').length;
}

/// A recovery link was opened: the screen asks for the new password.
class RecoveryAuth extends AuthController {
  RecoveryAuth() : super(null);
  final saved = <String>[];

  @override
  AuthSnapshot get state => const AuthSnapshot(recovery: true);

  @override
  Future<void> updatePassword(String password) async => saved.add(password);
}

void main() {
  testWidgets('sign-in is refused with the fixed sentence while on and goes '
      'through once it is off', (tester) async {
    final s = Switched();
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: s.backend,
      auth: realAuth(s.backend),
    );
    await settle(tester);
    expect(s.asked, 0, reason: 'asked right before the action, not on open');
    await tester.enterText(field('member-email'), 'member@example.com');
    await tester.enterText(field('member-password'), 'right-password');
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester);
    expect(s.asked, 1);
    expect(
      s.backend.where('GET', '/maintenance').single.headers['Authorization'],
      isNull,
    );
    expect(s.supabase, isEmpty, reason: 'Supabase is not called');
    expect(find.text(maintenanceMessage), findsOneWidget);
    expect(h.intents.calls, isNot(contains('signedIn')));
    // The form is usable again (not left busy) and keeps what was typed.
    expect(find.text('처리 중…'), findsNothing);
    expect(
      tester.widget<TextField>(field('member-email')).controller!.text,
      'member@example.com',
    );
    expectClean(tester);

    // The maintenance ended while the screen stayed open.
    s.on = false;
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester, 20);
    expect(s.asked, 2, reason: 'asked again for every attempt');
    expect(s.supabase, ['token']);
    expect(find.text(maintenanceMessage), findsNothing);
    expect(h.intents.calls, contains('signedIn'));
  });

  testWidgets('sign-up is refused while on and sends the code once it is off', (
    tester,
  ) async {
    final s = Switched();
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: s.backend,
      auth: realAuth(s.backend),
    );
    await settle(tester);
    await tapIn(tester, find.byKey(const ValueKey('mode-signup')));
    await settle(tester);
    await tester.enterText(field('member-email'), 'new@example.com');
    await tester.enterText(field('signup-nickname'), '한라봉');
    await tester.enterText(field('member-password'), 'secret-pass');
    await tester.enterText(field('member-confirm'), 'secret-pass');
    await tapIn(tester, find.byKey(const ValueKey('signup-agree')));
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester);
    expect(s.asked, 1);
    expect(s.supabase, isEmpty);
    expect(find.text(maintenanceMessage), findsOneWidget);
    expect(find.text('1단계 · 계정 정보'), findsOneWidget);
    expect(PendingSignup(h.prefs).read(), '');
    expectClean(tester);

    s.on = false;
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester);
    expect(s.supabase, ['signup']);
    expect(find.text(maintenanceMessage), findsNothing);
    expect(find.text('2단계 · 이메일 인증'), findsOneWidget);
    expect(PendingSignup(h.prefs).read(), 'new@example.com');
  });

  testWidgets('a password mismatch is reported before the server is asked', (
    tester,
  ) async {
    final s = Switched();
    await pumpWp9(
      tester,
      const AccountEntry(),
      backend: s.backend,
      auth: realAuth(s.backend),
    );
    await settle(tester);
    await tapIn(tester, find.byKey(const ValueKey('mode-signup')));
    await settle(tester);
    await tester.enterText(field('member-email'), 'new@example.com');
    await tester.enterText(field('signup-nickname'), '한라봉');
    await tester.enterText(field('member-password'), 'secret-pass');
    await tester.enterText(field('member-confirm'), 'other-pass');
    await tapIn(tester, find.byKey(const ValueKey('signup-agree')));
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester);
    expect(find.text('비밀번호가 일치하지 않습니다.'), findsOneWidget);
    expect(s.asked, 0);
  });

  testWidgets('the code check is refused while on; resending a code is not '
      'gated (as on the web)', (tester) async {
    final s = Switched();
    await pumpWp9(
      tester,
      const AccountEntry(),
      backend: s.backend,
      auth: realAuth(s.backend),
      prefs: {
        PendingSignup.key: jsonEncode({
          'email': 'wait@example.com',
          'at': DateTime.now().millisecondsSinceEpoch,
        }),
      },
    );
    await settle(tester);
    expect(find.text('2단계 · 이메일 인증'), findsOneWidget);
    await tester.enterText(field('member-token'), '123456');
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester);
    expect(s.asked, 1);
    expect(s.supabase, isEmpty);
    expect(find.text(maintenanceMessage), findsOneWidget);

    await tapIn(tester, find.byKey(const ValueKey('member-resend')));
    await settle(tester);
    expect(s.asked, 1, reason: 'the resend does not ask');
    expect(s.supabase, ['resend']);
    expect(find.text(maintenanceMessage), findsNothing);
    expect(find.text('이메일로 보낸 인증코드를 입력해 주세요.'), findsOneWidget);
    // Stop the 60 s countdown before the tree goes.
    await tester.pump(const Duration(seconds: 61));
  });

  testWidgets('the reset mail is refused while on', (tester) async {
    final s = Switched();
    await pumpWp9(
      tester,
      const AccountEntry(),
      backend: s.backend,
      auth: realAuth(s.backend),
    );
    await settle(tester);
    await tapIn(tester, find.byKey(const ValueKey('mode-reset')));
    await settle(tester);
    await tester.enterText(field('member-email'), 'member@example.com');
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester);
    expect(s.supabase, isEmpty);
    expect(find.text(maintenanceMessage), findsOneWidget);

    s.on = false;
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester);
    expect(s.supabase, ['recover']);
    expect(find.text('등록된 이메일이라면 비밀번호 재설정 안내가 발송됩니다.'), findsOneWidget);
  });

  testWidgets('the new password after a reset link is refused while on', (
    tester,
  ) async {
    final s = Switched();
    final auth = RecoveryAuth();
    await pumpWp9(tester, const AccountEntry(), backend: s.backend, auth: auth);
    await settle(tester);
    expect(find.text('비밀번호 재설정'), findsOneWidget);
    await tester.enterText(field('member-password'), 'new-secret-1');
    await tester.enterText(field('member-confirm'), 'new-secret-1');
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester);
    expect(s.asked, 1);
    expect(auth.saved, isEmpty);
    expect(find.text(maintenanceMessage), findsOneWidget);

    s.on = false;
    await tester.enterText(field('member-password'), 'new-secret-1');
    await tester.enterText(field('member-confirm'), 'new-secret-1');
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester);
    expect(auth.saved, ['new-secret-1']);
    expect(find.text('비밀번호를 변경했어요.'), findsOneWidget);
  });

  testWidgets('when the server cannot be reached the last known answer '
      'decides (off at first → sign-in goes on)', (tester) async {
    final s = Switched();
    s.backend.routes.insert(
      0,
      (r) => r.path == '/maintenance'
          ? jsonResponse({'success': false, 'message': '요청 실패'}, 500)
          : null,
    );
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: s.backend,
      auth: realAuth(s.backend),
    );
    await settle(tester);
    await tester.enterText(field('member-email'), 'member@example.com');
    await tester.enterText(field('member-password'), 'right-password');
    await tapIn(tester, find.byKey(const ValueKey('member-submit')));
    await settle(tester, 20);
    expect(s.asked, 1);
    expect(s.supabase, ['token']);
    expect(h.intents.calls, contains('signedIn'));
  });

  testWidgets('간편 로그인: a provider button is refused with the fixed sentence '
      'while on', (tester) async {
    final s = Switched();
    // Signed out, and no Supabase client behind the buttons (FakeAuth).
    await pumpWp9(tester, const AccountEntry(), backend: s.backend);
    await settle(tester);
    final service = ProviderScope.containerOf(
      tester.element(find.byType(AccountPage)),
    ).read(socialAuthProvider);
    expect(service.providers[SocialProvider.google], isTrue);

    await tapIn(tester, find.byKey(const ValueKey('social-google')));
    await settle(tester);
    expect(s.asked, 1);
    expect(service.error, maintenanceMessage);
    expect(service.busy, isNull);
    expect(service.readAttempt(), isNull);
    expect(find.text(maintenanceMessage), findsOneWidget);
    expect(find.text('연결 중…'), findsNothing);
    expectClean(tester);

    // Off: the attempt gets past the check (with no Supabase client behind
    // the buttons it then ends in the start error; the service test follows
    // it to the provider page).
    s.on = false;
    await tapIn(tester, find.byKey(const ValueKey('social-google')));
    await settle(tester);
    expect(s.asked, 2);
    expect(service.error, SocialAuthMessages.failed);
    expect(find.text(maintenanceMessage), findsNothing);
  });
}
