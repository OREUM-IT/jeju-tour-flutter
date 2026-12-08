import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/intro_splash.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/core/kst.dart';

import 'app_harness.dart';

void main() {
  setUp(ShellState.resetForTest);

  test('stage copy and KST date', () {
    expect(introStageAt(0), '여행 가방을 챙기고 있어요');
    expect(introStageAt(.5), '구름 위에서 한라산 날씨를 확인하고 있어요');
    expect(introStageAt(1), '제주에 도착했어요. 여행을 시작해요!');
    // 2026-11-25 20:00 UTC is already 11.26 in Jeju.
    expect(introDate(DateTime.utc(2026, 11, 25, 20)), '11.26');
  });

  testWidgets('intro shows once per process, then the welcome modal', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.pump();
    expect(find.byType(IntroSplash), findsOneWidget);
    expect(find.text('BOARDING PASS'), findsOneWidget);
    expect(find.text('Seat No.'), findsOneWidget);
    expect(find.text('오름잇 이용 안내'), findsNothing);

    // 3 s (INTRO_MS) + 300 ms fade: still there just before, gone after.
    expect(introDuration, const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 2900));
    expect(find.byType(IntroSplash), findsOneWidget);
    expect(find.text('오름잇 이용 안내'), findsNothing);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(IntroSplash), findsNothing);
    expect(find.text('오름잇 이용 안내'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 오늘 하루 안 보기 stores today's KST date.
    await tester.ensureVisible(find.text('오늘 하루 안 보기'));
    await tester.tap(find.text('오늘 하루 안 보기'));
    await tester.pumpAndSettle();
    expect(find.text('오름잇 이용 안내'), findsNothing);
    await unpumpApp(tester);

    // Same process: a new app tree does not show the intro again.
    ShellState.welcomeHandled = false;
    await pumpApp(tester, prefs: {ShellState.welcomeHideKey: Kst.today()});
    await tester.pumpAndSettle();
    expect(find.byType(IntroSplash), findsNothing);
    // Hidden for today.
    expect(find.text('오름잇 이용 안내'), findsNothing);
    await unpumpApp(tester);
  });

  testWidgets('건너뛰기 closes the intro; REPLAY shows it again', (tester) async {
    ShellState.welcomeHandled = true;
    await pumpApp(tester, width: 1280);
    await tester.pump();
    await tester.tap(find.text('건너뛰기'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(IntroSplash), findsNothing);

    await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('REPLAY'));
    await tester.pump();
    expect(find.byType(IntroSplash), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(IntroSplash), findsNothing);
    await unpumpApp(tester);
  });

  testWidgets('a deep link skips the intro and the welcome modal', (
    tester,
  ) async {
    ShellState.resetForTest(deep: true);
    await pumpApp(tester, location: '/?community');
    await tester.pumpAndSettle();
    expect(find.byType(IntroSplash), findsNothing);
    expect(find.text('오름잇 이용 안내'), findsNothing);
    expect(find.text('커뮤니티'), findsWidgets);
    await unpumpApp(tester);
  });
}
