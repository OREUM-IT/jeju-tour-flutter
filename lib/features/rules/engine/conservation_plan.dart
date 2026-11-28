/// ② 기획 점검 — 절대보전지역 카드 (client/features/rules/conservation-plan.ts).
/// The location cannot be resolved from the text, so unless the user says
/// they checked it the premise 「그 위치가 절대보전지역 안이라면」 is attached.
library;

import 'package:flutter/foundation.dart';

import '../../../i18n/msg.dart';
import 'data.dart';
import 'format.dart';
import 'json.dart';
import 'udo_visit.dart' show Choice;
import 'verdict.dart';

const activities = [
  Choice('trail', '산책로·탐방로 설치', '시설 설치'),
  Choice('deck', '탐방 데크·전망대 설치', '시설 설치'),
  Choice('monitoring', '학술 조사를 겸한 생태 모니터링', '조사·연구'),
  Choice('guided_program', '시설 없는 해설 탐방 프로그램', '프로그램'),
  Choice('beach_kiosk', '지정 해수욕장 안 개장기 임시 매점', '가설건축물'),
  Choice('park_lodging', '공원사업으로 숙박시설 설치', '건축'),
  Choice('coastal_building', '해안(공유수면)에 화장실·샤워실 외 건축물', '건축'),
];

const actors = [Choice('private', '민간 사업자·단체'), Choice('public', '국가·제주자치도')];

const locations = [
  Choice('unknown', '모름', '확인 전'),
  Choice('inside', '구역 안', '고시로 확인'),
  Choice('outside', '구역 밖', '고시로 확인'),
];

@immutable
class PlanInput {
  const PlanInput({
    this.activity = 'guided_program',
    this.actor = 'private',
    this.location = 'unknown',
  });
  final String activity;
  final String actor;
  final String location;

  PlanInput copyWith({String? activity, String? actor, String? location}) =>
      PlanInput(
        activity: activity ?? this.activity,
        actor: actor ?? this.actor,
        location: location ?? this.location,
      );
}

// ── 카드 항목 찾기 ───────────────────────────────────────────
Json _exception(RCard card, String id) {
  for (final e in jml(card.permitExceptions?['items'])) {
    if (e['id'] == id) return e;
  }
  throw StateError('${card.cardId}: 허가 예외 $id가 없습니다');
}

({Json item, String? src}) _ordinanceItem(RCard card, String no) {
  final detail = jm(_exception(card, 'E5')['detail']);
  for (final i in jml(detail?['items'])) {
    if (i['no'] == no) return (item: i, src: js(detail?['src']));
  }
  throw StateError('${card.cardId}: 조례 제6조 $no호가 없습니다');
}

abstract final class ConservationCite {
  static Citation ban(RCard card) {
    for (final r in card.restricted) {
      if (r['id'] == 'R1') {
        return citation(
          card,
          'R1',
          js(r['scope']) ?? '',
          r['quote'],
          r['locator'],
        );
      }
    }
    throw StateError('${card.cardId}: 제한 항목 R1이 없습니다');
  }

  static Citation permitClause(RCard card) {
    final pe = card.permitExceptions;
    return citation(
      card,
      '허가 단서',
      js(pe?['summary']) ?? '',
      pe?['quote'],
      pe?['locator'],
    );
  }

  static Citation exception(RCard card, String id) {
    final e = _exception(card, id);
    return citation(card, id, js(e['summary']) ?? '', e['quote'], e['locator']);
  }

  static Citation ordinance(RCard card, String no) {
    final (:item, :src) = _ordinanceItem(card, no);
    final id = '조례 제6조${itemNo(no)}';
    return citation(
      card,
      id,
      js(item['summary']) ?? '',
      item['quote'],
      id,
      src,
    );
  }

  static Citation ordinancePeriod(RCard card, String no) {
    final (:item, :src) = _ordinanceItem(card, no);
    final id = '조례 제6조${itemNo(no)}';
    final period = jm(item['period']);
    if (period == null) {
      throw StateError('${card.cardId}: 조례 제6조 $no호에 기간이 없습니다');
    }
    return citation(
      card,
      '$id 기간',
      js(period['summary']) ?? '',
      period['quote'],
      id,
      src,
    );
  }
}

class _Branch {
  const _Branch({
    required this.value,
    required this.summary,
    required this.items,
    required this.citations,
    this.questions = const [],
    this.permit = false,
    this.facility = false,
  });
  final String value;
  final List<Msg> summary;
  final List<String> items;
  final List<Citation> citations;
  final List<String> questions;
  final bool permit;
  final bool facility;
}

const _notPermittable = Msg(
  '그 호로는 허가를 받을 수 없다는 뜻이에요. 다른 호나 다른 법령으로 가능한지는 따로 봐야 해요.',
);

