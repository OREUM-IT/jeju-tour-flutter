// 화면 하단의 개인정보처리방침 링크 (App.tsx footer, web commit 259583e): next
// to 데이터 출처 · 규제 확인 and before REPLAY, opening
// https://www.oreumit.com/privacy in the external browser.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/footer.dart';
import 'package:jeju_tour_flutter/app/header.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';

import '../features/account/launch_recorder.dart';
import 'app_harness.dart';
import 'shell_test.dart' show scrollToFooter;

Finder inFooter(String text) =>
    find.descendant(of: find.byType(AppFooter), matching: find.text(text));

void main() {
  setUp(() {
    ShellState.resetForTest();
    ShellState.introSeen = true;
    ShellState.welcomeHandled = true;
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('the footer has the 개인정보처리방침 link at $width px and it '
        'opens the policy outside the app', (tester) async {
      final launched = recordLaunches();
      final semantics = tester.ensureSemantics();
      await pumpApp(tester, width: width);
      await tester.pumpAndSettle();
      await scrollToFooter(tester);
      expect(inFooter('데이터 출처'), findsOneWidget);
      expect(inFooter('규제 확인'), findsOneWidget);
      expect(inFooter('개인정보처리방침'), findsOneWidget);
      expect(inFooter('REPLAY'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // After the two screen links, before REPLAY; a 44 px target.
      final rules = tester.getRect(inFooter('규제 확인'));
      final privacy = tester.getRect(inFooter('개인정보처리방침'));
      final replay = tester.getRect(inFooter('REPLAY'));
      bool before(Rect a, Rect b) =>
          a.center.dy < b.top || (a.center.dy < b.bottom && a.left < b.left);
      expect(before(rules, privacy), isTrue);
      expect(before(privacy, replay), isTrue);
      final link = tester.getSemantics(inFooter('개인정보처리방침'));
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
      expect(link.rect.height, greaterThanOrEqualTo(44));

      await tester.tap(inFooter('개인정보처리방침'));
      await tester.pumpAndSettle();
      expect(launched, ['https://www.oreumit.com/privacy']);
      // Still on the same screen: the policy is not an app route.
      expect(find.byType(AppHeader), findsOneWidget);
      expect(find.text('링크를 열지 못했어요.'), findsNothing);
      expect(tester.takeException(), isNull);
      semantics.dispose();
      await unpumpApp(tester);
    });
  }
}
