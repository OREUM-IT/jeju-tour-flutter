// 회원 탈퇴 (client/features/auth/AccountDelete.tsx, mounted last in the
// signed-in 내 계정): the web's own vectors (tests/member-login.spec.ts
// 「회원 탈퇴」) and the outcomes of the delete request.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/auth/auth_controller.dart';
import 'package:jeju_tour_flutter/auth/supabase_bootstrap.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/core/maintenance.dart';
import 'package:jeju_tour_flutter/features/account/account_delete.dart';
import 'package:jeju_tour_flutter/features/account/entry.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:jeju_tour_flutter/ui/buttons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account_page_test.dart' show field;
import 'wp9_harness.dart';

const _paragraph1 =
    '탈퇴하면 계정과 회원 정보, 내 여행 · 저장한 일정 · 티켓 · 한라산 탐방 기록 · 에코 스탬프 · 나만의 테마 · 맞춤 추천 기록이 바로 지워지고 되돌릴 수 없어요.';
const _paragraph2 =
    '커뮤니티 글 · 댓글과 닉네임으로 남긴 공개 기록(완봉 인증 · 챌린지 · 그린 경로 · 자전거길 스탬프)은 함께 지우지 않으면 그대로 남고, 탈퇴한 뒤에는 고치거나 지울 수 없어요.';
const _agreeText = '위 내용을 확인했고 회원 탈퇴에 동의합니다.';
const _unavailable = '지금은 탈퇴를 처리할 수 없습니다. 잠시 후 다시 시도해 주세요.';
const _notCompleted = '탈퇴를 완료하지 못했습니다. 잠시 후 다시 시도해 주세요.';
const _done = '회원 탈퇴가 완료됐어요. 그동안 이용해 주셔서 감사합니다.';

const _open = ValueKey('account-delete-open');
const _public = ValueKey('account-delete-public');
const _agree = ValueKey('account-delete-agree');
const _cancel = ValueKey('account-delete-cancel');
const _submit = ValueKey('account-delete-submit');
const _close = ValueKey('account-delete-close');

/// Supabase's answer for a member that no longer exists.
http.Response _noSuchUser() => jsonResponse({
  'code': 403,
  'error_code': 'user_not_found',
  'msg': 'User from sub claim in JWT does not exist',
}, 403);

/// The server with /api/member/account. [info] answers the GET, [onDelete]
/// the DELETE, [user] Supabase's user read. A [getGate] / [deleteGate] holds
/// that request until the test completes it; [offline] drops the DELETE.
class AccountBackend extends MockBackend {
  AccountBackend({
    Object? info = const {
      'canDelete': true,
      'publicRecords': 2,
      'communityPosts': 1,
    },
    http.Response Function()? get,
    http.Response Function()? onDelete,
    http.Response Function()? user,
  }) {
    routes.addAll([
      (r) => r.path == '/member/account' && r.method == 'GET'
          ? (get?.call() ?? ok(info))
          : null,
      (r) => r.path == '/member/account' && r.method == 'DELETE'
          ? (onDelete?.call() ?? ok({'deleted': true}))
          : null,
      (r) => r.url.path.endsWith('/auth/v1/user')
          ? (user?.call() ?? _noSuchUser())
          : null,
    ]);
  }

  Completer<void>? getGate;
  Completer<void>? deleteGate;
  bool offline = false;

  /// DELETE requests that left the app (counted before any gate).
  int deletesStarted = 0;

  @override
  MockClient client() {
    final inner = super.client();
    return MockClient((request) async {
      if (request.url.path.endsWith('/member/account')) {
        if (request.method == 'DELETE') {
          deletesStarted++;
          await deleteGate?.future;
          if (offline) throw http.ClientException('offline');
        } else {
          await getGate?.future;
        }
      }
      // The handler's request is already finalised: hand on a copy.
      final copy = http.Request(request.method, request.url)
        ..headers.addAll(request.headers)
        ..bodyBytes = request.bodyBytes;
      return http.Response.fromStream(await inner.send(copy));
    });
  }

