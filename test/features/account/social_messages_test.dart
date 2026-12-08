// The social block's sentences do not outlive what they were about.
//
// On the web the message and the error are the state of one <SocialAuth>
// (client/features/auth/SocialAuth.tsx useState): the signed-in view and the
// sign-in form each mount their own, and leaving the account screen ends
// both. In the app they live in SocialAuthService, one object for the whole
// run, so the account screen clears them when the account is left (로그아웃,
// 회원 탈퇴, a sign-in that ended) and a 점검 refusal is dropped when the
// buttons are shown again.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/auth/auth_providers.dart';
import 'package:jeju_tour_flutter/auth/social_auth.dart';
import 'package:jeju_tour_flutter/auth/social_auth_service.dart';
import 'package:jeju_tour_flutter/core/maintenance.dart';
import 'package:jeju_tour_flutter/features/account/account_page.dart';
import 'package:jeju_tour_flutter/features/account/entry.dart';
import 'package:jeju_tour_flutter/features/account/social_auth_block.dart';

import 'account_delete_test.dart' show AccountBackend, member;
import 'wp9_harness.dart';

const _done = '회원 탈퇴가 완료됐어요. 그동안 이용해 주셔서 감사합니다.';
const _notCompleted = '탈퇴를 완료하지 못했습니다. 잠시 후 다시 시도해 주세요.';

SocialAuthService _service(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(AccountPage)),
).read(socialAuthProvider);

Finder _inBlock(String text) => find.descendant(
  of: find.byType(SocialAuthBlock),
  matching: find.text(text),
);

/// Supabase's user read for the member, with a 카카오 identity.
Object _kakaoMember() =>
    sessionJson('member-1', providers: ['email', 'kakao'])['user'] as Object;

/// The member came back from 카카오 and the service said so:
/// '로그인했어요. 내 여행에서 저장한 코스를 확인하세요.' is on the block.
Future<SocialAuthService> _signedInWithKakao(
  WidgetTester tester,
  Harness h,
) async {
  final service = _service(tester);
  await h.prefs.setString(
    SocialAttempt.prefKey,
    SocialAttempt(
      provider: SocialProvider.kakao,
      owner: null,
      startedAt: DateTime.now().millisecondsSinceEpoch,
    ).encode(),
  );
  await service.finishCallback();
  await settle(tester);
  expect(service.message, SocialAuthMessages.signedIn);
  expect(_inBlock(SocialAuthMessages.signedIn), findsOneWidget);
  return service;
}

Future<void> _delete(WidgetTester tester) async {
  await tapIn(tester, find.byKey(const ValueKey('account-delete-open')));
  await settle(tester);
  await tapIn(tester, find.byKey(const ValueKey('account-delete-agree')));
  await tapIn(tester, find.byKey(const ValueKey('account-delete-submit')));
  await settle(tester, 20);
}