_Branch _privateFacility(RCard card, String what) => _Branch(
  value: V.check,
  items: const ['E1', '조례 제6조제11호', '조례 제6조제18호'],
  summary: [
    const Msg('법률의 허가 예외는 국가 또는 제주자치도가 시행하는 경우예요.'),
    what == '산책로·탐방로'
        ? const Msg(
            '민간이 산책로·탐방로를 설치하는 것은 조례의 자연환경보전·이용시설이나 숲길 등에 관한 호에 해당하면 허가 대상일 수 있지만, 그 호가 인용하는 법령에서 누가 설치할 수 있는지는 읽지 않았어요.',
          )
        : const Msg(
            '민간이 탐방 데크·전망대를 설치하는 것은 조례의 자연환경보전·이용시설이나 숲길 등에 관한 호에 해당하면 허가 대상일 수 있지만, 그 호가 인용하는 법령에서 누가 설치할 수 있는지는 읽지 않았어요.',
          ),
  ],
  citations: [
    ConservationCite.ban(card),
    ConservationCite.permitClause(card),
    ConservationCite.exception(card, 'E1'),
    ConservationCite.ordinance(card, '11'),
    ConservationCite.ordinance(card, '18'),
  ],
  questions: const ['인용하는 개별 법령'],
  permit: true,
  facility: true,
);

_Branch _planBranch(RCard card, PlanInput input) {
  if (input.location == 'outside') {
    return _Branch(
      value: V.notRestricted,
      items: const [],
      summary: const [
        Msg(
          '절대보전지역 밖이라면 이 카드의 행위제한은 적용되지 않아요. 상대·관리보전지역, 도립공원, 천연기념물 같은 다른 규제는 보지 않았어요.',
        ),
      ],
      citations: [ConservationCite.ban(card)],
    );
  }
  switch (input.activity) {
    case 'trail':
      if (input.actor == 'public') {
        return _Branch(
          value: V.permit,
          items: const ['E1'],
          summary: const [
            Msg('국가 또는 제주자치도가 시행하는 등산로·산책로 설치는 도지사의 허가를 받으면 할 수 있어요.'),
          ],
          citations: [
            ConservationCite.ban(card),
            ConservationCite.permitClause(card),
            ConservationCite.exception(card, 'E1'),
          ],
          questions: const ['판단 기준'],
          permit: true,
          facility: true,
        );
      }
      return _privateFacility(card, '산책로·탐방로');
    case 'deck':
      if (input.actor == 'public') {
        return _Branch(
          value: V.check,
          items: const ['E1', '조례 제6조제11호'],
          summary: const [
            Msg(
              '국가 또는 제주자치도가 시행하는 등산로, 산책로, 정자, 공원시설 등의 설치는 허가 대상이에요. 탐방 데크·전망대가 그 시설에 드는지는 문언만으로 정하지 않아요. 조례의 자연환경보전·이용시설 호도 함께 봐야 해요.',
            ),
          ],
          citations: [
            ConservationCite.ban(card),
            ConservationCite.permitClause(card),
            ConservationCite.exception(card, 'E1'),
            ConservationCite.ordinance(card, '11'),
          ],
          questions: const ['인용하는 개별 법령'],
          permit: true,
          facility: true,
        );
      }
      return _privateFacility(card, '탐방 데크·전망대');
    case 'monitoring':
      return _Branch(
        value: V.permit,
        items: const ['E3'],
        summary: const [Msg('학술적 조사·연구를 목적으로 하는 행위는 도지사의 허가를 받으면 할 수 있어요.')],
        citations: [
          ConservationCite.ban(card),
          ConservationCite.permitClause(card),
          ConservationCite.exception(card, 'E3'),
        ],
        questions: const ['판단 기준'],
        permit: true,
      );
    case 'guided_program':
      return _Branch(
        value: V.check,
        items: const ['R1'],
        summary: const [
          Msg(
            '조례의 허가 대상 39개 호는 모두 시설 설치나 사업 시행에 관한 것으로 읽었어요. 시설을 설치하지 않는 탐방·해설 프로그램을 직접 다루는 호는 찾지 못했고, 법률의 「이와 유사한 행위」에 드는지도 문언만으로 판단하지 않아요. 소관 부서 확인이 필요해요.',
          ),
        ],
        citations: [ConservationCite.ban(card)],
        questions: const ['유사한 행위', '탐방·해설'],
      );
    case 'beach_kiosk':
      return _Branch(
        value: V.permit,
        items: const ['조례 제6조제27호'],
        summary: const [
          Msg(
            '지정 해수욕장 구역 안에서 개장 전 10일부터 폐장 후 10일까지 음식점·소매점용 가설건축물을 두는 것은 도지사의 허가를 받으면 할 수 있어요.',
          ),
        ],
        citations: [
          ConservationCite.ban(card),
          ConservationCite.permitClause(card),
          ConservationCite.ordinance(card, '27'),
          ConservationCite.ordinancePeriod(card, '27'),
        ],
        questions: const ['판단 기준', '인용하는 개별 법령'],
        permit: true,
        facility: true,
      );
    case 'park_lodging':
      return _Branch(
        value: V.notPermittable,
        items: const ['조례 제6조제7호'],
        summary: const [
          Msg('공원조성계획에 따른 공원사업은 허가 대상이지만 숙박시설은 제외돼요.'),
          _notPermittable,
        ],
        citations: [
          ConservationCite.ban(card),
          ConservationCite.ordinance(card, '7'),
        ],
        facility: true,
      );
    default:
      return _Branch(
        value: V.notPermittable,
        items: const ['조례 제6조제33호'],
        summary: const [
          Msg('공유수면의 점용·사용허가를 받은 행위는 허가 대상이지만 화장실·샤워실 외의 건축물은 제외돼요.'),
          _notPermittable,
        ],
        citations: [
          ConservationCite.ban(card),
          ConservationCite.ordinance(card, '33'),
        ],
        facility: true,
      );
  }
}

