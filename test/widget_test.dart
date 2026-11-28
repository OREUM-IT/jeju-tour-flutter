import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';

import 'app/app_harness.dart';

void main() {
  setUp(() {
    ShellState.resetForTest();
    ShellState.introSeen = true;
    ShellState.welcomeHandled = true;
  });

  // The 등반 플래너 deep link (/theme/hike/plan) and the guide over it.
  for (final width in [360.0, 1280.0]) {
    testWidgets('Planner loads without overflow at width $width', (
      tester,
    ) async {
      await pumpApp(tester, width: width, location: '/theme/hike/plan');
      await tester.pumpAndSettle();
      expect(find.text('오름잇'), findsWidgets);
      expect(find.text('일정 조회'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('설명'));
      await tester.pumpAndSettle();
      expect(find.text('이용안내'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('닫기').first);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      await unpumpApp(tester);
    });
  }
}