void main() {
  testWidgets('회원 탈퇴: the sign-in form shows the closing sentence and not '
      "the social block's earlier 로그인했어요", (tester) async {
    final b = AccountBackend(user: () => jsonResponse(_kakaoMember()));
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    final service = await _signedInWithKakao(tester, h);

    await _delete(tester);
    expect(h.auth.session, isNull);
    expect(find.text(_done), findsOneWidget);
    expect(find.byType(SocialAuthBlock), findsOneWidget, reason: 'the form');
    expect(find.text(SocialAuthMessages.signedIn), findsNothing);
    expect(service.message, '');
    expect(service.error, '');
    expectClean(tester);
  });

  testWidgets('로그아웃 clears it too', (tester) async {
    final b = AccountBackend(user: () => jsonResponse(_kakaoMember()));
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    final service = await _signedInWithKakao(tester, h);

    await tapIn(tester, find.text('로그아웃'));
    await settle(tester, 20);
    expect(h.auth.session, isNull);
    expect(find.text('로그인'), findsWidgets);
    expect(find.byType(SocialAuthBlock), findsOneWidget);
    expect(find.text(SocialAuthMessages.signedIn), findsNothing);
    expect(service.message, '');
    expectClean(tester);
  });

  testWidgets('a sign-in that ended while deleting (session_not_found) '
      'leaves neither sentence nor the earlier message', (tester) async {
    var ended = false;
    final b = AccountBackend(
      onDelete: () {
        ended = true;
        return jsonResponse({'success': false, 'message': '로그인이 필요합니다.'}, 401);
      },
      user: () => ended
          ? jsonResponse({
              'code': 403,
              'error_code': 'session_not_found',
              'msg': 'Session from session_id claim in JWT does not exist',
            }, 403)
          : jsonResponse(_kakaoMember()),
    );
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    final service = await _signedInWithKakao(tester, h);

    await _delete(tester);
    expect(h.auth.session, isNull);
    expect(find.text(_done), findsNothing);
    expect(find.text(_notCompleted), findsNothing);
    expect(find.text('로그인'), findsWidgets);
    expect(find.text(SocialAuthMessages.signedIn), findsNothing);
    expect(service.message, '');
    expectClean(tester);
  });

  testWidgets('a failed delete keeps the member and the message as they '
      'were', (tester) async {
    final b = AccountBackend(
      onDelete: () =>
          jsonResponse({'success': false, 'code': 'delete_unavailable'}, 503),
      user: () => jsonResponse(_kakaoMember()),
    );
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    final service = await _signedInWithKakao(tester, h);

    await _delete(tester);
    expect(h.auth.session, isNotNull);
    expect(find.text(_notCompleted), findsOneWidget);
    expect(service.message, SocialAuthMessages.signedIn);
    expect(_inBlock(SocialAuthMessages.signedIn), findsOneWidget);
  });

  testWidgets('점검 refusal: the sentence is gone when the account screen is '
      'opened again', (tester) async {
    final b = MockBackend([
      (r) => r.path == '/maintenance' ? ok({'on': true}) : null,
    ]);
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    late SocialAuthService service;
    await pumpWp9(
      tester,
      ValueListenableBuilder<bool>(
        valueListenable: shown,
        builder: (_, on, _) =>
            on ? const AccountEntry() : const Text('another screen'),
      ),
      backend: b,
    );
    await settle(tester);
    service = _service(tester);
    await tapIn(tester, find.byKey(const ValueKey('social-google')));
    await settle(tester);
    expect(service.error, maintenanceMessage);
    expect(_inBlock(maintenanceMessage), findsOneWidget);

    // It stays while the screen is open (also across a rebuild) …
    await tester.pump(const Duration(seconds: 1));
    expect(_inBlock(maintenanceMessage), findsOneWidget);

    // … and is not there on the next visit.
    shown.value = false;
    await settle(tester);
    expect(find.text('another screen'), findsOneWidget);
    shown.value = true;
    await settle(tester);
    expect(find.byType(SocialAuthBlock), findsOneWidget);
    expect(find.text(maintenanceMessage), findsNothing);
    expect(service.error, '');
    expectClean(tester);
  });

  testWidgets('opening the screen again keeps the outcome of a return from '
      'the provider, and a refusal while an attempt waits for its return', (
    tester,
  ) async {
    final b = MockBackend([
      (r) => r.path == '/maintenance' ? ok({'on': true}) : null,
    ]);
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    final h = await pumpWp9(
      tester,
      ValueListenableBuilder<bool>(
        valueListenable: shown,
        builder: (_, on, _) =>
            on ? const AccountEntry() : const Text('another screen'),
      ),
      backend: b,
    );
    await settle(tester);
    final service = _service(tester);

    Future<void> reopen() async {
      shown.value = false;
      await settle(tester);
      shown.value = true;
      await settle(tester);
    }

    // The provider sent the member back with an error: classified by the
    // service, shown by whichever block is there next.
    await service.finishCallback(failed: true);
    await settle(tester);
    expect(service.error, SocialAuthMessages.failed);
    await reopen();
    expect(service.error, SocialAuthMessages.failed);
    expect(_inBlock(SocialAuthMessages.failed), findsOneWidget);

    // A refusal next to an attempt that still waits for its return.
    await tapIn(tester, find.byKey(const ValueKey('social-google')));
    await settle(tester);
    expect(service.error, maintenanceMessage);
    await h.prefs.setString(
      SocialAttempt.prefKey,
      SocialAttempt(
        provider: SocialProvider.kakao,
        owner: null,
        startedAt: DateTime.now().millisecondsSinceEpoch,
      ).encode(),
    );
    await reopen();
    expect(service.error, maintenanceMessage);
    // Once nothing is pending it goes with the next visit.
    await h.prefs.remove(SocialAttempt.prefKey);
    await reopen();
    expect(service.error, '');
    expect(service.message, '');
    expectClean(tester);
  });
}