/// 우도 기획에서 함께 볼 규제 — 이 화면에서는 판정하지 않는다.
List<Related> _relatedFor(String activity) {
  final out = <Related>[];
  final relative = rulesData.getCard(relativeConservationCardId);
  if (relative != null) {
    final area = jn(
      jm(jm(relative.targetArea?['designated_areas'])?['udo'])?['relative_m2'],
    );
    out.add(
      Related(
        id: relative.cardId,
        cardId: relative.cardId,
        name: relative.title,
        status: labelMsg(gradeLabel, relative.evidenceGrade),
        note: area != null
            ? Msg('우도면의 상대보전지역({area})은 허가 범위가 달라요. 이 화면은 절대보전지역 카드로만 판정해요.', {
                'area': m2(area),
              })
            : const Msg('상대보전지역은 허가 범위가 달라요. 이 화면은 절대보전지역 카드로만 판정해요.'),
      ),
    );
  }
  final ids = [
    'N02',
    'N03',
    if (activity == 'beach_kiosk' || activity == 'coastal_building') 'L17',
  ];
  for (final id in ids) {
    final row = rulesData.getSource(id);
    if (row != null) {
      out.add(
        Related(
          id: js(row['id']) ?? id,
          name: js(row['name']) ?? '',
          status: labelMsg(checkStatusLabel, js(row['check_status'])),
          note: OriginalNote(js(row['udo_relevance']) ?? ''),
        ),
      );
    }
  }
  return out;
}

List<ProcedureStep> procedureSteps(Json? pp) => [
  for (final (label, key) in const [
    ('신청', 'application'),
    ('처리', 'processing'),
    ('불허가', 'refusal'),
  ])
    if (jm(pp?[key]) case final step?)
      ProcedureStep(Msg(label), js(step['summary']) ?? '', js(step['quote'])),
];

CheckResult checkPlan(PlanInput input, String today, [RCard? card]) {
  final c = card ?? rulesData.requireCard(conservationCardId);
  final branch = _planBranch(c, input);
  final fin = finalVerdict(
    c,
    branch.value,
    FinalContext(areaResolved: input.location != 'unknown'),
  );
  final inArea = input.location != 'outside';
  final pp = c.permitProcedure;
  final notes = <Object>[];
  if (input.location != 'unknown') {
    notes.add(const Msg('위치는 입력한 값을 따랐어요. 구역 데이터로 확인하지 않았어요.'));
  }
  final gf = c.grandfathering;
  final gfSummary = js(gf?['summary']);
  if (inArea && branch.facility && gfSummary != null && gfSummary.isNotEmpty) {
    notes.add(OriginalNote(gfSummary, js(gf?['locator'])));
  }
  return CheckResult(
    kind: 'conservation-plan',
    card: cardRef(c),
    preliminary: Preliminary(
      value: branch.value,
      summary: branch.summary,
      items: branch.items,
      referenceOnly: false,
    ),
    finalVerdict: fin,
    premise: input.location == 'unknown'
        ? const Msg('그 위치가 절대보전지역 안이라면')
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
    openQuestions: openQuestions(c, [
      ...branch.questions,
      if (inArea) ...['필지', '우도에 절대보전지역'],
    ]),
    notes: notes,
    related: inArea ? _relatedFor(input.activity) : const [],
    asOf: asOfCard(c, today),
    disclaimer: disclaimerMsg,
  );
}