  List<Req> get gets => where('GET', '/member/account');
  List<Req> get deletes => where('DELETE', '/member/account');

  /// Requests to Supabase auth by name, without the provider-settings read.
  List<Req> supabase(String name) => [
    for (final r in requests)
      if (r.url.path.endsWith('/auth/v1/$name')) r,
  ];
}

/// A signed-in member on the real controller: GoTrue over the mock backend.
Future<AuthController> member(MockBackend b, [String id = 'member-1']) async {
  final client = GoTrueClient(
    url: '${ApiConfig.supabaseUrl}/auth/v1',
    headers: {'apikey': ApiConfig.supabasePublishableKey},
    httpClient: b.client(),
    asyncStorage: SecurePkceStorage(MemorySecretStorage()),
    autoRefreshToken: false,
  );
  await client.setInitialSession(jsonEncode(sessionJson(id)));
  return AuthController(client, removeStoredSession: () async {});
}

bool _checked(WidgetTester tester, Key row) => tester
    .widget<Checkbox>(
      find.descendant(of: find.byKey(row), matching: find.byType(Checkbox)),
    )
    .value!;

bool _enabled(WidgetTester tester, Key button) =>
    tester.widget<OreumButton>(find.byKey(button)).onPressed != null;

Future<void> _openPanel(WidgetTester tester) async {
  await tapIn(tester, find.byKey(_open));
  await settle(tester);
}

