// Port of the web's scripts/test-rules.ts (client/features/rules) — rule
// engines, citations, eco badges/stamps, coverage, reports, regions and the
// region map. Expected values come from the web test vectors.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/rules/data/jeju_coast.g.dart';
import 'package:jeju_tour_flutter/features/rules/engine/business_rules.dart';
import 'package:jeju_tour_flutter/features/rules/engine/conservation_plan.dart';
import 'package:jeju_tour_flutter/features/rules/engine/data.dart';
import 'package:jeju_tour_flutter/features/rules/engine/eco.dart';
import 'package:jeju_tour_flutter/features/rules/engine/eco_stamps.dart';
import 'package:jeju_tour_flutter/features/rules/engine/json.dart';
import 'package:jeju_tour_flutter/features/rules/engine/place_links.dart';
import 'package:jeju_tour_flutter/features/rules/engine/place_rules.dart';
import 'package:jeju_tour_flutter/features/rules/engine/region_map.dart';
import 'package:jeju_tour_flutter/features/rules/engine/regions.dart';
import 'package:jeju_tour_flutter/features/rules/engine/report.dart';
import 'package:jeju_tour_flutter/features/rules/engine/udo_visit.dart';
import 'package:jeju_tour_flutter/features/rules/engine/verdict.dart';
import 'package:jeju_tour_flutter/features/rules/engine/wide.dart';
import 'package:jeju_tour_flutter/i18n/msg.dart';

const today = '2026-11-23';
const base = VisitInput(date: '2026-06-15');
CheckResult visit(VisitInput Function(VisitInput b) over) =>
    checkVisit(over(base), today);
CheckResult plan([PlanInput input = const PlanInput()]) =>
    checkPlan(input, today);

List<String> collectQuotes(Object? node, [List<String>? out]) {
  final o = out ?? <String>[];
  if (node is List) {
    for (final v in node) {
      collectQuotes(v, o);
    }
  } else if (node is Map) {
    node.forEach((k, v) {
      if (k == 'quote' && v is String) {
        o.add(v);
      } else {
        collectQuotes(v, o);
      }
    });
  }
  return o;
}

final quotesOf = {
  for (final c in rulesData.cards) c.cardId: collectQuotes(c.raw).toSet(),
};

RCard verified(String id, [Json over = const {}]) => RCard(
  (jsonDecode(jsonEncode(rulesData.requireCard(id).raw)) as Map)
      .cast<String, dynamic>(),
).copyWith({'evidence_grade': 'verified', ...over});

List<String> codes(CheckResult r) => [
  for (final x in r.finalVerdict.reasons) x.code.id,
];

void checkResult(CheckResult r, String where) {
  for (final c in r.citations) {
    if (c.quote != null) {
      expect(
        quotesOf[c.cardId]!.contains(c.quote),
        isTrue,
        reason: '$where: ${c.quote}',
      );
    }
  }
  final cited = {for (final c in r.citations) c.itemId};
  for (final item in r.preliminary.items) {
    expect(cited.contains(item), isTrue, reason: '$where: $item 인용 없음');
  }
  final card = rulesData.requireCard(r.card.cardId);
  for (final q in r.openQuestions) {
    expect(card.openQuestions.contains(q), isTrue, reason: where);
  }
  for (final p in r.penalties) {
    if (p.quote != null) {
      expect(quotesOf[r.card.cardId]!.contains(p.quote), isTrue, reason: where);
    }
  }
}

