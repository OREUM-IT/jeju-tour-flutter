// The rest of the web's scripts/test-rules.ts, one it() per test() — the
// cases engine_test.dart did not port: participation-cycle mapping, the
// 자료 상태 statements, eco-data integrity, city assignment (4a0ad65 places,
// one-city rule), the 제주시 · 서귀포시 tables, 도너리오름 expiry, the
// 시로 나누지 않은 규제 statements, the link table, region assignment and the
// map's expiry marks, and the dictionary check over every screen string in
// every bundled locale.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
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
final hangul = RegExp('[가-힣]');

/// Every `"id"` string under [node] (test-rules.ts ids()).
Set<String> ids(Object? node, [Set<String>? out]) {
  final o = out ?? <String>{};
  if (node is List) {
    for (final v in node) {
      ids(v, o);
    }
  } else if (node is Map) {
    node.forEach((k, v) {
      if (k == 'id' && v is String) {
        o.add(v);
      } else {
        ids(v, o);
      }
    });
  }
  return o;
}

String? originalOf(List<Cell> row) {
  final c = row.first;
  return c is OriginalCell ? c.original : null;
}

List<String> namedRows(String city, String date) => [
  for (final row in buildRegionReport(city, date).sections[0].tables[0].rows)
    originalOf(row) ?? '',
];

