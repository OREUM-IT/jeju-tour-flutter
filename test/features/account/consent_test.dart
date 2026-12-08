// 가입 동의와 개인정보처리방침 링크 (web commit 259583e —
// client/features/auth/AccountPage.tsx · SocialAuth.tsx · lib/privacy.ts):
// e-mail sign-up step 1 has a required box "만 14세 이상이며
// 개인정보처리방침에 동의합니다." with a link to the policy, and the social
// block says that a first social sign-up counts as that consent.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsValidationResult;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/core/privacy.dart';
import 'package:jeju_tour_flutter/features/account/entry.dart';
import 'package:jeju_tour_flutter/features/account/privacy_consent.dart';
import 'package:jeju_tour_flutter/features/account/social_auth_block.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';

import 'account_page_test.dart' show field, realAuth, userJson;
import 'launch_recorder.dart';
import 'maintenance_gate_test.dart' show RecoveryAuth;
import 'wp9_harness.dart';

const sentence = '만 14세 이상이며 개인정보처리방침에 동의합니다.';
const socialSentence = '간편 로그인으로 처음 가입하면 만 14세 이상이며 개인정보처리방침에 동의한 것으로 봅니다.';

final agree = find.byKey(const ValueKey('signup-agree'));
final agreeLink = find.byKey(const ValueKey('signup-privacy-link'));
final socialLink = find.byKey(const ValueKey('social-privacy-link'));
final submit = find.byKey(const ValueKey('member-submit'));

/// '필수' under the box while a submit without the tick stands refused.
final required = find.descendant(
  of: find.byType(PrivacyConsentCheck),
  matching: find.text('필수'),
);

Checkbox box(WidgetTester tester) => tester.widget<Checkbox>(
  find.descendant(
    of: find.byType(PrivacyConsentCheck),
    matching: find.byType(Checkbox),
  ),
);

MockBackend signupBackend() => MockBackend([
  (r) => r.url.path.endsWith('/auth/v1/signup')
      ? jsonResponse(userJson('new-user'))
      : null,
]);

Future<void> openSignup(WidgetTester tester) async {
  await tapIn(tester, find.byKey(const ValueKey('mode-signup')));
  await settle(tester);
}

Future<void> fillSignup(WidgetTester tester) async {
  await tester.enterText(field('member-email'), 'new@example.com');
  await tester.enterText(field('signup-nickname'), '한라봉');
  await tester.enterText(field('member-password'), 'secret-pass');
  await tester.enterText(field('member-confirm'), 'secret-pass');
}

