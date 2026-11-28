// RulesEntry inside the real app shell: routing, address rewriting
// (deep-link keys removed, legacy scope → city, tab changes) and the
// place-sheet helpers exported for WP4.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/features/rules/engine/data.dart';
import 'package:jeju_tour_flutter/features/rules/engine/report.dart';
import 'package:jeju_tour_flutter/features/rules/entry.dart';
import 'package:jeju_tour_flutter/features/rules/ui/rules_page.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';

import '../../app/app_harness.dart';
import 'harness.dart';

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

  group('address on open (RulesPage.tsx:68-81)', () {
    RulesQuery? rewrite(RulesQuery q) => rulesOpenRewrite(
      q,
      tab: RulesTab.parse(q.tab),
      scope: scopeOf(q.scope) ?? 'udo',
    );
    test('?tab=report&scope=udo is kept (v === scope)', () {
      expect(rewrite(const RulesQuery(tab: 'report', scope: 'udo')), isNull);
      expect(
        rewrite(const RulesQuery(tab: 'report', scope: 'seogwipo-si')),
        isNull,
      );
    });
    test('a legacy or unknown scope on the report tab is rewritten', () {
      final r = rewrite(
        const RulesQuery(tab: 'report', scope: 'aewol', anchor: 'x'),
      )!;
      expect((r.tab, r.scope, r.anchor), ('report', 'jeju-si', 'x'));
      final u = rewrite(const RulesQuery(tab: 'report', scope: 'nowhere'))!;
      expect(u.scope, isNull, reason: '우도(기본값)는 적지 않는다');
    });
    test('a scope on another tab is left alone at open', () {
      expect(rewrite(const RulesQuery(tab: 'cards', scope: 'jeju-si')), isNull);
      expect(rewrite(const RulesQuery(scope: 'aewol')), isNull);
    });
    test('deep keys are removed, scope and hash stay', () {
      final r = rewrite(
        const RulesQuery(
          tab: 'eco',
          scope: 'aewol',
          card: 'x',
          anchor: 'eco-stamps',
        ),
      )!;
      expect(
        (r.tab, r.scope, r.card, r.anchor),
        ('eco', 'aewol', null, 'eco-stamps'),
      );
    });
  });

  testWidgets('a tab change keeps the #eco-stamps hash', (tester) async {
    await pumpApp(
      tester,
      width: 1280,
      location: '/rules?tab=cards#eco-stamps',
      prefs: const {'oreum-welcome-hide-until': '9999-12-31'},
    );
    await tester.pump(const Duration(milliseconds: 200));
    final tab = find.descendant(
      of: find.byKey(const ValueKey('rules-tabs')),
      matching: find.text('기획 점검'),
    );
    await Scrollable.ensureVisible(tester.element(tab), alignment: .5);
    await tester.pump();
    await tester.tap(tab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(location(tester).queryParameters, {'tab': 'plan'});
    expect(location(tester).fragment, 'eco-stamps');
    expect(tester.takeException(), isNull);
    await unpumpApp(tester);
  });

  testWidgets(
    'placeRuleLinks(placeId) reads the catalogue bound by the rules widgets',
    (tester) async {
      const place = {
        'id': 'catalogue-jeoji',
        'name': '저지오름',
        'lat': 33.3483,
        'lon': 126.3015,
        'cat': 'heal',
        'zone': 'W',
        'stay': 60,
      };
      // Before any rules widget has bound the catalogue the id is a miss.
      expect(placeRuleLinks('catalogue-jeoji'), isEmpty);
      await pumpRules(
        tester,
        const PlaceRulesEntry(placeId: 'catalogue-jeoji'),
        handler: (request) async {
          if (request.url.path.endsWith('/course/places')) {
            return okJson({
              'places': [place],
            });
          }
          return okJson({});
        },
      );
      // /course/places is parsed in a background isolate — let it finish.
      for (
        var i = 0;
        i < 20 && placeRuleLinks('catalogue-jeoji').isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      expect(placeRuleLinks('catalogue-jeoji'), [
        'jeju-oreum-vehicle-cooking-camping-2026-140',
      ]);
      expect(placeRuleLinks('not-in-catalogue'), isEmpty);
      await tester.pump();
      await tester.pump();
      expect(find.text('이 장소의 규제'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
