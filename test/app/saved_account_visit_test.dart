// 내 여행, signed out: the account form starts fresh on every visit.
//
// The web mounts the account screen anew whenever the view changes (App.tsx
// `view === 'saved' && !auth.session && <AccountPage …/>`, AccountPage.tsx
// `useState(false)` for the consent box), so a ticked box or a typed
// password of an earlier visit is not there when 내 여행 is opened again. In
// the app the 내 여행 tab stays alive behind the other tabs
// (StatefulShellRoute.indexedStack), so TripsEntry keys the screen by the
// visit.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/bottom_nav.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/features/account/account_page.dart';
import 'package:jeju_tour_flutter/features/account/privacy_consent.dart';
import 'package:jeju_tour_flutter/features/home/entry.dart';

import '../features/account/account_page_test.dart' show field;
import 'app_harness.dart';

Finder _menu(String label) =>
    find.descendant(of: find.byType(AppBottomNav), matching: find.text(label));

Checkbox _box(WidgetTester tester) => tester.widget<Checkbox>(
  find.descendant(
    of: find.byType(PrivacyConsentCheck),
    matching: find.byType(Checkbox),
  ),
);

Future<void> _tapIn(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    ShellState.resetForTest();
    ShellState.introSeen = true;
    ShellState.welcomeHandled = true;
  });

  testWidgets('a ticked consent box and a typed password do not wait in '
      '내 여행 for the next visit', (tester) async {
    await pumpApp(tester, height: 1400);
    await tester.pumpAndSettle();

    await tester.tap(_menu('내 여행'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountPage), findsOneWidget);
    expect(find.byType(PrivacyConsentCheck), findsNothing, reason: '로그인');

    await _tapIn(tester, find.byKey(const ValueKey('mode-signup')));
    await tester.enterText(field('member-email'), 'new@example.com');
    await tester.enterText(field('member-password'), 'secret-pass');
    await _tapIn(tester, find.byKey(const ValueKey('signup-agree')));
    expect(_box(tester).value, isTrue);
    final first = tester.state(find.byType(AccountPage));

    // Away to another tab and back.
    await tester.tap(_menu('홈'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeEntry), findsOneWidget);
    await tester.tap(_menu('내 여행'));
    await tester.pumpAndSettle();

    final second = tester.state(find.byType(AccountPage));
    expect(identical(first, second), isFalse, reason: 'a new form');
    expect(first.mounted, isFalse, reason: 'the old one is gone');
    // As the web: the sign-in form, nothing typed, no box.
    expect(find.byType(PrivacyConsentCheck), findsNothing);
    expect(
      tester.widget<TextField>(field('member-email')).controller!.text,
      '',
    );
    expect(
      tester.widget<TextField>(field('member-password')).controller!.text,
      '',
    );
    // And when sign-up is opened again, the box is not ticked.
    await _tapIn(tester, find.byKey(const ValueKey('mode-signup')));
    expect(_box(tester).value, isFalse);
    expect(
      tester.widget<TextField>(field('member-password')).controller!.text,
      '',
    );
    expect(tester.takeException(), isNull);
    await unpumpApp(tester);
  });
}
