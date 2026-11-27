/// ② 기획 점검 — 상대보전지역 · 렌터카 사업 등록
/// (client/features/rules/business-rules.ts).
library;

import '../../../i18n/msg.dart';
import 'conservation_plan.dart';
import 'data.dart';
import 'json.dart';
import 'udo_visit.dart' show Choice;
import 'verdict.dart';

const rentalCardId = 'jeju-rental-car-supply-control-2026-3044';

/// 「무엇을 점검하나요」.
const planTopics = [
  Choice('absolute', '절대보전지역 안의 기획', '시설 설치·프로그램'),
  Choice('relative', '상대보전지역 안의 기획', '건축·시설 설치'),
  Choice('rental', '렌터카 사업 등록', '신규등록·증차'),
];

class _Branch {
  const _Branch({
    required this.value,
    required this.summary,
    required this.items,
    required this.citations,
    this.questions = const [],
    this.permit = false,
  });
  final String value;
  final List<Msg> summary;
  final List<String> items;
  final List<Citation> citations;
  final List<String> questions;
  final bool permit;
}

// ── 상대보전지역 ─────────────────────────────────────────────
const relativeActivities = [
  Choice('public_trail', '국가·제주자치도의 등산로·산책로·공원시설 설치', '공공 시설'),
  Choice('museum', '박물관·미술관 건축', '건축'),
  Choice('income_building', '농림축수산업·숙박·판매용 2층 이하 건축물', '건축'),
  Choice('village_building', '취락지구·대지의 2층 이하 건축물', '건축'),
  Choice('farm_facility', '도로·배수로·농림축수산업 부수 시설 설치', '시설 설치'),
  Choice('logging', '수목 벌채·토석 채취', '벌채·채취'),
  Choice('tall_building', '3층 이상 건축물', '건축'),
  Choice('guided_program', '시설 없는 해설 탐방 프로그램', '프로그램'),
];

class RelativeInput {
  const RelativeInput({required this.activity, this.location = 'unknown'});
  final String activity;

  /// unknown | inside | outside.
  final String location;
}

const _permitItem = {
  'public_trail': 'E1',
  'museum': 'E3',
  'income_building': 'E4',
  'village_building': 'E5',
  'farm_facility': 'E6',
  'logging': 'E7',
};

_Branch _relativeBranch(RCard card, RelativeInput input) {
  final ban = ConservationCite.ban(card);
  if (input.location == 'outside') {
    return _Branch(
      value: V.notRestricted,
      items: const [],
      summary: const [
        Msg(
          '상대보전지역 밖이라면 이 카드의 행위제한은 적용되지 않아요. 절대·관리보전지역, 도립공원 같은 다른 규제는 보지 않았어요.',
        ),
      ],
      citations: [ban],
    );
  }
  final item = _permitItem[input.activity];
  if (item != null) {
    return _Branch(
      value: V.permit,
      items: [item],
      summary: const [Msg('상대보전지역에서 도지사의 허가를 받으면 할 수 있는 행위예요.')],
      citations: [
        ban,
        ConservationCite.permitClause(card),
        ConservationCite.exception(card, item),
      ],
      questions: ['판단 기준', if (item == 'E4') 'E4의', if (item == 'E7') '벌채'],
      permit: true,
    );
  }
  if (input.activity == 'tall_building') {
    num n = 0;
    for (final e in jml(card.permitExceptions?['items'])) {
      if (e['id'] == 'E9') n = jn(jm(e['detail'])?['item_count']) ?? 0;
    }
    return _Branch(
      value: V.check,
      items: const ['R1', 'E4', 'E5', 'E9'],
      summary: [
        Msg(
          '법률이 허가 대상으로 든 건축물은 2층 이하예요. 3층 이상은 조례가 정한 종류와 규모에 해당하는지 봐야 하는데, 조례의 {n}개 호는 이 화면이 규칙으로 옮기지 않았어요.',
          {'n': n},
        ),
      ],
      citations: [
        ban,
        ConservationCite.permitClause(card),
        ConservationCite.exception(card, 'E4'),
        ConservationCite.exception(card, 'E5'),
        ConservationCite.exception(card, 'E9'),
      ],
      permit: true,
    );
  }
  return _Branch(
    value: V.check,
    items: const ['R1'],
    summary: const [
      Msg(
        '시설을 설치하지 않는 탐방·해설 프로그램이 법률의 「이와 유사한 행위」에 드는지는 문언만으로 판단하지 않아요. 소관 부서 확인이 필요해요.',
      ),
    ],
    citations: [ban],
    questions: const ['유사한 행위'],
  );
}