/// Korean screen strings passed to t() in lib/features/rules/ui (adjacent
/// literals joined; interpolated strings skipped).
Set<String> screenKeys() {
  final call = RegExp(r"\bt\(\s*((?:'(?:[^'\\]|\\.)*'\s*)+)");
  final lit = RegExp(r"'((?:[^'\\]|\\.)*)'");
  final out = <String>{};
  for (final f in Directory('lib/features/rules/ui').listSync()) {
    if (f is! File || !f.path.endsWith('.dart')) continue;
    final src = f.readAsStringSync();
    for (final m in call.allMatches(src)) {
      final parts = [for (final l in lit.allMatches(m.group(1)!)) l.group(1)!];
      final key = parts.join().replaceAll(r"\'", "'");
      if (RegExp(r'(?<!\\)\$').hasMatch(key) || key.contains(r'\')) continue;
      if (hangul.hasMatch(key)) out.add(key);
    }
  }
  return out;
}

/// Msg keys of the engines (rules-i18n-keys.ts parts 1 and 2).
Set<String> engineKeys() {
  final keys = <String>{};
  void add(Object? m) => msgKeys(m, keys);
  void fromResult(CheckResult r) {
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

  const base = VisitInput(date: '2026-06-15');
  for (final r in [
    checkVisit(base, today),
    checkVisit(base.copyWith(date: today), today),
    checkVisit(
      base.copyWith(stay: true, companions: ['age65', 'pregnant']),
      today,
    ),
    checkVisit(base.copyWith(mode: 'charter_bus', seats: 12), today),
    checkVisit(base.copyWith(mode: 'charter_bus', seats: 45), today),
    checkPlan(const PlanInput(), today),
    checkPlan(
      const PlanInput(activity: 'beach_kiosk', location: 'inside'),
      today,
    ),
    for (final date in [today, '2027-02-01'])
      ...checkOreum(
        OreumCheckInput(date: date, oreum: '도너리오름', act: 'walk'),
        today,
      ),
    ...checkOreum(
      const OreumCheckInput(date: today, oreum: '새별오름', act: 'vehicle'),
      today,
    ),
    checkHallasan(const HallasanInput(date: today, trail: 'seongpanak'), today),
    checkHarvest(today),
    checkRental(const RentalInput(date: today, action: 'lift_vehicle'), today),
  ]) {
    fromResult(r);
  }
  for (final scope in ['udo', 'jeju-si', 'seogwipo-si', 'jeju']) {
    for (final a in audiences) {
      for (final date in [today, '2027-02-01']) {
        final rep = buildScopeReport(scope, a.value, date);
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
            for (final row in t.rows) {
              for (final c in row) {
                if (c is MsgCell) add(c.msg);
              }
            }
          }
        }
      }
    }
  }
  for (final v in verdictInfo.values) {
    keys.addAll([v.label, v.meaning]);
  }
  keys.addAll(PlaceLinkText.all);
  keys.addAll(ecoStateLabel.values);
  keys.addAll(ecoLevelLabel.values);
  keys.addAll(ecoCriterionName.values);
  for (final c in cycle) {
    keys.add(c.label);
  }
  return keys;
}

void main() {
  final theme = ecoTheme!;
  final badges = ecoBadges!;

  group('에코 스탬프', () {
    test('참여 스탬프의 효과는 아이템이 채운 기준으로 정한다 — 지역과 함께(C4)면 지역경제 · 삶의 질', () {
      for (final r in ecoRows(today).rows) {
        final c = participationCycle(r.badge);
        expect(
          c.contains(CycleId.economy),
          r.badge.criteria['C4'] ?? false,
          reason: r.id,
        );
        expect(
          c.contains(CycleId.nature),
          r.badge.criteria['C3'] ?? false,
          reason: r.id,
        );
        expect(
          c.contains(CycleId.lowcarbon),
          r.badge.criteria['C2'] ?? false,
          reason: r.id,
        );
      }
    });
  });

  group('보고서 — 근거와 한계', () {
    test('자료의 상태(검수 건수 · 수집일)를 적는 서술은 「자료 상태」이고 「근거와 한계」 절에만 있다', () {
      for (final a in audiences) {
        final report = buildReport(a.value, today);
        final metas = [
          for (final s in report.sections)
            for (final st in s.statements)
              if (st.kind == StatementKind.meta) (s.id, st.text.key),
        ];
        expect(metas.length, 2, reason: a.value);
        expect(metas.every((m) => m.$1 == 'evidence'), isTrue);
        expect(metas.any((m) => m.$2.contains('검수')), isTrue);
        expect(metas.any((m) => m.$2.contains('원문 수집일')), isTrue);
      }
    });
  });

  group('에코투어리즘 자료', () {
    test('자료의 참조가 실제로 있다 — 카드 · 항목 ID · 수집 대상 · 하위 테마 · 판정 값 · 기준', () {
      final verdictValues = jsl(theme['verdict_values']);
      final criteria = {for (final c in jml(badges['criteria'])) js(c['id'])};
      final sourceIds = {for (final s in rulesData.sources) js(s['id'])};
      final subthemes = {for (final s in jml(theme['subthemes'])) js(s['id'])};
      final items = [...jml(theme['items']), ...jml(theme['excluded'])];
      expect(items, isNotEmpty);
      for (final item in items) {
        final id = js(item['id']);
        for (final c in jml(item['regulation_checks'])) {
          final card = rulesData.requireCard(js(c['card_id'])!);
          expect(
            ids(card.raw).contains(js(c['item_id'])),
            isTrue,
            reason: '$id: ${card.cardId}에 없는 항목 ${c['item_id']}',
          );
          final verdict = js(c['verdict']);
          expect(
            verdictValues.contains(verdict) &&
                ecoVerdictTone.containsKey(verdict),
            isTrue,
            reason: '$id: 판정 값 $verdict',
          );
        }
        for (final ref in jsl(item['source_refs'])) {
          expect(sourceIds.contains(ref), isTrue, reason: '$id: 수집 대상 $ref');
        }
        for (final key in (jm(item['criteria']) ?? const {}).keys) {
          expect(criteria.contains(key), isTrue, reason: '$id: 기준 $key');
        }
      }
      for (final item in jml(theme['items'])) {
        expect(
          subthemes.contains(js(item['subtheme'])),
          isTrue,
          reason: '${item['id']}: 하위 테마 ${item['subtheme']}',
        );
      }
      for (final b in jml(jm(badges['traveler_badges'])?['items'])) {
        for (final id in jsl(b['related_cards'])) {
          expect(rulesData.getCard(id), isNotNull, reason: id);
        }
      }
    });
  });

  group('시 보고서 — 제주시 · 서귀포시', () {
    Map<String, String?> nameCity() => {
      for (final e in placeEntries()) e.name: e.city,
    };
    test('소재지 글자로 시를 정한다 — 남은 사례', () {
      expect(cityOfLocation('제주시 애월읍 봉성리 산 59-3, 산59-8, 4554-12번지'), 'jeju-si');
      expect(cityOfLocation('서귀포시 서귀동 277-1'), 'seogwipo-si');
      expect(cityOfLocation('남원읍 위미리'), 'seogwipo-si');
      expect(cityOfLocation('성판악 탐방로와 관음사 탐방로의 정상 구간'), isNull);
      expect(cityOfLocation('제주시 한림읍 협재리, 서귀포시'), isNull);
      for (final word in placeWords['jeju-si']!) {
        expect(
          placeWords['seogwipo-si']!.any(
            (w) => w.contains(word) || word.contains(w),
          ),
          isFalse,
          reason: '두 시의 지명 표가 겹침: $word',
        );
      }
    });
    test('4a0ad65 에서 넣지 못한 7곳 — 해상 도립공원 5곳 · 섭이여 · 홀애미여가 제 시로 간다', () {
      final city = nameCity();
      const want = {
        '우도 해양도립공원': 'jeju-si',
        '추자 해양도립공원': 'jeju-si',
        '섭이여': 'jeju-si',
        '성산일출 해양도립공원': 'seogwipo-si',
        '서귀포 해양도립공원': 'seogwipo-si',
        '마라 해양도립공원': 'seogwipo-si',
        '홀애미여': 'seogwipo-si',
      };
      want.forEach((name, c) => expect(city[name], c, reason: name));
    });
    test('이름으로 적힌 장소는 한라산 탐방로 하나만 빼고 모두 한 시에 — 두 시에 다 걸리는 소재지는 없다', () {
      final entries = placeEntries();
      final unplaced = entries.where((e) => e.city == null);
      expect(unplaced.map((e) => e.card.cardId), [hallasanCardId]);
      for (final e in entries) {
        final hits = [
          for (final c in cities)
            if (e.location.contains(c.name) ||
                towns[c.value]!.any(e.location.contains) ||
                placeWords[c.value]!.any(e.location.contains))
              c.value,
        ];
        expect(
          hits.length <= 1,
          isTrue,
          reason: '두 시에 걸리는 소재지: ${e.name} — ${e.location}',
        );
        if (e.city != null) expect(hits, [e.city], reason: e.name);
        for (final c in cities) {
          if (e.location.contains(c.name)) {
            expect(e.city, c.value, reason: e.name);
          }
        }
      }
    });
    test('시마다 이름으로 적힌 장소 수 — 오름 · 휴식년제 · 낚시통제구역 · 도립공원 · 우도면 전역', () {
      List<PlaceEntry> of(String c) =>
          placeEntries().where((e) => e.city == c).toList();
      expect(
        of(
          'jeju-si',
        ).any((e) => e.name == '새별오름' && e.location.contains('애월읍')),
        isTrue,
      );
      expect(
        of('jeju-si').any((e) => e.card.cardId == udoVehicleCardId),
        isTrue,
        reason: '우도면 전역은 제주시',
      );
      expect(
        of('jeju-si').where((e) => e.card.cardId == fishingCardId).length,
        8,
      );
      expect(
        of('seogwipo-si').where((e) => e.card.cardId == fishingCardId).length,
        2,
      );
      expect(
        of(
          'seogwipo-si',
        ).any((e) => e.name == '도너리오름' && e.card.cardId == restYearCardId),
        isTrue,
      );
    });
    test('제주시 — 애월읍 오름 · 우도 · 해상 도립공원(우도 · 추자) · 섭이여가 표에 있고, 서귀포시 장소는 없다', () {
      final rows = namedRows('jeju-si', today);
      for (final name in [
        '새별오름',
        '노꼬메큰오름',
        '우도면 전역',
        '우도 해양도립공원',
        '추자 해양도립공원',
        '섭이여',
        '도두항동방파제 입구 갯바위',
      ]) {
        expect(rows.contains(name), isTrue, reason: name);
      }
      for (final name in ['서귀포 해양도립공원', '홀애미여', '도너리오름', '용눈이오름']) {
        expect(rows.contains(name), isFalse, reason: name);
      }
    });
    test(
      '서귀포시 — 해상 도립공원(성산일출 · 서귀포 · 마라) · 홀애미여 · 곶자왈 도립공원이 표에 있고, 제주시 장소는 없다',
      () {
        final rows = namedRows('seogwipo-si', today);
        for (final name in [
          '성산일출 해양도립공원',
          '서귀포 해양도립공원',
          '마라 해양도립공원',
          '홀애미여',
          '형제섬 주변 홍합여',
          '제주 곶자왈 도립공원',
          '도너리오름',
        ]) {
          expect(rows.contains(name), isTrue, reason: name);
        }
        for (final name in ['우도 해양도립공원', '섭이여', '새별오름', '우도면 전역']) {
          expect(rows.contains(name), isFalse, reason: name);
        }
      },
    );
    test('해제된 오름 — 제주시 보고서의 용눈이오름은 규제 장소가 아니라 해제됐다고 적는다', () {
      final named = buildRegionReport('jeju-si', today).sections[0];
      expect(
        named.tables[0].rows.any((row) => originalOf(row) == '용눈이오름'),
        isFalse,
      );
      final lifted = named.statements.firstWhere(
        (st) => st.originals?.contains('용눈이오름') ?? false,
      );
      expect(lifted.kind, StatementKind.fact);
      expect(lifted.text.key, '자연휴식년제가 {date}부터 해제된 오름이에요.');
      expect(lifted.text.vars?['date'], '2023-07-01');
      expect(lifted.basis.any((c) => c.quote?.contains('해제') ?? false), isTrue);
      final restFact = named.statements.where(
        (st) =>
            st.text.key == '이 카드가 이 시의 장소 {n}곳을 이름으로 적었어요.' &&
            st.basis.any((c) => c.cardId == restYearCardId),
      );
      expect(restFact, isEmpty, reason: '해제된 오름만 적은 카드는 「규제 장소를 적었다」고 하지 않는다');
    });
    test('기간 — 서귀포시 도너리오름은 2026-12-31 에 끝나 「곧 끝남」, 그 뒤에는 「기간 끝남」', () {
      List<Cell>? rowOf(String date) {
        for (final row in buildRegionReport(
          'seogwipo-si',
          date,
        ).sections[0].tables[0].rows) {
          if (originalOf(row) == '도너리오름') return row;
        }
        return null;
      }

      String msgText(Cell c) => c is MsgCell ? msgKeys(c.msg).join('|') : '';
      final soon = rowOf(today)!;
      expect(msgText(soon[2]), contains('곧 끝남'));
      expect((soon[3] as TextCell).text, contains('2026-12-31'));
      final st = buildRegionReport('seogwipo-si', today).sections[0].statements
          .firstWhere((x) => x.originals?.contains('도너리오름') ?? false);
      expect(st.kind, StatementKind.unknown);
      expect(st.text.vars?['date'], '2026-12-31');
      final ended = rowOf('2027-02-01')!;
      expect(msgText(ended[2]), contains('기간 끝남'));
      expect(
        buildRegionReport('seogwipo-si', '2026-03-01').sections[0].statements
            .every((x) => !(x.originals?.contains('도너리오름') ?? false)),
        isTrue,
        reason: '90일보다 먼 기간은 따로 적지 않는다',
      );
    });
    test('시로 나누지 않은 규제 칸 — 폐지된 마을어장 카드를 「제주 전역에 걸쳤다」고 하지 않는다', () {
      final sec = buildRegionReport('jeju-si', today).sections[1];
      expect(sec.tables[0].caption.key, '대상 지역을 시로 나누지 않은 규제 카드 {n}건');
      for (final st in sec.statements) {
        expect(st.text.key.contains('제주 전역에 걸친'), isFalse, reason: st.text.key);
      }
      final repealed = sec.statements.firstWhere(
        (st) => st.basis.any((c) => c.cardId == harvestCardId),
      );
      expect(repealed.originals, contains('제주특별자치도의 마을어장'));
      expect(repealed.text.key, startsWith('이 카드의 대상 지역은 시로 나뉘어 있지 않아요.'));
      final whole = sec.statements
          .where((st) => st.text.key.startsWith('카드의 대상 지역 항목이'))
          .toList();
      expect(whole.length >= 2, isTrue);
      for (final st in whole) {
        expect(st.text.key, contains('범위를 직접 적은 것은 아닐 수 있어요'));
      }
    });
  });

  group('장소와 규제 카드 잇기', () {
    test('링크: 모든 이름의 링크에 카드 · 제목 · 정해진 문구가 있다', () {
      for (final name in placeLinkNames) {
        final links = placeRuleLinksFor(
          name: name,
          cat: 'sea',
          lat: 33.36,
          lon: 126.36,
        );
        for (final l in links) {
          expect(rulesData.getCard(l.cardId), isNotNull, reason: name);
          expect(l.title, isNotEmpty, reason: name);
          expect(PlaceLinkText.all.contains(l.note), isTrue, reason: name);
        }
      }
      expect(
        placeRuleLinksFor(
          name: '섭이여',
          cat: 'sea',
          lat: 33.36,
          lon: 126.36,
        ).first.href,
        contains('place=fishing'),
      );
    });
    test('연결표가 카드와 맞는다 — 이름 46개, 같은 커밋에서 만들었다', () {
      final names = {
        for (final c in rulesData.cards) ...[
          for (final a in jml(c.targetArea?['areas']))
            normalizeName(a['name'] as String),
          for (final i in c.instances) normalizeName(i['name'] as String),
        ],
      };
      expect(placeLinkNames.toList()..sort(), names.toList()..sort());
      expect(placeLinkNames.length, 46);
      expect(placeLinkSource['commit'], rulesData.commit);
      // The web's hand-checked alias list (place-aliases.json) is empty, so
      // nothing beyond the card names is bundled.
      final bundled =
          jsonDecode(File('assets/rules/place-links.json').readAsStringSync())
              as Map;
      expect(bundled['source'], isA<Map>());
    });
  });

  group('지역별 현황 지도 — 남은 사례', () {
    final data = regionMapData(today);
    test('숫자는 placeEntries 의 해제가 아닌 장소 수 — 카드별 합 · 최댓값', () {
      final entries = placeEntries();
      for (final r in data.regions) {
        final here = entries.where((e) => e.region == r.id).toList();
        expect(
          r.active,
          here.where((e) => e.status != 'lifted').length,
          reason: r.id,
        );
        expect(r.lifted, here.length - r.active, reason: r.id);
        expect(r.cards.fold(0, (n, c) => n + c.n), r.active, reason: r.id);
      }
      expect(
        data.max,
        data.regions.map((r) => r.active).fold(1, (a, b) => a > b ? a : b),
      );
      expect(data.jurisdiction > 0 && data.zones > 0, isTrue);
    });
    test('원의 지역은 소재지 글자로만 정한다 — 시 다음의 동은 동지역, 시·읍·면·동이 없으면 넣지 않는다', () {
      expect(regionOfLocation('서귀포시 표선면 가시리 산 158-2번지 일대'), 'pyoseon');
      expect(regionOfLocation('제주시 애월읍 봉성리 산 59-3, 산59-8, 4554-12번지'), 'aewol');
      expect(regionOfLocation('제주시 도두1동'), 'jeju-dong');
      expect(regionOfLocation('서귀포시 서귀동 277-1'), 'seogwipo-dong');
      expect(regionOfLocation('제주시 추자면'), 'chuja');
      expect(regionOfLocation('우도면 전역'), 'udo');
      expect(regionOfLocation('서귀포시 애월읍'), isNull);
      for (final mixed in [
        '제주시 애월읍, 서귀포시 안덕면',
        '애월읍 · 안덕면',
        '성산 일출봉, 제주시 조천읍',
        '제주시 한림읍 협재리, 서귀포시',
      ]) {
        expect(regionOfLocation(mixed), isNull, reason: mixed);
      }
      for (final free in [
        '차귀도~수월봉 사이',
        '서귀포 가파도 서쪽',
        '문섬, 범섬, 섶섬, 서건도를 제외한 서귀포 앞바다 일원 해면',
        '성산일출봉을 제외한 성산일출봉 일원 해면',
      ]) {
        expect(regionOfLocation(free), isNull, reason: free);
      }
    });
    test('지역과 시가 어긋나지 않는다 — 읍·면 표와 예전 주소 값도 지역 목록에서 만든다', () {
      for (final e in placeEntries()) {
        if (e.region != null) {
          expect(e.city, getRegion(e.region!)!.city, reason: e.name);
        }
        expect(e.city, cityOfLocation(e.location), reason: e.name);
      }
      for (final c in cities) {
        expect(towns[c.value], [
          for (final r in regions)
            if (r.city == c.value && r.name != '동지역') r.name,
        ]);
      }
      for (final r in regions) {
        expect(
          legacyScopeCity[r.value],
          r.value == 'udo' ? null : r.city,
          reason: r.value,
        );
      }
      final mapByCity = {
        for (final c in cities)
          c.value: data.regions
              .where((r) => r.city == c.value)
              .fold(0, (n, r) => n + r.active + r.lifted),
      };
      expect(mapByCity, {'jeju-si': 21, 'seogwipo-si': 19});
      expect(
        data.unplaced.where((e) => e.city == 'jeju-si').length,
        cityPlaceCounts()['jeju-si']! - 21,
      );
      expect(
        data.unplaced.where((e) => e.city == 'seogwipo-si').length,
        cityPlaceCounts()['seogwipo-si']! - 19,
      );
    });
    test('원 · 목록 → 그 지역이 속한 시의 보고서, 고른 보고서가 담는 지역은 테두리', () {
      expect(regionScope('aewol'), 'jeju-si');
      expect(regionScope('pyoseon'), 'seogwipo-si');
      for (final r in regions) {
        expect(regionInScope('jeju-si', r.value), r.city == 'jeju-si');
        expect(regionInScope('seogwipo-si', r.value), r.city == 'seogwipo-si');
        expect(scopeOf(regionScope(r.value)), regionScope(r.value));
      }
    });
    test(
      '기간 표시는 wide.dart expiring 과 같다 — 우도 운행제한 공고는 끝났고(2026-07-31), 6월에는 표시가 없다',
      () {
        for (final date in [today, '2026-04-01', '2026-06-15', '2027-02-01']) {
          final d = regionMapData(date);
          final exp = {
            for (final x in expiring(date))
              if (x.state != ExpiryState.untilNotice)
                '${x.cardId}|${x.instance ?? ''}',
          };
          for (final r in d.regions) {
            final want = placeEntries().any(
              (e) =>
                  e.region == r.id &&
                  e.status != 'lifted' &&
                  exp.contains('${e.card.cardId}|${e.instance ?? ''}'),
            );
            expect(r.periodAlert, want, reason: '$date ${r.id}');
          }
        }
        expect(
          data.regions.firstWhere((r) => r.id == 'udo').periodAlert,
          isTrue,
        );
        expect(
          regionMapData(
            '2026-04-01',
          ).regions.firstWhere((r) => r.id == 'udo').periodAlert,
          isFalse,
        );
      },
    );
  });

  group('사전 — 화면 문구가 번들 사전에 모두 있고, 변수와 한글이 바르다', () {
    final keys = {...engineKeys(), ...screenKeys()};
    String vars(String s) => (RegExp(
      r'\{[A-Za-z0-9_]+\}',
    ).allMatches(s).map((m) => m[0]!).toList()..sort()).join('|');
    // The web checks en · ja · zh · th · yue; zh-TW is bundled complete too.
    // id · ms are partial on the web as well (machine translation fills the
    // rest), so only the keys they have are checked.
    const complete = ['en', 'ja', 'zh', 'zh-TW', 'th', 'yue'];
    const partial = ['id', 'ms'];
    for (final locale in [...complete, ...partial]) {
      test(locale, () {
        final dict =
            (jsonDecode(File('assets/i18n/$locale.json').readAsStringSync())
                    as Map)
                .cast<String, Object?>();
        final missing = <String>[];
        for (final key in keys) {
          final value = dict[key];
          if (value is! String || value.isEmpty) {
            missing.add(key);
            continue;
          }
          expect(vars(value), vars(key), reason: '$locale: 변수 $key');
          expect(
            hangul.hasMatch(value),
            isFalse,
            reason: '$locale: 한글이 남음 $key → $value',
          );
        }
        if (complete.contains(locale)) {
          expect(missing, isEmpty, reason: '$locale: 빠진 키');
        } else {
          expect(missing.length < keys.length ~/ 10, isTrue);
        }
      });
    }
    test('번역 키가 300개를 넘고, 카드 사본에 출처 커밋이 있다', () {
      expect(keys.length, greaterThan(300));
      expect(screenKeys().length, greaterThan(150));
      expect(
        RegExp(r'^[0-9a-f]{40}$').hasMatch(rulesData.commit ?? ''),
        isTrue,
      );
      expect(rulesData.repo, 'OREUM-IT/jeju-overtoutism');
      expect(
        rulesData.cards.length >= 2 && rulesData.sources.isNotEmpty,
        isTrue,
      );
    });
  });
}