void main() {
  testWidgets('the entry is one closed link after 로그아웃; nothing is asked '
      'until it is opened', (tester) async {
    final b = AccountBackend();
    await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    expect(find.text('내 계정'), findsOneWidget);
    expect(find.byKey(_open), findsOneWidget);
    expect(find.text('회원 탈퇴'), findsOneWidget);
    expect(find.text(_paragraph1), findsNothing);
    expect(find.byKey(_submit), findsNothing);
    expect(b.gets, isEmpty, reason: '열기 전에는 아무것도 묻지 않는다');
    expect(
      tester.getTopLeft(find.byKey(_open)).dy,
      greaterThan(tester.getBottomLeft(find.text('로그아웃')).dy),
    );
    expectClean(tester);
  });

  testWidgets('asks for consent, sends the confirmation and clears this '
      "device's sign-in", (tester) async {
    final b = AccountBackend();
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    await _openPanel(tester);

    final get = b.gets.single;
    expect(get.headers['Authorization'], 'Bearer token-member-1');
    expect(get.body, isNull);
    expect(find.text('회원 탈퇴'), findsOneWidget, reason: 'the heading');
    expect(find.byKey(_open), findsNothing);
    expect(find.text(_paragraph1), findsOneWidget);
    expect(find.text(_paragraph2), findsOneWidget);
    expect(find.text('내가 남긴 커뮤니티 글 · 댓글 1개와 공개 기록 2개도 함께 지우기'), findsOneWidget);
    expect(find.text(_agreeText), findsOneWidget);
    expect(_checked(tester, _public), isFalse, reason: "the web's default");
    expect(_checked(tester, _agree), isFalse);
    expect(_enabled(tester, _submit), isFalse);
    expect(find.text('탈퇴하기'), findsOneWidget);

    // Pressing the disabled button sends nothing.
    await tapIn(tester, find.byKey(_submit));
    await settle(tester);
    expect(b.deletesStarted, 0);

    // 취소하면 닫히고 동의는 남지 않는다
    await tapIn(tester, find.byKey(_agree));
    await tester.pump();
    expect(_checked(tester, _agree), isTrue);
    expect(_enabled(tester, _submit), isTrue);
    await tapIn(tester, find.byKey(_cancel));
    await settle(tester);
    expect(find.text(_paragraph1), findsNothing);
    expect(find.byKey(_open), findsOneWidget);
    await _openPanel(tester);
    expect(b.gets, hasLength(2));
    expect(_checked(tester, _agree), isFalse);
    expect(_enabled(tester, _submit), isFalse);
    expect(b.deletesStarted, 0);
    expect(h.auth.session, isNotNull);

    await tapIn(tester, find.text('내가 남긴 커뮤니티 글 · 댓글 1개와 공개 기록 2개도 함께 지우기'));
    await tapIn(tester, find.text(_agreeText));
    await tester.pump();
    expect(_checked(tester, _public), isTrue);
    expect(_checked(tester, _agree), isTrue);
    await tapIn(tester, find.byKey(_submit));
    await settle(tester, 20);

    final sent = b.deletes.single;
    expect(sent.body, {'confirm': 'delete-my-account', 'removePublic': true});
    expect(sent.headers['Authorization'], 'Bearer token-member-1');
    expect(sent.headers['content-type'], startsWith('application/json'));
    expect(accountDeleteConfirm, 'delete-my-account');

    expect(find.text(_done), findsOneWidget);
    expect(find.text('내 계정'), findsNothing);
    expect(find.text('로그인'), findsWidgets);
    expect(field('member-email'), findsOneWidget);
    expect(
      tester.widget<TextField>(field('member-email')).controller!.text,
      '',
    );
    expect(find.byKey(_open), findsNothing);
    // Only this device's sign-in: a local-scope sign-out.
    expect(h.auth.session, isNull);
    expect(b.supabase('logout').single.url.queryParameters['scope'], 'local');
    expect(b.supabase('user'), isEmpty);
    expectClean(tester);
  });

  testWidgets('no choice to remove public content when there is none; a '
      'failed delete (503) keeps the member signed in and can be retried', (
    tester,
  ) async {
    final b = AccountBackend(
      info: {'canDelete': true, 'publicRecords': 0, 'communityPosts': 0},
      onDelete: () =>
          jsonResponse({'success': false, 'code': 'delete_unavailable'}, 503),
    );
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    await _openPanel(tester);
    expect(find.byKey(_submit), findsOneWidget);
    expect(find.byKey(_public), findsNothing);
    expect(find.textContaining('함께 지우기'), findsNothing);
    await tapIn(tester, find.byKey(_agree));
    await tapIn(tester, find.byKey(_submit));
    await settle(tester, 20);

    expect(find.text(_notCompleted), findsOneWidget);
    expect(b.deletes.single.body, {
      'confirm': 'delete-my-account',
      'removePublic': false,
    });
    expect(find.text('내 계정'), findsOneWidget);
    expect(find.text(_done), findsNothing);
    expect(_enabled(tester, _submit), isTrue, reason: '다시 시도할 수 있다');
    expect(find.byKey(_close), findsNothing);
    expect(h.auth.session, isNotNull);
    expect(b.supabase('logout'), isEmpty);
    expect(b.supabase('user'), isEmpty, reason: 'only a 401 asks Supabase');
    expectClean(tester);

    await tapIn(tester, find.byKey(_submit));
    await settle(tester, 20);
    expect(b.deletes, hasLength(2));
  });

  testWidgets('canDelete: false shows only the notice, no agreement and no '
      'button', (tester) async {
    final b = AccountBackend(
      info: {'canDelete': false, 'publicRecords': 3, 'communityPosts': 4},
    );
    await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    await _openPanel(tester);
    expect(find.text(_unavailable), findsOneWidget);
    expect(find.text(_paragraph1), findsOneWidget);
    expect(find.byKey(_submit), findsNothing);
    expect(find.byKey(_agree), findsNothing);
    expect(find.byKey(_public), findsNothing);
    expect(find.text('탈퇴하기'), findsNothing);
    expect(b.deletesStarted, 0);
    expectClean(tester);
  });

  testWidgets('the info read failing (503 account_unavailable) shows the '
      'notice with 닫기, which closes the panel', (tester) async {
    final b = AccountBackend(
      get: () =>
          jsonResponse({'success': false, 'code': 'account_unavailable'}, 503),
    );
    await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    await _openPanel(tester);
    expect(find.text(_unavailable), findsOneWidget);
    expect(find.byKey(_submit), findsNothing);
    expect(find.text('닫기'), findsOneWidget);
    await tapIn(tester, find.byKey(_close));
    await settle(tester);
    expect(find.text(_unavailable), findsNothing);
    expect(find.byKey(_open), findsOneWidget);
    expectClean(tester);
  });

  testWidgets('the button shows progress and a second press sends nothing: '
      'one DELETE', (tester) async {
    final b = AccountBackend()..deleteGate = Completer<void>();
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    await _openPanel(tester);
    await tapIn(tester, find.byKey(_agree));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(find.byKey(_submit));
    await tester.pump(const Duration(milliseconds: 400));
    // Twice before the screen had a chance to redraw the button.
    await tester.tap(find.byKey(_submit));
    await tester.tap(find.byKey(_submit));
    await settle(tester);
    expect(find.text('탈퇴 처리 중…'), findsOneWidget);
    expect(find.text('탈퇴하기'), findsNothing);
    expect(_enabled(tester, _submit), isFalse);
    expect(_enabled(tester, _cancel), isFalse);
    await tester.tap(find.byKey(_submit), warnIfMissed: false);
    await tester.tap(find.byKey(_agree), warnIfMissed: false);
    await settle(tester);
    expect(_checked(tester, _agree), isTrue, reason: 'the form is locked');
    expect(b.deletesStarted, 1);
    expect(
      h.auth.session,
      isNotNull,
      reason: 'not signed out before the answer',
    );
    expectClean(tester);

    b.deleteGate!.complete();
    await settle(tester, 20);
    expect(b.deletesStarted, 1);
    expect(b.deletes, hasLength(1));
    expect(find.text(_done), findsOneWidget);
    expect(h.auth.session, isNull);
  });

  testWidgets('a 401 after which Supabase says the member is gone counts as '
      'deleted', (tester) async {
    final b = AccountBackend(
      onDelete: () => jsonResponse({
        'success': false,
        'message': '로그인 상태를 확인하지 못했습니다. 다시 로그인해 주세요.',
      }, 401),
      user: _noSuchUser,
    );
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    await _openPanel(tester);
    await tapIn(tester, find.byKey(_agree));
    await tapIn(tester, find.byKey(_submit));
    await settle(tester, 20);
    expect(b.deletes, hasLength(1));
    final read = b.supabase('user').single;
    expect(read.method, 'GET');
    expect(read.headers['Authorization'], 'Bearer token-member-1');
    expect(find.text(_done), findsOneWidget);
    expect(find.text('내 계정'), findsNothing);
    expect(h.auth.session, isNull);
    expectClean(tester);
  });

  testWidgets('a 401 while the member still exists is a failure: the session '
      'stays', (tester) async {
    final b = AccountBackend(
      onDelete: () =>
          jsonResponse({'success': false, 'message': '로그인이 필요합니다.'}, 401),
      user: () => jsonResponse(sessionJson('member-1')['user'] as Object),
    );
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    await _openPanel(tester);
    await tapIn(tester, find.byKey(_agree));
    await tapIn(tester, find.byKey(_submit));
    await settle(tester, 20);
    expect(b.supabase('user'), hasLength(1));
    expect(find.text(_notCompleted), findsOneWidget);
    expect(find.text(_done), findsNothing);
    expect(find.text('내 계정'), findsOneWidget);
    expect(h.auth.session, isNotNull);
    expect(b.supabase('logout'), isEmpty);
    expect(_enabled(tester, _submit), isTrue);
    expectClean(tester);
  });

  testWidgets('400 confirm_required is a failure with the same sentence', (
    tester,
  ) async {
    final b = AccountBackend(
      onDelete: () =>
          jsonResponse({'success': false, 'code': 'confirm_required'}, 400),
    );
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    await _openPanel(tester);
    await tapIn(tester, find.byKey(_agree));
    await tapIn(tester, find.byKey(_submit));
    await settle(tester, 20);
    expect(find.text(_notCompleted), findsOneWidget);
    expect(h.auth.session, isNotNull);
    expect(b.supabase('user'), isEmpty);
    expectClean(tester);
  });

  testWidgets('점검 중: the server refuses the DELETE (503 MAINTENANCE) and the '
      'screen says what the web says — it does not ask /maintenance first', (
    tester,
  ) async {
    final b = AccountBackend(
      onDelete: () => jsonResponse({
        'success': false,
        'code': maintenanceCode,
        'message': maintenanceMessage,
      }, 503),
    );
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    await _openPanel(tester);
    await tapIn(tester, find.byKey(_agree));
    await tapIn(tester, find.byKey(_submit));
    await settle(tester, 20);
    expect(b.where('GET', '/maintenance'), isEmpty);
    expect(b.deletes, hasLength(1));
    expect(find.text(_notCompleted), findsOneWidget);
    expect(find.text(maintenanceMessage), findsNothing);
    expect(h.auth.session, isNotNull);
    expectClean(tester);
  });

  testWidgets('no connection: the outcome is not known — neither done nor '
      'signed out, Supabase is not asked, and the member can try again', (
    tester,
  ) async {
    final b = AccountBackend()..offline = true;
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    await _openPanel(tester);
    await tapIn(tester, find.byKey(_agree));
    await tapIn(tester, find.byKey(_submit));
    await settle(tester, 20);
    expect(b.deletesStarted, 1);
    expect(find.text(_notCompleted), findsOneWidget);
    expect(find.text(_done), findsNothing);
    expect(h.auth.session, isNotNull);
    expect(b.supabase('user'), isEmpty);
    expect(b.supabase('logout'), isEmpty);
    expect(_enabled(tester, _submit), isTrue);
    expect(_checked(tester, _agree), isTrue);

    // The earlier request did delete the account: the retry gets a 401 and
    // Supabase no longer knows the member.
    b.offline = false;
    b.routes.insert(
      0,
      (r) => r.path == '/member/account' && r.method == 'DELETE'
          ? jsonResponse({'success': false, 'message': '로그인이 필요합니다.'}, 401)
          : null,
    );
    await tapIn(tester, find.byKey(_submit));
    await settle(tester, 20);
    expect(b.deletesStarted, 2);
    expect(find.text(_done), findsOneWidget);
    expect(h.auth.session, isNull);
    expectClean(tester);
  });

  testWidgets('no answer in time: the same sentence, still signed in', (
    tester,
  ) async {
    final b = AccountBackend()..deleteGate = Completer<void>();
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    await _openPanel(tester);
    await tapIn(tester, find.byKey(_agree));
    await tapIn(tester, find.byKey(_submit));
    await settle(tester);
    expect(find.text('탈퇴 처리 중…'), findsOneWidget);
    await tester.pump(ApiConfig.defaultTimeout + const Duration(seconds: 1));
    await settle(tester);
    expect(find.text(_notCompleted), findsOneWidget);
    expect(find.text(_done), findsNothing);
    expect(h.auth.session, isNotNull);
    expect(b.supabase('user'), isEmpty);
    expect(_enabled(tester, _submit), isTrue);
    b.deleteGate!.complete();
    await settle(tester);
    expectClean(tester);
  });

  testWidgets('leaving the screen does not cut the delete request: once the '
      "server answers, this device's sign-in is removed", (tester) async {
    final b = AccountBackend()..deleteGate = Completer<void>();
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
      auth: await member(b),
    );
    await settle(tester, 20);
    await _openPanel(tester);
    await tapIn(tester, find.byKey(_agree));
    await tapIn(tester, find.byKey(_submit));
    await settle(tester);
    expect(b.deletesStarted, 1);

    shown.value = false;
    await settle(tester);
    expect(find.text('another screen'), findsOneWidget);
    expect(h.auth.session, isNotNull);

    b.deleteGate!.complete();
    await settle(tester, 20);
    expect(b.deletes, hasLength(1), reason: 'the request reached the server');
    expect(h.auth.session, isNull);
    expect(b.supabase('logout').single.url.queryParameters['scope'], 'local');
    expectClean(tester);

    // Back on the account screen the member is signed out.
    shown.value = true;
    await settle(tester);
    expect(find.text('내 계정'), findsNothing);
    expect(find.text('로그인'), findsWidgets);
    expectClean(tester);
  });

  testWidgets('another member never inherits an open confirmation: a '
      'different user id starts from the closed link', (tester) async {
    final b = AccountBackend();
    final auth = FakeAuth(user: 'member-1');
    await pumpWp9(tester, const AccountEntry(), backend: b, auth: auth);
    await settle(tester, 20);
    await _openPanel(tester);
    await tapIn(tester, find.byKey(_public));
    await tapIn(tester, find.byKey(_agree));
    await tester.pump();
    expect(_enabled(tester, _submit), isTrue);
    expect(b.gets.single.headers['Authorization'], 'Bearer token-member-1');

    auth.signIn('member-2');
    await settle(tester, 20);
    expect(find.text('내 계정'), findsOneWidget);
    expect(find.byKey(_open), findsOneWidget);
    expect(find.byKey(_submit), findsNothing);
    expect(find.text(_paragraph1), findsNothing);
    expect(b.gets, hasLength(1), reason: 'not asked for the new member');
    expect(b.deletesStarted, 0);

    await _openPanel(tester);
    expect(b.gets, hasLength(2));
    expect(b.gets.last.headers['Authorization'], 'Bearer token-member-2');
    expect(_checked(tester, _agree), isFalse);
    expect(_checked(tester, _public), isFalse);
    expect(_enabled(tester, _submit), isFalse);
    expectClean(tester);
  });

  testWidgets("a member's info that arrives after the account changed is "
      'not shown to the next member', (tester) async {
    final b = AccountBackend()..getGate = Completer<void>();
    final auth = FakeAuth(user: 'member-1');
    await pumpWp9(tester, const AccountEntry(), backend: b, auth: auth);
    await settle(tester, 20);
    await _openPanel(tester);
    expect(find.text('처리 중…'), findsOneWidget);
    expect(find.byKey(_submit), findsNothing);

    auth.signIn('member-2');
    await settle(tester);
    b.getGate!.complete();
    await settle(tester, 20);
    expect(find.byKey(_open), findsOneWidget);
    expect(find.byKey(_submit), findsNothing);
    expect(find.textContaining('함께 지우기'), findsNothing);
    expectClean(tester);
  });

  for (final theme in ThemeChoice.values) {
    testWidgets('the open form and the progress state fit at 360 px '
        '(${theme.name})', (tester) async {
      final b = AccountBackend(
        info: {'canDelete': true, 'publicRecords': 128, 'communityPosts': 1024},
      )..deleteGate = Completer<void>();
      await pumpWp9(
        tester,
        const AccountEntry(),
        backend: b,
        auth: await member(b),
        theme: theme,
      );
      await settle(tester, 20);
      expectClean(tester);
      await _openPanel(tester);
      expect(
        find.text('내가 남긴 커뮤니티 글 · 댓글 1024개와 공개 기록 128개도 함께 지우기'),
        findsOneWidget,
      );
      // Each control is at least 44 px tall (min-h-11).
      for (final key in [_public, _agree, _cancel, _submit]) {
        expect(
          tester.getSize(find.byKey(key)).height,
          greaterThanOrEqualTo(44),
        );
      }
      // The two buttons share the row equally.
      expect(
        tester.getSize(find.byKey(_cancel)).width,
        tester.getSize(find.byKey(_submit)).width,
      );
      expectClean(tester);
      await tapIn(tester, find.byKey(_agree));
      await tapIn(tester, find.byKey(_submit));
      await settle(tester);
      expect(find.text('탈퇴 처리 중…'), findsOneWidget);
      expectClean(tester);
      b.deleteGate!.complete();
      await settle(tester, 20);
      expect(find.text(_done), findsOneWidget);
      expectClean(tester);
    });
  }
}