CheckResult checkRelative(RelativeInput input, String today, [RCard? card]) {
  final c = card ?? rulesData.requireCard(relativeConservationCardId);
  final branch = _relativeBranch(c, input);
  final inArea = input.location != 'outside';
  final pp = c.permitProcedure;
  return CheckResult(
    kind: 'relative-conservation',
    card: cardRef(c),
    preliminary: Preliminary(
      value: branch.value,
      summary: branch.summary,
      items: branch.items,
      referenceOnly: false,
    ),
    finalVerdict: finalVerdict(
      c,
      branch.value,
      FinalContext(areaResolved: input.location != 'unknown'),
    ),
    premise: input.location == 'unknown'
        ? const Msg('그 위치가 상대보전지역 안이라면')
        : null,
    citations: uniqueCitations(branch.citations),
    alternatives: const [],
    proof: null,
    procedure: inArea && branch.permit && pp != null
        ? Procedure(
            authority: js(c.permitExceptions?['permit_authority']),
            steps: procedureSteps(pp),
            locator: js(pp['locator']),
            document: documentFor(c, js(pp['src'])),
          )
        : null,
    penalties: inArea ? penaltyViews(c) : const [],
    openQuestions: openQuestions(c, branch.questions),
    notes: input.location != 'unknown'
        ? const [Msg('위치는 입력한 값을 따랐어요. 구역 데이터로 확인하지 않았어요.')]
        : const [],
    related: const [],
    asOf: asOfCard(c, today),
    disclaimer: disclaimerMsg,
  );
}

// ── 렌터카 사업 ──────────────────────────────────────────────
const rentalActions = [
  Choice('new', '렌터카 사업 신규등록'),
  Choice('increase', '차량 증차', '증차를 수반하는 변경등록'),
  Choice('transfer_increase', '증차를 수반하는 양도·양수'),
  Choice('lift_vehicle', '관광약자 리프트차량 증차'),
  Choice('no_increase', '증차 없는 변경', '감차·대폐차 등'),
];

class RentalInput {
  const RentalInput({required this.date, required this.action});
  final String date;
  final String action;
}

_Branch _rentalBranch(RCard card, RentalInput input) {
  Citation cite(String id) {
    for (final r in card.restricted) {
      if (r['id'] == id) {
        return citation(
          card,
          id,
          '${js(r['scope']) ?? ''}: ${jsl(r['acts']).join(', ')}',
          r['quote'],
          r['locator'],
        );
      }
    }
    throw StateError('${card.cardId}: 제한 항목 $id이 없습니다');
  }

  final period = citation(
    card,
    '등록제한 기간',
    '${card.validFrom ?? '…'} ~ ${card.validUntil ?? '…'}',
    card.validity?['quote'],
    card.validity?['locator'],
  );
  switch (input.action) {
    case 'new':
      return _Branch(
        value: V.conflict,
        items: const ['R1'],
        summary: const [Msg('등록제한 기간에는 자동차대여사업의 신규등록이 제한돼요.')],
        citations: [cite('R1'), period],
        questions: const ['처분'],
      );
    case 'increase':
    case 'transfer_increase':
      return _Branch(
        value: V.conflict,
        items: const ['R2'],
        summary: const [Msg('등록제한 기간에는 증차와, 증차를 수반하는 양도·양수 신고가 제한돼요.')],
        citations: [cite('R2'), period],
        questions: const ['처분'],
      );
    case 'lift_vehicle':
      Json? ex;
      for (final e in jml(card.exceptions?['items'])) {
        if ((js(e['summary']) ?? '').contains('리프트')) {
          ex = e;
          break;
        }
      }
      return _Branch(
        value: V.check,
        items: const ['R2', '등록제한 예외'],
        summary: const [
          Msg(
            '보조금으로 구입을 지원한 관광약자 리프트차량의 증차는 정해진 대수 안에서 등록제한의 예외예요. 해당하는지는 소관 부서 확인이 필요해요.',
          ),
        ],
        citations: [
          cite('R2'),
          citation(
            card,
            '등록제한 예외',
            js(ex?['summary']) ?? '',
            ex?['quote'],
            card.exceptions?['locator'],
          ),
          period,
        ],
        questions: const ['예외의 세부 조건'],
      );
    default:
      return _Branch(
        value: V.notRestricted,
        items: const [],
        summary: const [Msg('이 공고가 제한하는 것은 신규등록과, 증차를 수반하는 변경등록이에요.')],
        citations: [cite('R1'), cite('R2')],
        questions: const ['수급조절계획 전체'],
      );
  }
}

CheckResult checkRental(RentalInput input, String today, [RCard? card]) {
  final c = card ?? rulesData.requireCard(rentalCardId);
  final branch = _rentalBranch(c, input);
  final supply = c.figures.isEmpty ? null : c.figures.first;
  final until = c.validUntil;
  final from = c.validFrom;
  return CheckResult(
    kind: 'rental-business',
    card: cardRef(c),
    preliminary: Preliminary(
      value: branch.value,
      summary: branch.summary,
      items: branch.items,
      referenceOnly:
          (until != null && input.date.compareTo(until) > 0) ||
          (from != null && input.date.compareTo(from) < 0),
    ),
    finalVerdict: finalVerdict(c, branch.value, FinalContext(date: input.date)),
    premise: null,
    citations: uniqueCitations([
      ...branch.citations,
      if (supply != null)
        citation(
          c,
          '적정 공급규모',
          '${js(supply['name']) ?? ''}: ${enNumber(jn(supply['value']) ?? 0)}${js(supply['unit']) ?? ''}',
          supply['quote'],
          c.validity?['locator'],
        ),
    ]),
    alternatives: const [],
    proof: null,
    procedure: null,
    penalties: const [],
    openQuestions: openQuestions(c, branch.questions),
    notes: const [],
    related: const [],
    asOf: asOfCard(c, today),
    disclaimer: disclaimerMsg,
  );
}
