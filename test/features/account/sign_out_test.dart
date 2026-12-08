// 로그아웃 whose request to Supabase fails (AccountPage.tsx 로그아웃 button).
//
// The web signs out with supabase-js, which keeps the member signed in when
// the request fails: '로그아웃하지 못했습니다. 다시 시도해 주세요.' stands in
// the signed-in view, next to the button that tries again. The Dart SDK
// removes this device's sign-in first, asks Supabase afterwards and passes
// on a failure of that request (gotrue `_signOut`): the member is signed
// out here and the sign-in form is shown, where nothing can be tried again
// — so that is a finished sign-out, without the sentence. The sentence is
// kept for a sign-in that is still there.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/account/entry.dart';
import 'package:jeju_tour_flutter/ui/buttons.dart';

import 'account_delete_test.dart' show AccountBackend, member;
import 'account_page_test.dart' show field;
import 'wp9_harness.dart';

const _failed = '로그아웃하지 못했습니다. 다시 시도해 주세요.';

/// Signing out fails and the member stays signed in (what the web's SDK
/// does when the request fails).
class _StuckAuth extends FakeAuth {
  _StuckAuth() : super(user: 'member-1');
  int asked = 0;

  @override
  Future<void> signOut() async {
    asked++;
    throw StateError('no answer');
  }
}

void main() {
  testWidgets('Supabase answers 500: the member is signed out on this device '
      'and the sign-in form has no failure sentence', (tester) async {
    final b = AccountBackend(
      user: () => jsonResponse(sessionJson('member-1')['user'] as Object),
    );
    b.routes.insert(
      0,
      (r) => r.url.path.endsWith('/auth/v1/logout')
          ? jsonResponse({'code': 500, 'msg': 'Database error'}, 500)
          : null,
    );
    final h = await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: await member(b),
    );
    await settle(tester, 20);
    expect(find.text('내 계정'), findsOneWidget);

    await tapIn(tester, find.text('로그아웃'));
    await settle(tester, 20);
    expect(b.supabase('logout'), hasLength(1), reason: 'Supabase was asked');
    expect(h.auth.session, isNull);
    expect(find.text('내 계정'), findsNothing);
    expect(field('member-email'), findsOneWidget, reason: 'the sign-in form');
    expect(find.text(_failed), findsNothing);
    // The form works: nothing is left busy.
    expect(
      tester
          .widget<OreumButton>(find.byKey(const ValueKey('member-submit')))
          .onPressed,
      isNotNull,
    );
    expectClean(tester);
  });

  testWidgets('the request fails and the member is still signed in: the '
      'sentence, next to a 로그아웃 that can be pressed again', (tester) async {
    final auth = _StuckAuth();
    await pumpWp9(tester, const AccountEntry(), auth: auth);
    await settle(tester, 20);

    await tapIn(tester, find.text('로그아웃'));
    await settle(tester, 20);
    expect(auth.asked, 1);
    expect(auth.session, isNotNull);
    expect(find.text('내 계정'), findsOneWidget);
    expect(find.text(_failed), findsOneWidget);

    await tapIn(tester, find.text('로그아웃'));
    await settle(tester, 20);
    expect(auth.asked, 2, reason: 'not left busy');
    expect(find.text(_failed), findsOneWidget);
    expectClean(tester);
  });
}
