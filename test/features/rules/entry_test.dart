// RulesEntry inside the real app shell: routing, address rewriting
// (deep-link keys removed, legacy scope → city, tab changes) and the
// place-sheet helpers exported for WP4.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/features/rules/engine/data.dart';
import 'package:jeju_tour_flutter/features/rules/entry.dart';
import 'package:jeju_tour_flutter/features/rules/ui/rules_page.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';

import '../../app/app_harness.dart';

Uri location(WidgetTester tester) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(RulesPage)),
  );
  return container.read(routerProvider).routerDelegate.currentConfiguration.uri;
}

void main() {
  // Parse the snapshot up front (the app parses it in an isolate).
  setUpAll(() {
    RulesData.instance;
    ShellState.introSeen = true;
  });

  testWidgets(
    'legacy ?scope=aewol opens the 제주시 report and rewrites the address',
    (tester) async {
      await pumpApp(
        tester,
        width: 360,
        location: '/rules?tab=report&scope=aewol',
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(RulesPage), findsOneWidget);
      expect(find.text('제주시 규제 현황'), findsOneWidget);
      expect(location(tester).queryParameters, {
        'tab': 'report',
        'scope': 'jeju-si',
      });
      expect(tester.takeException(), isNull);
      await unpumpApp(tester);
    },
  );

  testWidgets(
    'deep-link keys are read once and removed; tab changes replace the address',
    (tester) async {
      await pumpApp(
        tester,
        width: 1280,
        location:
            '/rules?place=fishing&zone=${Uri.encodeQueryComponent('섭이여')}',
        prefs: const {'oreum-welcome-hide-until': '9999-12-31'},
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('제한됨'), findsWidgets);
      expect(location(tester).queryParameters, isEmpty);
      final tab = find.descendant(
        of: find.byKey(const ValueKey('rules-tabs')),
        matching: find.text('규제 카드'),
      );
      await Scrollable.ensureVisible(tester.element(tab), alignment: .5);
      await tester.pump();
      await tester.tap(tab);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(location(tester).queryParameters, {'tab': 'cards'});
      // The page state survived the address change.
      expect(find.byKey(const ValueKey('rules-card-list')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unpumpApp(tester);
    },
  );

  test('placeRuleLinks(placeId) resolves remembered places', () {
    expect(placeRuleLinks('nope'), isEmpty);
    rememberPlacesForRules([
      const CoursePlace(
        id: 'p-saebyeol',
        name: '새별오름',
        lat: 33.366,
        lon: 126.357,
        cat: CourseCat.heal,
        zone: 'W',
        stay: 60,
      ),
    ]);
    expect(placeRuleLinks('p-saebyeol'), [
      'jeju-oreum-vehicle-cooking-camping-2026-140',
    ]);
  });
}
