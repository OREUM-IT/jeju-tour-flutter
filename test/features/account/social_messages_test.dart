// The social block's sentences do not outlive what they were about.
//
// On the web the message and the error are the state of one <SocialAuth>
// (client/features/auth/SocialAuth.tsx useState): the signed-in view and the
// sign-in form each mount their own, and leaving the account screen ends
// both. In the app they live in SocialAuthService, one object for the whole
// run, so the service drops them when the signed-in member leaves or is
// replaced (로그아웃 — also while Supabase is still asked, or when that
// request fails —, 회원 탈퇴, a sign-in the SDK ended by itself), and a 점검
// refusal of an earlier visit is neither built nor kept when the buttons are
// shown again.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/auth/auth_providers.dart';
import 'package:jeju_tour_flutter/auth/social_auth.dart';
import 'package:jeju_tour_flutter/auth/social_auth_service.dart';
import 'package:jeju_tour_flutter/core/maintenance.dart';
import 'package:jeju_tour_flutter/features/account/account_page.dart';
import 'package:jeju_tour_flutter/features/account/entry.dart';
import 'package:jeju_tour_flutter/features/account/social_auth_block.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_delete_test.dart' show AccountBackend, member;
import 'account_page_test.dart' show field;
import 'wp9_harness.dart';

const _done = '회원 탈퇴가 완료됐어요. 그동안 이용해 주셔서 감사합니다.';
const _notCompleted = '탈퇴를 완료하지 못했습니다. 잠시 후 다시 시도해 주세요.';
const _signOutFailed = '로그아웃하지 못했습니다. 다시 시도해 주세요.';

/// Supabase's POST /logout for the tests of 로그아웃: held open until [gate]
/// is completed, or answered with [status].
class _LogoutBackend extends AccountBackend {
  _LogoutBackend({super.user, this.status = 204, bool hold = false})
    : gate = hold ? Completer<void>() : null;
  final int status;
  final Completer<void>? gate;

  /// Sign-out requests that left the app (counted before the gate).
  int started = 0;