void main() {
  group('우도 차량 운행제한 — docs/05 6절 예시 표', () {
    final rows =
        <(String, VisitInput Function(VisitInput), String, List<String>)>[
          ('휘발유 렌터카', (b) => b, V.conflict, ['R1-다']),
          (
            '전기 렌터카',
            (b) => b.copyWith(fuel: 'electric'),
            V.notRestricted,
            ['R1-다 단서'],
          ),
          ('우도 숙박', (b) => b.copyWith(stay: true), V.allowed, ['R1-다', 'P3']),
          (
            '6세 아동 동반',
            (b) => b.copyWith(companions: ['child7']),
            V.allowed,
            ['R1-다', 'P1'],
          ),
          (
            '전동킥보드',
            (b) => b.copyWith(mode: 'udo_rental', rental: 'pm'),
            V.conflict,
            ['R2-나'],
          ),
          (
            '15인승 전세버스',
            (b) => b.copyWith(mode: 'charter_bus', seats: 15),
            V.check,
            ['R1-다', 'R1-다 단서'],
          ),
          (
            '자가용',
            (b) => b.copyWith(mode: 'own_car'),
            V.notRestricted,
            <String>[],
          ),
        ];
    for (final (label, over, value, items) in rows) {
      test('$label → $value', () {
        final r = visit(over);
        expect(r.preliminary.value, value);
        expect(r.preliminary.items, items);
        expect(r.finalVerdict.value, V.check);
        expect(codes(r), contains('not_verified'));
      });
    }
    test('2026-11-22 방문은 공고 기간 밖 — 이유와 N07 연장 소식', () {
      for (final (_, over, _, _) in rows) {
        final r = checkVisit(over(base).copyWith(date: '2026-11-22'), today);
        final reason = r.finalVerdict.reasons.firstWhere(
          (x) => x.code == ReasonCode.outsideValidity,
        );
        expect(reason.detail!.original.contains('2029-07-31'), isTrue);
        expect(r.preliminary.referenceOnly, isTrue);
        expect(r.openQuestions.any((q) => q.contains('2026-08-01')), isTrue);
      }
    });
    test('acceptance: 2026-11-25 rental_car+combustion+outside', () {
      final r = checkVisit(const VisitInput(date: '2026-11-25'), '2026-11-25');
      expect(r.preliminary.value, V.conflict);
      expect(r.finalVerdict.value, V.check);
      expect(codes(r), ['not_verified', 'outside_validity']);
      expect(r.preliminary.referenceOnly, isTrue);
    });
    test('경계: 16인승 제외, 17인승 이상 저촉, 16 미만 확인 필요', () {
      expect(
        visit(
          (b) => b.copyWith(mode: 'charter_bus', seats: 16),
        ).preliminary.value,
        V.notRestricted,
      );
      expect(
        visit(
          (b) => b.copyWith(mode: 'charter_bus', seats: 45),
        ).preliminary.value,
        V.conflict,
      );
      expect(
        visit(
          (b) => b.copyWith(mode: 'charter_bus', seats: 12),
        ).preliminary.value,
        V.check,
      );
    });
    test('하이브리드 · 수소 · 우도면 업체', () {
      expect(
        visit((b) => b.copyWith(fuel: 'hybrid')).preliminary.value,
        V.conflict,
      );
      expect(
        visit((b) => b.copyWith(fuel: 'hydrogen')).preliminary.value,
        V.notRestricted,
      );
      expect(visit((b) => b.copyWith(operator: 'udo')).preliminary.items, [
        'R1-가',
        'R1-나',
      ]);
      expect(
        visit(
          (b) => b.copyWith(operator: 'unknown', stay: true),
        ).preliminary.value,
        V.allowed,
      );
    });
    test('우도 안 대여 이동수단', () {
      String v(String r) => visit(
        (b) => b.copyWith(mode: 'udo_rental', rental: r),
      ).preliminary.value;
      expect(
        [
          v('bicycle'),
          v('e_bicycle'),
          v('pm'),
          v('moped'),
          v('e_motorcycle'),
          v('motorcycle'),
        ],
        [
          V.notRestricted,
          V.check,
          V.conflict,
          V.conflict,
          V.notRestricted,
          V.check,
        ],
      );
    });
    test('저촉에는 벌칙·대안, 반입 허용에는 증빙', () {
      final banned = visit((b) => b);
      expect(banned.penalties.map((p) => p.id), ['X1', 'X2']);
      expect(banned.penalties.first.amount, 100000);
      expect(banned.alternatives.map((a) => a.itemId), ['R1-다 단서', 'P3', 'P1']);
      expect(visit((b) => b.copyWith(stay: true)).proof?.quote, isNotNull);
    });
    test('입력 검사', () {
      expect(visitInputIssues(mode: '').map((m) => m.key), ['이동수단을 고르세요.']);
      expect(visitInputIssues(mode: 'charter_bus', seats: 0).length, 1);
      expect(visitInputIssues(mode: 'charter_bus', seats: 1.5).length, 1);
      expect(visitInputIssues(mode: 'charter_bus', seats: 45), isEmpty);
      expect(
        visitInputIssues(mode: 'udo_rental').single.key,
        '우도에서 빌릴 이동수단을 고르세요.',
      );
    });
  });

  group('절대보전지역 기획 점검', () {
    final rows = <(String, String, List<String>, String)>[
      ('trail', V.permit, ['E1'], 'public'),
      ('monitoring', V.permit, ['E3'], 'private'),
      ('deck', V.check, ['E1', '조례 제6조제11호', '조례 제6조제18호'], 'private'),
      ('park_lodging', V.notPermittable, ['조례 제6조제7호'], 'private'),
      ('beach_kiosk', V.permit, ['조례 제6조제27호'], 'private'),
      ('coastal_building', V.notPermittable, ['조례 제6조제33호'], 'private'),
      ('guided_program', V.check, ['R1'], 'private'),
    ];
    for (final (activity, value, items, actor) in rows) {
      test('$activity → $value', () {
        final r = plan(PlanInput(activity: activity, actor: actor));
        expect(r.preliminary.value, value);
        expect(r.preliminary.items, items);
        expect(r.premise?.key, '그 위치가 절대보전지역 안이라면');
        expect(codes(r), contains('area_unresolved'));
      });
    }
    test('구역 밖이면 절차·벌칙 없음', () {
      final r = plan(
        const PlanInput(activity: 'park_lodging', location: 'outside'),
      );
      expect(r.preliminary.value, V.notRestricted);
      expect(r.procedure, isNull);
      expect(r.penalties, isEmpty);
    });
    test('허가 대상에는 신청·처리(5일)·불허가 절차', () {
      final r = plan(
        const PlanInput(activity: 'beach_kiosk', location: 'inside'),
      );
      expect(r.procedure!.steps.map((s) => s.label.key), ['신청', '처리', '불허가']);
      expect(r.procedure!.steps[1].summary.contains('5일'), isTrue);
      expect(
        r.related.any((x) => x.cardId == 'jeju-relative-conservation-area'),
        isTrue,
      );
      expect(r.openQuestions.any((q) => q.contains('필지')), isTrue);
    });
  });

  group('최종 판정 규칙 — 카드가 검수되면 풀린다', () {
    test('운행제한', () {
      final card = verified(udoVehicleCardId);
      expect(checkVisit(base, today, card).finalVerdict.value, V.conflict);
      expect(
        checkVisit(base.copyWith(stay: true), today, card).finalVerdict.value,
        V.allowed,
      );
      expect(
        checkVisit(base.copyWith(date: today), today, card).finalVerdict.value,
        V.check,
      );
    });
    test('절대보전지역', () {
      final card = verified(conservationCardId);
      expect(
        checkPlan(
          const PlanInput(activity: 'monitoring', location: 'inside'),
          today,
          card,
        ).finalVerdict.value,
        V.permit,
      );
      expect(
        checkPlan(
          const PlanInput(activity: 'monitoring'),
          today,
          card,
        ).finalVerdict.value,
        V.check,
      );
    });
    test('기간 없는 카드의 시행 상태가 in_force 가 아니면', () {
      final card = verified(conservationCardId, {
        'enforcement_status': 'discussed',
      });
      expect(
        finalVerdict(
          card,
          V.permit,
          const FinalContext(areaResolved: true),
        ).reasons.map((r) => r.code.id),
        ['status_unconfirmed'],
      );
    });
  });

  group('인용 — 화면의 인용문은 카드에 글자 그대로 있다', () {
    test('방문 전 체크의 모든 입력 조합', () {
      var n = 0;
      for (final mode in visitModes) {
        for (final fuel in fuels) {
          for (final op in operators) {
            for (final seats in [12, 16, 45]) {
              for (final rental in udoRentals) {
                for (final comp in [
                  <String>[],
                  ['age65'],
                  [for (final c in companions) c.value],
                ]) {
                  for (final flags in [0, 7]) {
                    final input = VisitInput(
                      date: base.date,
                      mode: mode.value,
                      fuel: fuel.value,
                      operator: op.value,
                      seats: seats,
                      rental: rental.value,
                      companions: comp,
                      stay: flags & 1 != 0,
                      longTerm: flags & 2 != 0,
                      approval: flags & 4 != 0,
                    );
                    checkResult(
                      checkVisit(input, today),
                      '${mode.value}/${fuel.value}',
                    );
                    n++;
                  }
                }
              }
            }
          }
        }
      }
      expect(n, greaterThan(3000));
    });
    test('기획 점검의 모든 입력 조합', () {
      for (final a in activities) {
        for (final actor in actors) {
          for (final l in locations) {
            checkResult(
              checkPlan(
                PlanInput(
                  activity: a.value,
                  actor: actor.value,
                  location: l.value,
                ),
                today,
              ),
              '${a.value}/${actor.value}/${l.value}',
            );
          }
        }
      }
    });
    test('보고서 3종', () {
      for (final a in audiences) {
        final report = buildReport(a.value, today);
        for (final c in report.citations) {
          if (c.quote != null) {
            expect(quotesOf[c.cardId]!.contains(c.quote), isTrue);
          }
        }
        for (final s in report.sections) {
          for (final st in s.statements) {
            if (st.kind == StatementKind.fact) {
              expect(
                st.basis.length + st.sourceRefs.length,
                greaterThan(0),
                reason: st.text.key,
              );
            }
            if (st.kind == StatementKind.meta) {
              expect(
                st.basis.length + st.sourceRefs.length,
                0,
                reason: st.text.key,
              );
            }
          }
          for (final idea in s.ideas) {
            checkResult(idea.check, '${a.value}/${idea.id}');
          }
        }
        final metas = [
          for (final s in report.sections)
            for (final st in s.statements)
              if (st.kind == StatementKind.meta) (s.id, st.text.key),
        ];
        expect(metas.length, 2, reason: a.value);
        expect(metas.every((m) => m.$1 == 'evidence'), isTrue);
      }
    });
    test('보도만 있는 연장 소식은 확인 필요', () {
      final all = [
        for (final s in buildReport('policy', today).sections) ...s.statements,
      ];
      final n07 = all.firstWhere((s) => s.sourceRefs.contains('N07'));
      expect(n07.kind, StatementKind.unknown);
      expect(n07.text.vars?['reported'], '2029-07-31');
      expect(
        all.any(
          (s) =>
              s.text.key.contains('부하 지표') && s.text.key.contains('수치로 쓰지 않아요'),
        ),
        isTrue,
      );
    });
  });

  group('에코 스탬프', () {
    final theme = ecoTheme!;
    final badges = ecoBadges!;
    test('실천 스탬프는 traveler_badges 그대로, 모두 효과에 이어진다', () {
      final practices = practiceStamps();
      expect(practices.map((p) => p.id), [
        for (final b in jml(jm(badges['traveler_badges'])?['items'])) b['id'],
      ]);
      for (final p in practices) {
        expect(p.key, practiceKey(p.id));
        expect(p.cycle, isNotEmpty);
      }
      expect(
        practiceCycle.keys.toList()..sort(),
        practices.map((p) => p.id).toList()..sort(),
      );
      expect(cycle.length, 5);
    });
    test('참여 스탬프는 1단계 이상 · 확인됨/예비만', () {
      for (final date in ['2026-06-15', today]) {
        final offered = {for (final r in participationItems(date)) r.id};
        for (final r in ecoRows(date).rows) {
          final want =
              r.badge.level >= 1 &&
              (r.badge.state == EcoState.confirmed ||
                  r.badge.state == EcoState.provisional);
          expect(offered.contains(r.id), want, reason: '$date ${r.id}');
          expect(offersStamp(r.badge), want);
        }
        for (final item in jml(theme['excluded'])) {
          expect(offered.contains(item['id']), isFalse);
        }
      }
      expect(
        participationItems(
          '2026-06-15',
        ).any((r) => r.id == 'udo-one-night-stay'),
        isTrue,
      );
      expect(
        participationItems(today).any((r) => r.id == 'udo-one-night-stay'),
        isFalse,
      );
    });
    test('찍기 · 지우기 · 걸러내기 · 효과', () {
      var book = toggleStamp({}, practiceKey('T2'), today);
      expect(book, {'practice:T2': today});
      book = toggleStamp(book, practiceKey('T2'), '2026-12-01');
      expect(book, isEmpty);
      expect(
        sanitizeBook({
          'practice:T1': '2026-11-24',
          'item:udo-one-night-stay': '2026-11-24',
          'bad': '2026-11-24',
          'practice:T2': 'yesterday',
          'item:x': 3,
        }),
        {'practice:T1': '2026-11-24', 'item:udo-one-night-stay': '2026-11-24'},
      );
      for (final v in [null, <Object>[], 'x', 3]) {
        expect(sanitizeBook(v), isEmpty);
      }
      expect(parseBook('{broken'), isEmpty);
      final rows = ecoRows(today).rows;
      final practices = practiceStamps();
      expect(
        (litCycles(
          {practiceKey('T2'): today},
          practices,
          rows,
        ).map((c) => c.name).toList()..sort()),
        ['climate', 'lowcarbon'],
      );
      final stay = rows.firstWhere((r) => r.id == 'udo-one-night-stay');
      expect(offersStamp(stay.badge), isFalse);
      expect(
        litCycles({itemKey(stay.id): '2026-06-15'}, practices, rows),
        participationCycle(stay.badge).toSet(),
      );
    });
  });

  group('에코투어리즘 뱃지 — eco_badge.py 와 같은 결과', () {
    final theme = ecoTheme!;
    Json byId(String id) => [
      ...jml(theme['items']),
      ...jml(theme['excluded']),
    ].firstWhere((x) => x['id'] == id);
    (int, EcoState, String) row(String id, String date) {
      final b = ecoBadge(byId(id), date);
      return (
        b.level,
        b.state,
        ['C1', 'C2', 'C3', 'C4'].map((c) => b.criteria[c]! ? 'O' : 'X').join(),
      );
    }

    test('기준일 2026-11-23: 예비 3 · 보류 6', () {
      final expected = {
        'udo-low-carbon-pass': (2, EcoState.onHold, 'OOOX'),
        'udo-accessible-trip': (1, EcoState.onHold, 'OXOX'),
        'udo-one-night-stay': (1, EcoState.onHold, 'OXOO'),
        'udo-rhodolith-walk': (0, EcoState.onHold, 'XOOO'),
        'udo-coast-monitoring': (0, EcoState.onHold, 'XOOX'),
        'oreum-reopened-walk': (3, EcoState.provisional, 'OOOO'),
        'oreum-leave-no-trace': (2, EcoState.provisional, 'OOOX'),
        'hallasan-reserved-hike': (0, EcoState.onHold, 'XOOX'),
        'fishing-outside-control-zones': (1, EcoState.provisional, 'OXOX'),
      };
      expect(
        jml(theme['items']).map((i) => i['id']).toSet(),
        expected.keys.toSet(),
      );
      expected.forEach((id, want) => expect(row(id, today), want, reason: id));
      expect(ecoRows(today).counts, {
        EcoState.confirmed: 0,
        EcoState.provisional: 3,
        EcoState.onHold: 6,
        EcoState.notEligible: 0,
      });
    });
    test('우도 운행제한 기간 안(2026-06-15): 예비 6 · 보류 3', () {
      final c = ecoRows('2026-06-15').counts;
      expect([c[EcoState.provisional], c[EcoState.onHold]], [6, 3]);
      expect(row('udo-low-carbon-pass', '2026-06-15'), (
        2,
        EcoState.provisional,
        'OOOX',
      ));
      expect(
        ecoBadge(
          byId('udo-low-carbon-pass'),
          today,
        ).reasons.map((r) => (r.code, r.message.vars?['date'])),
        [('card_expired', '2026-07-31')],
      );
      expect(
        ecoBadge(
          byId('udo-low-carbon-pass'),
          '2026-01-01',
        ).reasons.map((r) => (r.code, r.message.vars?['date'])),
        [('card_not_started', '2026-03-19')],
      );
    });
    test('이유', () {
      List<String> cs(String id) =>
          ecoBadge(byId(id), today).reasons.map((r) => r.code).toList();
      expect(cs('udo-rhodolith-walk'), ['needs_check']);
      expect(cs('udo-coast-monitoring'), ['permit_unconfirmed']);
      expect(cs('hallasan-reserved-hike'), ['needs_check', 'card_unconfirmed']);
      expect(cs('oreum-reopened-walk'), ['not_verified']);
      expect(
        ecoBadge({
          ...byId('udo-coast-monitoring'),
          'permit_obtained': true,
        }, today).reasons.map((r) => r.code),
        ['not_verified'],
      );
    });
    test('제외 목록은 모두 저촉 · 대상 아님', () {
      for (final item in jml(theme['excluded'])) {
        final b = ecoBadge(item, today);
        expect(
          [b.level, b.state, b.reasons.map((r) => r.code).toList()],
          [
            0,
            EcoState.notEligible,
            ['conflict'],
          ],
        );
      }
    });
    test('카드가 모두 검수되고 기간 안이면 확인됨', () {
      final b = ecoBadge(
        byId('udo-low-carbon-pass'),
        '2026-06-15',
        (id) => verified(id),
      );
      expect([b.level, b.state, b.reasons.length], [2, EcoState.confirmed, 0]);
      expect(
        ecoBadge(
          byId('udo-low-carbon-pass'),
          today,
          (id) => verified(id),
        ).state,
        EcoState.onHold,
      );
    });
    test('이름 — 「인증」「공인」을 쓰지 않는다', () {
      for (final label in [
        ...ecoStateLabel.values,
        ...ecoLevelLabel.values,
        ...ecoCriterionName.values,
      ]) {
        expect(RegExp('인증|공인|품질').hasMatch(label), isFalse, reason: label);
      }
      for (final s in jml(ecoBadges!['states'])) {
        final st = EcoState.values.firstWhere((x) => x.id == s['state']);
        expect(ecoStateLabel[st]!.startsWith(s['label'] as String), isTrue);
      }
    });
    test('acceptance: RULE_LINKS parity — first regulation_checks verdict', () {
      expect(ecoRuleLinkIds.length, 6);
      for (final id in ecoRuleLinkIds) {
        final item = byId(id);
        final link = ecoRuleLink(id, '2026-06-15')!;
        final result = link.check(today);
        final first = jml(item['regulation_checks']).first;
        expect(result.card.cardId, first['card_id'], reason: id);
        expect(result.preliminary.value, first['verdict'], reason: id);
      }
      expect(ecoRuleLink('oreum-reopened-walk', today), isNull);
    });
  });

  group('제주 전역 틀', () {
    final cov = rulesData.coverage!;
    test('유형 9개 · 수집 대상 90건 · 카드 14건', () {
      expect(rulesData.placeTypes.length, 9);
      expect(
        [rulesData.sources.length, rulesData.jejuSources.length],
        [41, 49],
      );
      expect(rulesData.cards.length, 14);
      expect(jm(cov['totals']), {
        'types': 9,
        'cards': 14,
        'sources': 90,
        'sources_assigned': 66,
        'sources_unassigned': 24,
      });
      expect(jml(cov['types']).map((t) => jm(t['counts'])!['cards']), [
        1,
        2,
        2,
        4,
        1,
        0,
        1,
        3,
        2,
      ]);
    });
    test('아직 카드가 없는 규제', () {
      expect(
        [gapsOf('oreum').sources.length, gapsOf('oreum').candidates.length],
        [0, 1],
      );
      expect(
        [
          gapsOf('forest-wetland').sources.length,
          gapsOf('forest-wetland').candidates.length,
        ],
        [9, 1],
      );
      expect(
        [
          gapsOf('heritage').sources.length,
          gapsOf('heritage').candidates.length,
        ],
        [6, 2],
      );
      expect(
        gapsOf(
          'island',
        ).sources.where((s) => s['status'] == 'missing').map((s) => s['id']),
        ['N06', 'N07'],
      );
    });
    test('기간을 확인할 규제 — list_expiring 2026-11-23', () {
      expect(
        expiring(
          today,
        ).map((e) => [e.state.id, e.cardId, e.instance, e.validUntil]),
        [
          ['ended', 'udo-vehicle-restriction-2026-715', null, '2026-07-31'],
          ['ending_soon', 'jeju-oreum-rest-year', '도너리오름', '2026-12-31'],
          ['until_notice', 'hallasan-trail-reservation', null, null],
          ['until_notice', 'jeju-fishing-control-zones-2022-233', null, null],
          ['until_notice', 'jeju-oreum-rest-year', '백약이오름', null],
          [
            'until_notice',
            'jeju-oreum-vehicle-cooking-camping-2026-140',
            null,
            null,
          ],
        ],
      );
      expect(
        expiring('2026-06-15')
            .where((e) => e.state != ExpiryState.untilNotice)
            .map((e) => [e.state.id, e.cardId]),
        [
          ['ending_soon', 'udo-vehicle-restriction-2026-715'],
        ],
      );
      expect(cardExpiry(udoVehicleCardId, today)?.state, ExpiryState.ended);
      expect(
        cardExpiry('jeju-oreum-rest-year', today)?.state,
        ExpiryState.endingSoon,
      );
      expect(cardExpiry('jeju-fishing-control-zones-2022-233', today), isNull);
    });
    test('제주 전역 요약 보고서', () {
      final report = buildJejuReport(today);
      ReportSection by(String id) =>
          report.sections.firstWhere((s) => s.id == id);
      expect(by('coverage').tables.first.rows.length, 9);
      expect(by('cards').tables.first.rows.length, 14);
      expect(by('expiry').tables.first.rows.length, 6);
      expect(by('gaps').tables.length, 9);
      final all = [for (final s in report.sections) ...s.statements];
      expect(all.where((s) => s.kind == StatementKind.fact), isEmpty);
      final none = all.firstWhere((s) => s.text.key.startsWith('카드가 없는 유형'));
      expect(none.kind, StatementKind.unknown);
      expect((none.text.vars!['names'] as List).length, 1);
      for (final st in all) {
        expect(RegExp(r'(규제|제한)(이|가) 없어요').hasMatch(st.text.key), isFalse);
      }
    });
  });

  group('시 보고서', () {
    test('소재지 글자로 시를 정한다', () {
      expect(cityOfLocation('서귀포시 표선면 가시리 산 158-2번지 일대'), 'seogwipo-si');
      expect(cityOfLocation('제주시 도두1동'), 'jeju-si');
      expect(cityOfLocation('우도면 전역'), 'jeju-si');
      expect(cityOfLocation('차귀도~수월봉 사이'), 'jeju-si');
      expect(cityOfLocation('서귀포 가파도 서쪽'), 'seogwipo-si');
      expect(cityOfLocation('서귀포시 애월읍'), isNull);
      expect(cityOfLocation('우도와 마라도 사이'), isNull);
      for (final mixed in [
        '제주시 애월읍, 서귀포시 안덕면',
        '애월읍 · 안덕면',
        '성산 일출봉, 제주시 조천읍',
      ]) {
        expect(cityOfLocation(mixed), isNull, reason: mixed);
      }
      for (final c in cities) {
        for (final town in towns[c.value]!) {
          expect(cityOfLocation(town), c.value);
        }
      }
    });
    test('장소 수 — 시마다', () {
      expect(cityPlaceCounts(), {'jeju-si': 24, 'seogwipo-si': 23});
      expect(placeEntries().length, 48);
      final unplaced = placeEntries().where((e) => e.city == null);
      expect(unplaced.map((e) => e.card.cardId), [hallasanCardId]);
    });
    test('보고서 대상 · 예전 값', () {
      expect(reportScopes.map((s) => s.value), [
        'udo',
        'jeju-si',
        'seogwipo-si',
        'jeju',
      ]);
      expect(scopeOf('aewol'), 'jeju-si');
      expect(scopeOf('pyoseon'), 'seogwipo-si');
      expect(legacyScopeCity.length, 13);
      for (final v in ['nowhere', '', null, 'toString', '__proto__']) {
        expect(scopeOf(v), isNull);
      }
      expect(
        buildScopeReport('udo', 'traveler', today).title.key,
        '우도 방문 전 안내',
      );
    });
    for (final city in cities) {
      for (final date in ['2026-06-15', today, '2027-02-01']) {
        test('${city.name} ($date)', () {
          final report = buildRegionReport(city.value, date);
          expect(report.sections.map((s) => s.id), [
            'named',
            'jurisdiction',
            'zones',
            'evidence',
          ]);
          final named = report.sections.first;
          final here = placeEntries().where((e) => e.city == city.value);
          final active = here.where((e) => e.status != 'lifted').toList();
          expect(named.tables.first.rows.length, active.length);
          expect(named.tables.first.columns.map((c) => c.key), [
            '장소',
            '소재지',
            '시행 상태',
            '기간',
            '규제 카드',
          ]);
          final udoMeta = named.statements.where(
            (st) =>
                st.kind == StatementKind.meta &&
                st.text.key.startsWith('우도는 제주시에 속해'),
          );
          expect(udoMeta.length, city.value == 'jeju-si' ? 1 : 0);
          for (final s in report.sections) {
            for (final st in s.statements) {
              if (st.kind == StatementKind.fact ||
                  st.kind == StatementKind.measure) {
                expect(
                  st.basis.length + st.sourceRefs.length,
                  greaterThan(0),
                  reason: st.text.key,
                );
              }
              if (st.kind == StatementKind.meta) {
                expect(
                  st.basis.length + st.sourceRefs.length,
                  0,
                  reason: st.text.key,
                );
              }
            }
          }
          for (final c in report.citations) {
            expect(
              quotesOf[c.cardId]!.contains(c.quote ?? ''),
              isTrue,
              reason: c.quote,
            );
          }
          final left = report.sections[3].statements.firstWhere(
            (st) => st.text.key.startsWith('한라산 탐방로처럼'),
          );
          expect(left.originals, ['성판악 탐방로와 관음사 탐방로의 정상 구간']);
          expect(
            report.openQuestions.any(
              (q) => q.question.startsWith('도너리오름의 2027-01-01'),
            ),
            city.value == 'seogwipo-si',
          );
          expect(
            report.openQuestions.any((q) => q.question.contains('다른 오름의 고시')),
            isTrue,
          );
        });
      }
    }
    test('해제된 오름 — 용눈이오름', () {
      final named = buildRegionReport('jeju-si', today).sections.first;
      final lifted = named.statements.firstWhere(
        (st) => st.originals?.contains('용눈이오름') ?? false,
      );
      expect(lifted.kind, StatementKind.fact);
      expect(lifted.text.vars?['date'], '2023-07-01');
    });
  });

  group('제주 전역 2단계 — 오름 · 한라산 · 낚시 · 해루질', () {
    List<List<Object>> pair(
      String oreum,
      String act, [
      bool summit = false,
      String date = today,
    ]) => [
      for (final r in checkOreum(
        OreumCheckInput(date: date, oreum: oreum, act: act, summit: summit),
        today,
      ))
        [r.preliminary.value, r.preliminary.items],
    ];
    test('오름 한 곳을 두 카드로', () {
      expect(pair('새별오름', 'vehicle'), [
        [
          V.conflict,
          ['R1'],
        ],
        [
          V.check,
          ['R1'],
        ],
      ]);
      expect(pair('새별오름', 'walk'), [
        [
          V.notRestricted,
          ['R1'],
        ],
        [
          V.check,
          ['R1'],
        ],
      ]);
      expect(pair('도너리오름', 'walk'), [
        [V.notRestricted, <String>[]],
        [
          V.conflict,
          ['R1'],
        ],
      ]);
      expect(pair('백약이오름', 'walk', true), [
        [V.notRestricted, <String>[]],
        [
          V.conflict,
          ['R1'],
        ],
      ]);
      expect(pair('백약이오름', 'walk'), [
        [V.notRestricted, <String>[]],
        [
          V.notRestricted,
          ['R1'],
        ],
      ]);
      expect(pair('용눈이오름', 'walk'), [
        [V.notRestricted, <String>[]],
        [V.notRestricted, <String>[]],
      ]);
      expect(pair(otherPlace, 'vehicle'), [
        [V.notRestricted, <String>[]],
        [
          V.check,
          ['R1'],
        ],
      ]);
      expect(oreumNames().length, 30);
      expect(oreumNames().where(summitOnly), ['백약이오름']);
    });
    test('휴식년제 기간', () {
      final after = checkOreum(
        const OreumCheckInput(date: '2027-02-01', oreum: '도너리오름', act: 'walk'),
        today,
      )[1];
      expect(
        [
          after.preliminary.value,
          after.preliminary.referenceOnly,
          codes(after),
        ],
        [
          V.conflict,
          true,
          ['not_verified', 'outside_validity'],
        ],
      );
      final rest = checkOreum(
        const OreumCheckInput(date: today, oreum: '도너리오름', act: 'walk'),
        today,
      )[1];
      expect(rest.penalties.first.amountMax, 2000000);
    });
    test('한라산', () {
      final r = checkHallasan(
        const HallasanInput(date: today, trail: 'seongpanak'),
        today,
      );
      expect(
        [r.preliminary.value, r.preliminary.items],
        [
          V.reservation,
          ['R1'],
        ],
      );
      expect(
        r.citations.any(
          (c) => c.itemId == '수용인원' && (c.quote ?? '').contains('1,000명'),
        ),
        isTrue,
      );
      expect(r.notes.whereType<OriginalNote>().length, 3);
      expect(codes(r), contains('status_unconfirmed'));
    });
    test('낚시', () {
      expect(fishingZones().length, 10);
      final inZone = checkFishing(
        const FishingInput(date: today, zone: '섭이여'),
        today,
      );
      expect(
        [inZone.preliminary.items, inZone.penalties.first.amountMax],
        [
          ['R1'],
          3000000,
        ],
      );
      final out = checkFishing(
        const FishingInput(date: today, zone: otherPlace),
        today,
      );
      expect(
        [out.preliminary.value, out.penalties.length],
        [V.notRestricted, 0],
      );
    });
    test('해루질', () {
      final r = checkHarvest(today);
      expect(codes(r), ['not_verified', 'repealed', 'preliminary_unresolved']);
      expect(r.preliminary.summary.first.vars?['date'], '2025-03-07');
      expect(r.citations.where((c) => c.itemId == '현행 법률').length, 3);
      expect(r.related.map((x) => x.cardId), [harvestStandardsCardId]);
    });
    test('상대보전지역 · 렌터카', () {
      final rel = <(String, String, List<String>)>[
        ('public_trail', V.permit, ['E1']),
        ('museum', V.permit, ['E3']),
        ('tall_building', V.check, ['R1', 'E4', 'E5', 'E9']),
        ('guided_program', V.check, ['R1']),
      ];
      for (final (a, v, items) in rel) {
        final r = checkRelative(RelativeInput(activity: a), today);
        expect(
          [r.preliminary.value, r.preliminary.items],
          [v, items],
          reason: a,
        );
        expect(r.penalties.length, 2);
      }
      for (final (a, v, items) in <(String, String, List<String>)>[
        ('new', V.conflict, ['R1']),
        ('lift_vehicle', V.check, ['R2', '등록제한 예외']),
        ('no_increase', V.notRestricted, []),
      ]) {
        final r = checkRental(RentalInput(date: today, action: a), today);
        expect(
          [
            r.preliminary.value,
            r.preliminary.items,
            r.preliminary.referenceOnly,
          ],
          [v, items, false],
        );
        expect(
          r.citations.any(
            (c) => c.itemId == '적정 공급규모' && (c.quote ?? '').contains('28,499'),
          ),
          isTrue,
        );
      }
    });
    test('모든 조합의 인용', () {
      var n = 0;
      for (final date in [today, '2026-06-15', '2020-01-01', '2029-01-01']) {
        for (final o in [...oreumNames(), otherPlace]) {
          for (final act in oreumActs) {
            for (final summit in [false, true]) {
              for (final r in checkOreum(
                OreumCheckInput(
                  date: date,
                  oreum: o,
                  act: act.value,
                  summit: summit,
                ),
                today,
              )) {
                checkResult(r, '$o/${act.value}');
                n++;
              }
            }
          }
        }
        for (final t in hallasanTrails) {
          checkResult(
            checkHallasan(HallasanInput(date: date, trail: t.value), today),
            t.value,
          );
        }
        for (final z in [...fishingZones(), otherPlace]) {
          checkResult(
            checkFishing(FishingInput(date: date, zone: z), today),
            z,
          );
        }
        for (final a in rentalActions) {
          checkResult(
            checkRental(RentalInput(date: date, action: a.value), today),
            a.value,
          );
        }
      }
      checkResult(checkHarvest(today), 'harvest');
      for (final a in relativeActivities) {
        for (final l in locations) {
          checkResult(
            checkRelative(
              RelativeInput(activity: a.value, location: l.value),
              today,
            ),
            a.value,
          );
        }
      }
      expect(n, greaterThan(900));
    });
  });

  group('장소와 규제 카드 잇기', () {
    List<PlaceRuleLink> at(String name, [String cat = 'heal']) =>
        placeRuleLinksFor(name: name, cat: cat, lat: 33.36, lon: 126.36);
    test('이름이 글자 그대로 같을 때만', () {
      expect(at('새별오름').map((l) => l.cardId), [oreumCardId]);
      expect(at('백약이오름').map((l) => l.cardId), [restYearCardId]);
      expect(at('성산일출해양도립공원').map((l) => l.cardId), [
        'jeju-natural-park-prohibited-acts',
      ]);
      for (final name in ['다랑쉬오름', '새별오름 주차장', '새별', '한라산']) {
        expect(at(name), isEmpty, reason: name);
      }
      for (final cat in ['food', 'cafe', 'stay']) {
        expect(at('새별오름', cat), isEmpty);
      }
    });
    test('우도는 지도상 범위로', () {
      final udo = placeRuleLinksFor(
        name: '우도등대',
        cat: 'sea',
        lat: 33.5073,
        lon: 126.9562,
      );
      expect(udo.map((l) => (l.cardId, l.href)), [
        (udoVehicleCardId, '?rules=&place=udo'),
      ]);
      expect(
        placeRuleLinksFor(
          name: '우도땅콩 카페',
          cat: 'cafe',
          lat: 33.489,
          lon: 126.4983,
        ),
        isEmpty,
      );
      expect(
        placeRuleLinksFor(
          name: '우도식당',
          cat: 'food',
          lat: 33.5073,
          lon: 126.9562,
        ).length,
        1,
      );
    });
    test('링크와 표', () {
      final oreum = at('저지오름').first;
      expect(
        oreum.href,
        '?rules=&place=oreum&oreum=${Uri.encodeQueryComponent('저지오름')}',
      );
      expect(oreum.title, rulesData.requireCard(oreumCardId).title);
      expect(
        at('성산일출 해양도립공원').first.href,
        '?rules=cards&card=jeju-natural-park-prohibited-acts',
      );
      final names = {
        for (final c in rulesData.cards) ...[
          for (final a in jml(c.targetArea?['areas']))
            normalizeName(a['name'] as String),
          for (final i in c.instances) normalizeName(i['name'] as String),
        ],
      };
      expect(placeLinkNames.toSet(), names);
      expect(placeLinkNames.length, 46);
      expect(placeLinkSource['commit'], rulesData.commit);
    });
  });

  group('지역별 현황 지도', () {
    final data = regionMapData(today);
    final polygons = [
      for (final sub in jejuCoastPath.split('M').where((s) => s.isNotEmpty))
        [
          for (final p in sub.replaceAll('Z', '').split('L'))
            [for (final v in p.split(',')) double.parse(v.trim())],
        ],
    ];
    bool inPoly(List<List<double>> poly, double x, double y) {
      var inside = false;
      for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
        final xi = poly[i][0],
            yi = poly[i][1],
            xj = poly[j][0],
            yj = poly[j][1];
        if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
          inside = !inside;
        }
      }
      return inside;
    }

    bool onLand(double x, double y) {
      var inside = false;
      for (final poly in polygons) {
        if (inPoly(poly, x, y)) inside = !inside;
      }
      return inside;
    }

    test('14곳 · 숫자 · 합', () {
      expect(data.regions.map((r) => r.id), regions.map((r) => r.value));
      final counts = {for (final r in data.regions) r.id: r.active + r.lifted};
      expect(counts, {
        'jeju-dong': 1,
        'hallim': 0,
        'aewol': 6,
        'gujwa': 3,
        'jocheon': 3,
        'hangyeong': 1,
        'chuja': 6,
        'udo': 1,
        'seogwipo-dong': 0,
        'daejeong': 1,
        'namwon': 3,
        'seongsan': 4,
        'andeok': 4,
        'pyoseon': 7,
      });
      expect(data.unplaced.length, 8);
      expect(
        data.regions.fold(0, (n, r) => n + r.active + r.lifted) +
            data.unplaced.length,
        placeEntries().length,
      );
    });
    test('원 · 목록 → 보고서', () {
      for (final r in regions) {
        expect(regionScope(r.value), r.value == 'udo' ? 'udo' : r.city);
        expect(regionInScope('udo', r.value), r.value == 'udo');
        expect(regionInScope('jeju', r.value), isFalse);
      }
      expect(data.regions.firstWhere((r) => r.id == 'udo').periodAlert, isTrue);
      expect(
        regionMapData(
          '2026-04-01',
        ).regions.firstWhere((r) => r.id == 'udo').periodAlert,
        isFalse,
      );
    });
    test('원의 자리는 섬 위, 추자 상자는 바다', () {
      for (final e in regionPoints.entries) {
        final (x, y) = projectPoint(e.value.lat, e.value.lon);
        expect(onLand(x * 8, y * 5), isTrue, reason: e.key);
      }
      for (var x = 14.0; x <= 178; x += 4) {
        for (var y = 12.0; y <= 130; y += 4) {
          expect(onLand(x, y), isFalse, reason: '($x, $y)');
        }
      }
    });
    test('acceptance: 진단 원은 테두리까지 겹치지 않는다 — 768 · 340 · 320', () {
      for (final width in [768.0, 340.0, 320.0]) {
        final height = width * 500 / 800;
        final d = math.max(diagMinRem * 16, diagSize / 100 * width) + 4;
        final pts = [
          for (final r in data.regions)
            () {
              final (x, y) = regionPoint(r.id);
              return (r.id, x / 100 * width, y / 100 * height);
            }(),
        ];
        for (var i = 0; i < pts.length; i++) {
          for (var j = i + 1; j < pts.length; j++) {
            final dist = math.sqrt(
              math.pow(pts[i].$2 - pts[j].$2, 2) +
                  math.pow(pts[i].$3 - pts[j].$3, 2),
            );
            expect(
              dist >= d,
              isTrue,
              reason: '$width: ${pts[i].$1} · ${pts[j].$1}',
            );
          }
        }
      }
    });
    test('규제 장소 원끼리 겹치지 않는다 — 768 · 340', () {
      for (final width in [768.0, 340.0]) {
        final height = width * 500 / 800;
        final cs = [
          for (final r in data.regions)
            () {
              final (x, y) = regionPoint(r.id);
              final d = math.max(
                r.active > 0 ? 28.0 : 24.0,
                bubbleSize(r.active) / 100 * width,
              );
              return (x / 100 * width, y / 100 * height, d / 2);
            }(),
        ];
        for (var i = 0; i < cs.length; i++) {
          for (var j = i + 1; j < cs.length; j++) {
            final dist = math.sqrt(
              math.pow(cs[i].$1 - cs[j].$1, 2) +
                  math.pow(cs[i].$2 - cs[j].$2, 2),
            );
            expect(dist >= cs[i].$3 + cs[j].$3, isTrue);
          }
        }
      }
    });
  });

  group('사전 — 규칙 문장이 웹 사전에 있다', () {
    test('Msg keys of every engine output are in en.json', () {
      final en =
          (jsonDecode(File('assets/i18n/en.json').readAsStringSync()) as Map)
              .cast<String, Object?>();
      final keys = <String>{};
      void add(Object? m) => msgKeys(m, keys);
      for (final r in [
        checkVisit(base, today),
        checkVisit(
          base.copyWith(date: today, stay: true, companions: ['age65']),
          today,
        ),
        checkVisit(base.copyWith(mode: 'charter_bus', seats: 12), today),
        checkPlan(
          const PlanInput(activity: 'beach_kiosk', location: 'inside'),
          today,
        ),
        ...checkOreum(
          const OreumCheckInput(date: today, oreum: '도너리오름', act: 'walk'),
          today,
        ),
        checkHallasan(
          const HallasanInput(date: today, trail: 'seongpanak'),
          today,
        ),
        checkHarvest(today),
        checkRental(
          const RentalInput(date: today, action: 'lift_vehicle'),
          today,
        ),
      ]) {
        add(r.preliminary.summary);
        add(r.premise);
        for (final x in r.finalVerdict.reasons) {
          add(x.message);
          add(x.detail?.label);
        }
        for (final a in r.alternatives) {
          add(a.text);
        }
        for (final n in r.notes) {
          add(n is Msg ? n : null);
        }
        add(r.disclaimer);
      }
      for (final scope in ['udo', 'jeju-si', 'seogwipo-si', 'jeju']) {
        for (final a in audiences) {
          final rep = buildScopeReport(scope, a.value, today);
          add(rep.title);
          add(rep.disclaimer);
          for (final s in rep.sections) {
            add(s.title);
            add(s.lead);
            for (final st in s.statements) {
              add(st.text);
            }
            for (final t in s.tables) {
              add(t.caption);
              add(t.columns);
            }
          }
        }
      }
      for (final v in verdictInfo.values) {
        keys.addAll([v.label, v.meaning]);
      }
      final missing = keys.where((k) => !en.containsKey(k)).toList();
      expect(missing, isEmpty);
    });
  });
}