void main() {
  test('the policy address is the production site\'s /privacy', () {
    expect(privacyUrl, 'https://www.oreumit.com/privacy');
  });

  testWidgets('sign-up does not go on while the box is not ticked — no '
      "request, the box gets the focus and '필수' under it — and goes on "
      'once it is', (tester) async {
    final b = signupBackend();
    await pumpWp9(tester, const AccountEntry(), backend: b, auth: realAuth(b));
    await settle(tester);
    await openSignup(tester);
    expect(find.text(sentence), findsOneWidget);
    expect(box(tester).value, isFalse);
    await fillSignup(tester);

    await tapIn(tester, submit);
    await settle(tester);
    expect(b.requests.where((r) => r.url.path.endsWith('/signup')), isEmpty);
    expect(
      b.where('GET', '/maintenance'),
      isEmpty,
      reason: 'refused before the submit starts, as the browser does',
    );
    expect(find.text('1단계 · 계정 정보'), findsOneWidget);
    expect(find.text('처리 중…'), findsNothing);
    // The submit button is not disabled and the page's own error box stays
    // empty (the web leaves this to the browser's `required` check, whose
    // bubble at the box the caption under it stands for).
    expect(find.text('인증코드 받기'), findsOneWidget);
    expect(find.byKey(const ValueKey('member-token')), findsNothing);
    expect(box(tester).focusNode!.hasFocus, isTrue);
    expect(required, findsOneWidget);
    expect(
      tester
          .widget<PrivacyConsentCheck>(find.byType(PrivacyConsentCheck))
          .invalid,
      isTrue,
    );
    // What was typed is kept.
    expect(
      tester.widget<TextField>(field('member-password')).controller!.text,
      'secret-pass',
    );
    expectClean(tester);

    await tapIn(tester, agree);
    await tester.pump();
    expect(box(tester).value, isTrue);
    expect(
      tester
          .widget<PrivacyConsentCheck>(find.byType(PrivacyConsentCheck))
          .invalid,
      isFalse,
    );
    expect(required, findsNothing);
    await tapIn(tester, submit);
    await settle(tester);
    expect(
      b.requests.where((r) => r.url.path.endsWith('/signup')),
      hasLength(1),
    );
    expect(find.text('2단계 · 이메일 인증'), findsOneWidget);
    // Step 2 (the code) has no box.
    expect(find.byType(PrivacyConsentCheck), findsNothing);
    expect(find.text(sentence), findsNothing);
    expectClean(tester);
  });

  testWidgets('Enter in the password field is refused the same way', (
    tester,
  ) async {
    final b = signupBackend();
    await pumpWp9(tester, const AccountEntry(), backend: b, auth: realAuth(b));
    await settle(tester);
    await openSignup(tester);
    await fillSignup(tester);
    await tester.showKeyboard(field('member-password'));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(b.requests.where((r) => r.url.path.endsWith('/signup')), isEmpty);
    expect(box(tester).focusNode!.hasFocus, isTrue);
  });

  testWidgets('the box is only in sign-up step 1: not in sign-in, e-mail '
      'code, password reset or recovery', (tester) async {
    await pumpWp9(tester, const AccountEntry());
    await settle(tester);
    // 로그인.
    expect(find.byType(PrivacyConsentCheck), findsNothing);
    expect(find.text(sentence), findsNothing);
    for (final mode in ['verify', 'reset']) {
      await tapIn(tester, find.byKey(ValueKey('mode-$mode')));
      await settle(tester);
      expect(find.byType(PrivacyConsentCheck), findsNothing, reason: mode);
      expect(find.text(sentence), findsNothing, reason: mode);
    }
    await openSignup(tester);
    expect(find.byType(PrivacyConsentCheck), findsOneWidget);
    expectClean(tester);
  });

  testWidgets('recovery (new password) has no box and saves without it', (
    tester,
  ) async {
    final auth = RecoveryAuth();
    await pumpWp9(tester, const AccountEntry(), auth: auth);
    await settle(tester);
    expect(find.text('비밀번호 재설정'), findsOneWidget);
    expect(find.byType(PrivacyConsentCheck), findsNothing);
    expect(find.text(sentence), findsNothing);
    await tester.enterText(field('member-password'), 'new-secret-1');
    await tester.enterText(field('member-confirm'), 'new-secret-1');
    await tapIn(tester, submit);
    await settle(tester);
    expect(auth.saved, ['new-secret-1']);
  });

  testWidgets('a sign-up waiting for its code opens on step 2, without the '
      'box; 이메일 주소 변경 brings step 1 and the box back', (tester) async {
    await pumpWp9(
      tester,
      const AccountEntry(),
      prefs: {
        'oreum-pending-signup':
            '{"email":"wait@example.com","at":${DateTime.now().millisecondsSinceEpoch}}',
      },
    );
    await settle(tester);
    expect(find.text('2단계 · 이메일 인증'), findsOneWidget);
    expect(find.byType(PrivacyConsentCheck), findsNothing);
    await tapIn(tester, find.text('이메일 주소 변경'));
    await settle(tester);
    expect(find.text('1단계 · 계정 정보'), findsOneWidget);
    expect(box(tester).value, isFalse);
  });

  testWidgets('the box keeps its state while the screen is open (the web '
      'keeps `agreed` across mode changes)', (tester) async {
    await pumpWp9(tester, const AccountEntry());
    await settle(tester);
    await openSignup(tester);
    await tapIn(tester, agree);
    await tester.pump();
    expect(box(tester).value, isTrue);
    await tapIn(tester, find.byKey(const ValueKey('mode-login')));
    await settle(tester);
    expect(find.byType(PrivacyConsentCheck), findsNothing);
    await openSignup(tester);
    expect(box(tester).value, isTrue);
    // Tapping again unticks it.
    await tapIn(tester, agree);
    await tester.pump();
    expect(box(tester).value, isFalse);
  });

  testWidgets('the 개인정보처리방침 link opens the policy in the external '
      'browser and does not tick the box', (tester) async {
    final launched = recordLaunches();
    await pumpWp9(tester, const AccountEntry());
    await settle(tester);
    await openSignup(tester);
    await tapIn(tester, agreeLink);
    await settle(tester);
    expect(launched, ['https://www.oreumit.com/privacy']);
    expect(box(tester).value, isFalse);
    expect(find.text('링크를 열지 못했어요.'), findsNothing);
    expectClean(tester);
  });

  testWidgets('keyboard and screen reader: the sentence labels the box, '
      'Space ticks it, the link is its own stop and opens with Enter', (
    tester,
  ) async {
    final launched = recordLaunches();
    final semantics = tester.ensureSemantics();
    await pumpWp9(tester, const AccountEntry(), width: 1280);
    await settle(tester);
    await openSignup(tester);
    final checkbox = find.descendant(
      of: find.byType(PrivacyConsentCheck),
      matching: find.byType(Checkbox),
    );
    expect(
      tester.getSemantics(checkbox),
      isSemantics(
        label: sentence,
        hasCheckedState: true,
        isChecked: false,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
      ),
    );
    final link = tester.getSemantics(
      find.descendant(of: agreeLink, matching: find.text('개인정보처리방침')),
    );
    expect(
      link,
      isSemantics(
        label: '개인정보처리방침',
        isLink: true,
        isFocusable: true,
        hasTapAction: true,
      ),
    );
    // No address on the node: on Flutter web a link with one becomes
    // `<a href>` without a target and the browser follows it in the app's
    // own tab as well (the tap opens the policy outside).
    expect(link.getSemanticsData().linkUrl, isNull);
    expect(
      link.id,
      isNot(tester.getSemantics(checkbox).id),
      reason: 'the link is not part of the box',
    );

    box(tester).focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(box(tester).value, isTrue);
    expect(
      tester.getSemantics(checkbox),
      isSemantics(label: sentence, isChecked: true),
    );
    // Tab: the next stop is the link.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(launched, [privacyUrl]);
    expect(box(tester).value, isTrue);
    semantics.dispose();
  });

  testWidgets('a refused submit marks the box invalid for assistive '
      "technology and says '필수' under it, in the danger colour and as a "
      'live region, until it is ticked', (tester) async {
    final semantics = tester.ensureSemantics();
    final b = signupBackend();
    await pumpWp9(tester, const AccountEntry(), backend: b, auth: realAuth(b));
    await settle(tester);
    await openSignup(tester);
    await fillSignup(tester);
    final checkbox = find.descendant(
      of: find.byType(PrivacyConsentCheck),
      matching: find.byType(Checkbox),
    );
    expect(
      tester.getSemantics(checkbox).getSemanticsData().validationResult,
      SemanticsValidationResult.none,
    );
    expect(required, findsNothing);
    await tapIn(tester, submit);
    await settle(tester);
    expect(
      tester.getSemantics(checkbox).getSemanticsData().validationResult,
      SemanticsValidationResult.invalid,
    );
    // Not by colour alone: a word under the box, announced when it appears.
    expect(required, findsOneWidget);
    expect(
      tester.getSemantics(required),
      isSemantics(label: '필수', isLiveRegion: true),
    );
    final context = tester.element(required);
    expect(tester.widget<Text>(required).style!.color, context.tokens.danger);
    expect(
      tester.getTopLeft(required).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(checkbox).dy),
      reason: 'under the box',
    );
    // The box still has the focus and the danger border.
    expect(box(tester).focusNode!.hasFocus, isTrue);
    expect(box(tester).side!.color, context.tokens.danger);
    await tapIn(tester, agree);
    await tester.pump();
    expect(
      tester.getSemantics(checkbox).getSemanticsData().validationResult,
      SemanticsValidationResult.none,
    );
    expect(required, findsNothing);
    expectClean(tester);
    semantics.dispose();
  });

  testWidgets('간편 로그인: the deemed-consent sentence and its link show '
      'signed out (sign-in and sign-up step 1)', (tester) async {
    final launched = recordLaunches();
    await pumpWp9(tester, const AccountEntry());
    await settle(tester);
    expect(find.text('간편 로그인'), findsOneWidget);
    expect(find.text(socialSentence), findsOneWidget);
    await tapIn(tester, socialLink);
    await settle(tester);
    expect(launched, [privacyUrl]);
    await openSignup(tester);
    expect(find.text(socialSentence), findsOneWidget);
    expect(socialLink, findsOneWidget);
    // No social block (so no sentence) in the code and reset steps.
    await tapIn(tester, find.byKey(const ValueKey('mode-reset')));
    await settle(tester);
    expect(find.byType(SocialAuthBlock), findsNothing);
    expect(find.text(socialSentence), findsNothing);
    expectClean(tester);
  });

  testWidgets('로그인 수단 연결 (signed in) has no deemed-consent sentence', (
    tester,
  ) async {
    await pumpWp9(
      tester,
      const AccountEntry(),
      auth: FakeAuth(user: 'member-1'),
    );
    await settle(tester, 20);
    expect(find.text('로그인 수단 연결'), findsOneWidget);
    expect(find.byType(SocialAuthBlock), findsOneWidget);
    expect(find.text(socialSentence), findsNothing);
    expect(socialLink, findsNothing);
    expect(find.text('개인정보처리방침'), findsNothing);
    expectClean(tester);
  });

  for (final theme in ThemeChoice.values) {
    testWidgets('sign-up step 1 with the box fits at 360 px (${theme.name}); '
        'box row and link are at least 44 px tall', (tester) async {
      await pumpWp9(tester, const AccountEntry(), theme: theme);
      await settle(tester);
      await openSignup(tester);
      expectClean(tester);
      expect(tester.getSize(agree).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(agreeLink).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(socialLink).height, greaterThanOrEqualTo(44));
      // Sentences wrap inside the card instead of overflowing.
      final card = tester.getSize(find.byType(PrivacyConsentCheck)).width;
      expect(tester.getSize(find.text(sentence)).width, lessThan(card));
      expect(
        tester.getSize(find.text(socialSentence)).width,
        lessThanOrEqualTo(card),
      );
      await tapIn(tester, agree);
      await tester.pump();
      expectClean(tester);
    });
  }
}