  @override
  MockClient client() {
    final inner = super.client();
    return MockClient((request) async {
      if (!request.url.path.endsWith('/auth/v1/logout')) {
        final copy = http.Request(request.method, request.url)
          ..headers.addAll(request.headers)
          ..bodyBytes = request.bodyBytes;
        return http.Response.fromStream(await inner.send(copy));
      }
      started++;
      await gate?.future;
      return status == 204
          ? http.Response('', 204)
          : jsonResponse({'code': status, 'msg': 'Database error'}, status);
    });
  }
}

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

  // RF4-2: the Dart SDK drops the session and says so before it asks
  // Supabase, so the sign-in form is built while the request is on its way.
  testWidgets('로그아웃 on a slow connection: the sign-in form does not show '
      'the earlier 로그인했어요 while Supabase is asked', (tester) async {
    final b = _LogoutBackend(
      user: () => jsonResponse(_kakaoMember()),
      hold: true,
    );
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    final service = await _signedInWithKakao(tester, h);

    await tapIn(tester, find.text('로그아웃'));
    // The first frame after the press: the form is there, the sentence not.
    await tester.pump();
    expect(h.auth.session, isNull);
    expect(field('member-email'), findsOneWidget, reason: 'the sign-in form');
    expect(find.byType(SocialAuthBlock), findsOneWidget);
    expect(_inBlock(SocialAuthMessages.signedIn), findsNothing);
    expect(service.message, '');
    expect(b.gate!.isCompleted, isFalse);

    // Still on its way a second later.
    await settle(tester, 20);
    expect(b.started, 1);
    expect(find.text(SocialAuthMessages.signedIn), findsNothing);

    b.gate!.complete();
    await settle(tester, 20);
    expect(find.text(SocialAuthMessages.signedIn), findsNothing);
    expect(find.text(_signOutFailed), findsNothing);
    expect(service.message, '');
    expectClean(tester);
  });

  testWidgets('로그아웃 while Supabase is down (500): the member is signed out '
      'on this device, the sentence is gone', (tester) async {
    final b = _LogoutBackend(
      user: () => jsonResponse(_kakaoMember()),
      status: 500,
    );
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
    expect(b.started, 1);
    expect(h.auth.session, isNull);
    expect(field('member-email'), findsOneWidget, reason: 'the sign-in form');
    expect(find.byType(SocialAuthBlock), findsOneWidget);
    expect(find.text(SocialAuthMessages.signedIn), findsNothing);
    expect(service.message, '');
    expect(service.error, '');
    expectClean(tester);
  });

  testWidgets('a sign-in the SDK ends by itself (not the button) takes the '
      'sentence with it', (tester) async {
    final b = _LogoutBackend(user: () => jsonResponse(_kakaoMember()));
    final auth = await member(b);
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: auth,
    );
    await settle(tester, 20);
    final service = await _signedInWithKakao(tester, h);

    // No call site of the account screen is involved.
    final out = auth.auth!.signOut();
    await settle(tester, 20);
    await out;
    expect(h.auth.session, isNull);
    expect(field('member-email'), findsOneWidget, reason: 'the sign-in form');
    expect(find.byType(SocialAuthBlock), findsOneWidget);
    expect(find.text(SocialAuthMessages.signedIn), findsNothing);
    expect(service.message, '');
    expectClean(tester);
  });

  // SocialAuth.tsx `callbackFailed` (lib/auth.ts authReturn.failed) is read
  // by every newly mounted <SocialAuth>: after a failed return the web shows
  // its sentence in the signed-in view too. Nobody → a member drops nothing;
  // a member who leaves or is replaced does.
  test('the service drops its sentences when a member leaves or is replaced, '
      'not when one arrives', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var next = 'member-1';
    final b = _LogoutBackend()
      ..routes.add(
        (r) => r.url.path.endsWith('/auth/v1/token')
            ? jsonResponse(jsonDecode(jsonEncode(sessionJson(next))) as Object)
            : null,
      );
    final auth = await member(b);
    final sdk = auth.auth!;
    await sdk.signOut();
    await pumpEventQueue();
    expect(auth.userId, isNull);
    final service = SocialAuthService(
      auth: auth,
      prefs: prefs,
      client: b.client(),
    );
    Future<void> signIn(String id) async {
      next = id;
      await sdk.signInWithPassword(email: '$id@example.com', password: 'pw');
      await pumpEventQueue();
      expect(auth.userId, id);
    }

    // The provider sent the visitor back with an error; they then sign in
    // with their e-mail: the sentence stays (as on the web).
    await service.finishCallback(failed: true);
    expect(service.error, SocialAuthMessages.failed);
    await signIn('member-1');
    expect(service.error, SocialAuthMessages.failed);

    // Another member takes over: not theirs.
    await signIn('member-2');
    expect(service.error, '');
    expect(service.message, '');

    // … and what was said to that member goes when they leave.
    await service.finishCallback(failed: true);
    expect(service.error, SocialAuthMessages.failed);
    await sdk.signOut();
    await pumpEventQueue();
    expect(auth.userId, isNull);
    expect(service.error, '');

    // A disposed service no longer listens.
    await service.finishCallback(failed: true);
    service.dispose();
    await signIn('member-1');
    await sdk.signOut();
    await pumpEventQueue();
    expect(service.error, SocialAuthMessages.failed);
    auth.dispose();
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

  // RF4-3: the service drops the left-over sentence after the first frame
  // (it notifies); that frame must not carry it either — a live region is
  // announced once it appears, also when it is gone a frame later.
  testWidgets('점검 refusal: the first frame of the next visit is built without '
      'it, and a press in that visit shows a new one', (tester) async {
    final b = MockBackend([
      (r) => r.path == '/maintenance' ? ok({'on': true}) : null,
    ]);
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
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
    final service = _service(tester);
    await tapIn(tester, find.byKey(const ValueKey('social-google')));
    await settle(tester);
    expect(_inBlock(maintenanceMessage), findsOneWidget);

    shown.value = false;
    await settle(tester);
    expect(service.error, maintenanceMessage, reason: 'still in the service');
    shown.value = true;
    await tester.pump(); // one frame: the new block's first
    expect(find.byType(SocialAuthBlock), findsOneWidget);
    expect(find.text(maintenanceMessage), findsNothing);
    await settle(tester);
    expect(find.text(maintenanceMessage), findsNothing);
    expect(service.error, '');

    // Still 점검: a press in this visit is refused and says so.
    await tapIn(tester, find.byKey(const ValueKey('social-google')));
    await settle(tester);
    expect(service.error, maintenanceMessage);
    expect(_inBlock(maintenanceMessage), findsOneWidget);
    expectClean(tester);
  });

  testWidgets('the outcome of a return classified before the buttons exist '
      'is in their first frame', (tester) async {
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await pumpWp9(
      tester,
      ValueListenableBuilder<bool>(
        valueListenable: shown,
        builder: (_, on, _) =>
            on ? const AccountEntry() : const Text('another screen'),
      ),
    );
    await settle(tester);
    final service = _service(tester);
    shown.value = false;
    await settle(tester);

    await service.finishCallback(failed: true);
    expect(service.error, SocialAuthMessages.failed);
    shown.value = true;
    await tester.pump();
    expect(_inBlock(SocialAuthMessages.failed), findsOneWidget);
    await settle(tester);
    expect(_inBlock(SocialAuthMessages.failed), findsOneWidget);
    expectClean(tester);
  });

  // A refusal next to an attempt that waits for its return is not a
  // left-over: the service keeps it, so the block shows it from the start.
  testWidgets('a 점검 refusal the service keeps (an attempt is waiting) is '
      'shown from the first frame', (tester) async {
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
    shown.value = false;
    await settle(tester);
    shown.value = true;
    await tester.pump();
    expect(_inBlock(maintenanceMessage), findsOneWidget);
    await settle(tester);
    expect(_inBlock(maintenanceMessage), findsOneWidget);
    expect(service.error, maintenanceMessage);
    expectClean(tester);
  });
}
