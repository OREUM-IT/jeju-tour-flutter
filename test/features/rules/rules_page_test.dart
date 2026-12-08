// Widget tests for 규제 확인 — every tab at 360 and 1280 without overflow,
// the acceptance texts, deep links, the place-sheet block and the report
// scope segment in every screen language.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/features/rules/engine/place_links.dart';
import 'package:jeju_tour_flutter/features/rules/ui/place_rules_view.dart';
import 'package:jeju_tour_flutter/features/rules/ui/report_view.dart';
import 'package:jeju_tour_flutter/features/rules/ui/rules_page.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';

import 'harness.dart';

Future<void> scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(
    f,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f, warnIfMissed: false);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  for (final width in [360.0, 1280.0]) {
    group('${width.toInt()} px', () {
      testWidgets('방문 전 체크 — 우도 렌터카: acceptance verdict line', (tester) async {
        await pumpRules(
          tester,
          const RulesPage(query: RulesQuery(), updateAddress: false),
          width: width,
        );
        expect(find.text('규제 확인'), findsWidgets);
        expect(
          find.textContaining('시범 화면이에요. 규제 자료 14건 중 14건은'),
          findsOneWidget,
        );
        expect(find.text('가려는 곳을 고르면 그곳의 규제를 확인해요.'), findsOneWidget);
        await tap(tester, find.byKey(const ValueKey('choice-place-udo')));
        expect(find.text('이동수단을 고르면 판정이 나와요.'), findsOneWidget);
        await tap(tester, find.byKey(const ValueKey('choice-mode-rental_car')));
        // Defaults: combustion + outside; the visit date is today (after 2026-07-31).
        expect(find.text('제한됨'), findsWidgets);
        expect(find.text('규정대로라면'), findsWidgets);
        expect(find.text('(기간 밖이라 참고만)'), findsWidgets);
        expect(
          find.byKey(const ValueKey('reason-not_verified')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('reason-outside_validity')),
          findsOneWidget,
        );
        expect(find.text('근거'), findsOneWidget);
        expect(find.text('위반하면'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('방문 전 체크 — 오름 deep link gives two results', (tester) async {
        await pumpRules(
          tester,
          const RulesPage(
            query: RulesQuery(tab: '', place: 'oreum', oreum: '새별오름'),
            updateAddress: false,
          ),
          width: width,
        );
        await tap(
          tester,
          find.byKey(const ValueKey('choice-oreum-act-vehicle')),
        );
        expect(find.byKey(const ValueKey('rules-result')), findsOneWidget);
        expect(find.byKey(const ValueKey('rules-result-2')), findsOneWidget);
        expect(find.byKey(const ValueKey('rules-summary')), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      });

      testWidgets('방문 전 체크 — 해루질 shows the repeal and the related card', (
        tester,
      ) async {
        await pumpRules(
          tester,
          const RulesPage(query: RulesQuery(), updateAddress: false),
          width: width,
        );
        await tap(tester, find.byKey(const ValueKey('choice-place-harvest')));
        expect(find.textContaining('함께 볼 규제'), findsOneWidget);
        expect(find.byKey(const ValueKey('reason-repealed')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('기획 점검 — 절대보전지역 · 상대보전지역 · 렌터카', (tester) async {
        await pumpRules(
          tester,
          const RulesPage(query: RulesQuery(tab: 'plan'), updateAddress: false),
          width: width,
        );
        expect(find.text('기획 유형을 고르면 판정이 나와요.'), findsOneWidget);
        await tap(
          tester,
          find.byKey(const ValueKey('choice-activity-beach_kiosk')),
        );
        expect(find.byKey(const ValueKey('rules-premise')), findsOneWidget);
        expect(find.text('허가 절차'), findsOneWidget);
        await tap(tester, find.byKey(const ValueKey('choice-topic-rental')));
        await tap(
          tester,
          find.byKey(const ValueKey('choice-rental-action-new')),
        );
        expect(find.textContaining('28,499'), findsWidgets);
        await tap(tester, find.byKey(const ValueKey('choice-topic-relative')));
        await tap(
          tester,
          find.byKey(const ValueKey('choice-relative-activity-museum')),
        );
        expect(find.byKey(const ValueKey('rules-premise')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('지역 보고서 — 우도 · 제주시 · 제주 전역 with the map and diagnosis', (
        tester,
      ) async {
        await pumpRules(
          tester,
          const RulesPage(
            query: RulesQuery(tab: 'report'),
            updateAddress: false,
          ),
          width: width,
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('우도 지역 진단 보고서'), findsOneWidget);
        expect(find.byKey(const ValueKey('rules-region-map')), findsOneWidget);
        expect(find.byKey(const ValueKey('region-udo')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('rules-ot-region-udo')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('rules-idea-kickboard-rental')),
          findsOneWidget,
        );
        expect(find.text('권하지 않음'), findsOneWidget);
        // Audience → business, then scope → 제주시 (city report + overview table).
        await tap(tester, find.text('관광 사업자·창업팀'));
        expect(find.text('우도 에코투어리즘 기획 점검표'), findsOneWidget);
        await tap(tester, find.text('제주시').first);
        expect(find.textContaining('규제 현황'), findsWidgets);
        expect(find.byKey(const ValueKey('rules-ot-overview')), findsOneWidget);
        await tap(tester, find.text('제주 전역').first);
        expect(find.text('제주 전역 규제 현황 요약'), findsOneWidget);
        // Map layer → 규제 장소.
        await tap(tester, find.text('규제 장소').first);
        expect(find.textContaining('지도에 넣지 않은 것'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('지역 보고서 — diagnosis error shows retry', (tester) async {
        await pumpRules(
          tester,
          const RulesPage(
            query: RulesQuery(tab: 'report', scope: 'aewol'),
            updateAddress: false,
          ),
          width: width,
          handler: rulesHandler(overtourismStatus: 503),
        );
        await tester.pump(const Duration(milliseconds: 100));
        // Legacy scope aewol → 제주시 report.
        expect(find.text('제주시 규제 현황'), findsOneWidget);
        expect(find.byKey(const ValueKey('rules-ot-error')), findsOneWidget);
        expect(find.text('다시 시도'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('에코투어리즘 — badges and the mandatory notice', (tester) async {
        await pumpRules(
          tester,
          const RulesPage(query: RulesQuery(tab: 'eco'), updateAddress: false),
          width: width,
        );
        expect(find.text('에코투어리즘 테마'), findsOneWidget);
        final badges = find.byKey(const ValueKey('eco-badge-notice'));
        expect(badges, findsWidgets);
        for (final e in tester.widgetList<Text>(badges)) {
          expect(e.data, '자체 확인 표시이며 정부 인증이 아니에요.');
        }
        // Every eco item card carries the notice (theme 9 + excluded 1).
        expect(badges, findsNWidgets(10));
        // The badge texts never say 인증/공인 except inside the notice.
        for (final key in tester.widgetList(
          find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('eco-badge-'),
          ),
        )) {
          final texts = find.descendant(
            of: find.byWidget(key),
            matching: find.byType(Text),
          );
          for (final t in tester.widgetList<Text>(texts)) {
            final s = t.data ?? t.textSpan?.toPlainText() ?? '';
            if (s == '자체 확인 표시이며 정부 인증이 아니에요.') continue;
            expect(RegExp('인증|공인').hasMatch(s), isFalse, reason: s);
          }
        }
        expect(find.byKey(const ValueKey('eco-disclaimer')), findsOneWidget);
        expect(find.byKey(const ValueKey('eco-stamps')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('eco-stamps-storage-device')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('규제 카드 — list, type filter, generic detail', (tester) async {
        await pumpRules(
          tester,
          const RulesPage(
            query: RulesQuery(tab: 'cards'),
            updateAddress: false,
          ),
          width: width,
        );
        expect(
          find.byKey(const ValueKey('card-udo-vehicle-restriction-2026-715')),
          findsOneWidget,
        );
        await tap(tester, find.byKey(const ValueKey('type-heritage')));
        expect(find.byKey(const ValueKey('rules-no-cards')), findsOneWidget);
        expect(find.byKey(const ValueKey('rules-gaps')), findsOneWidget);
        await tap(tester, find.byKey(const ValueKey('type-mobility')));
        await tap(
          tester,
          find.byKey(const ValueKey('card-udo-vehicle-restriction-2026-715')),
        );
        expect(find.byKey(const ValueKey('rules-card-detail')), findsOneWidget);
        expect(find.byKey(const ValueKey('block-restricted')), findsOneWidget);
        expect(find.byKey(const ValueKey('block-penalties')), findsOneWidget);
        await tap(tester, find.byKey(const ValueKey('rules-card-back')));
        expect(find.byKey(const ValueKey('rules-card-detail')), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('규제 카드 — deep link ?card= opens the detail', (tester) async {
        await pumpRules(
          tester,
          const RulesPage(
            query: RulesQuery(tab: 'cards', card: 'jeju-oreum-rest-year'),
            updateAddress: false,
          ),
          width: width,
        );
        expect(find.byKey(const ValueKey('rules-card-detail')), findsOneWidget);
        expect(find.byKey(const ValueKey('block-instances')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('결과의 카드 제목 → 규제 카드 탭', (tester) async {
        await pumpRules(
          tester,
          const RulesPage(
            query: RulesQuery(tab: '', place: 'fishing', zone: '섭이여'),
            updateAddress: false,
          ),
          width: width,
        );
        expect(find.text('제한됨'), findsWidgets);
        expect(tester.takeException(), isNull);
      });

      testWidgets('이 장소의 규제 block', (tester) async {
        RulesQuery? opened;
        final links = [
          ...placeRuleLinksFor(
            name: '우도등대',
            cat: 'sea',
            lat: 33.5073,
            lon: 126.9562,
          ),
          ...placeRuleLinksFor(
            name: '새별오름',
            cat: 'heal',
            lat: 33.36,
            lon: 126.36,
          ),
        ];
        await pumpRules(
          tester,
          SingleChildScrollView(
            child: PlaceRulesBlock(links: links, onOpen: (q) => opened = q),
          ),
          width: width,
        );
        expect(find.text('이 장소의 규제'), findsOneWidget);
        expect(find.text('방문 전 체크'), findsNWidgets(2));
        await tap(tester, find.text('방문 전 체크').last);
        expect(opened?.place, 'oreum');
        expect(opened?.oreum, '새별오름');
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('empty links draw nothing', (tester) async {
    await pumpRules(tester, const PlaceRulesBlock(links: []));
    expect(find.byKey(const ValueKey('place-rules')), findsNothing);
  });

  testWidgets(
    'openRule from a report idea switches to 방문 전 체크 with that input',
    (tester) async {
      await pumpRules(
        tester,
        const RulesPage(query: RulesQuery(tab: 'report'), updateAddress: false),
        width: 1280,
      );
      await tester.pump(const Duration(milliseconds: 100));
      final idea = find.byKey(const ValueKey('rules-idea-low-carbon-pass'));
      await tester.ensureVisible(idea);
      await tap(
        tester,
        find.descendant(of: idea, matching: find.text('판정 자세히 보기')),
      );
      expect(find.byKey(const ValueKey('rules-tab-check')), findsOneWidget);
      // Electric rental car from outside: 해당 없음 by the letter.
      expect(find.text('해당 없음'), findsWidgets);
    },
  );

  group('acceptance: report scope segment fits at 360 px in every locale', () {
    setUpAll(loadPretendard);
    for (final locale in AppLocale.values) {
      testWidgets(locale.code, (tester) async {
        await pumpRules(
          tester,
          SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ReportView(
              scope: 'udo',
              onScope: (_) {},
              audience: 'policy',
              onAudience: (_) {},
              today: '2026-11-25',
              onOpenRule: (_) {},
            ),
          ),
          width: 360,
          locale: locale,
        );
        expect(tester.takeException(), isNull);
        final seg = find.byKey(const ValueKey('rules-report-scope'));
        expect(seg, findsOneWidget);
        // The engine's own lookup — the Spanish and Vietnamese dictionaries
        // are partial, so a label they lack is drawn from the English one.
        final labels = [
          for (final k in ['우도', '제주시', '서귀포시', '제주 전역']) tr(locale, k),
        ];
        final tops = <double>{};
        for (final label in labels) {
          final text = find.descendant(of: seg, matching: find.text(label));
          expect(text, findsOneWidget, reason: '${locale.code}: $label');
          final para = tester.renderObject<RenderParagraph>(text);
          final rect = tester.getRect(
            find
                .ancestor(of: text, matching: find.byType(AnimatedContainer))
                .first,
          );
          tops.add(rect.top.roundToDouble());
          expect(
            rect.right <= 360,
            isTrue,
            reason: '${locale.code}: $label right ${rect.right}',
          );
          // Words never break inside: the widest word fits the cell.
          if (!locale.noSpaces) {
            for (final word in label.split(' ')) {
              final tp = TextPainter(
                text: TextSpan(text: word, style: para.text.style),
                textDirection: TextDirection.ltr,
              )..layout();
              expect(
                tp.width <= rect.width - 8 + .5,
                isTrue,
                reason:
                    '${locale.code}: "$word" ${tp.width} > ${rect.width - 8}',
              );
            }
          }
          expect(para.size.height <= rect.height, isTrue);
        }
        expect(tops.length, 1, reason: '${locale.code}: one row');
      });
    }
  });
}
