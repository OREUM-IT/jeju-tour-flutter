/// ① 방문 전 체크 — 우도 밖의 장소: 오름 · 한라산 · 낚시 · 해루질
/// (client/features/rules/place-rules.ts). A place not in a card's list is
/// 「제한 대상 아님」 (not this card's target), never 「제한 없음」.
library;

import '../../../i18n/msg.dart';
import 'data.dart';
import 'json.dart';
import 'udo_visit.dart' show Choice;
import 'verdict.dart';

const oreumCardId = 'jeju-oreum-vehicle-cooking-camping-2026-140';
const restYearCardId = 'jeju-oreum-rest-year';
const hallasanCardId = 'hallasan-trail-reservation';
const fishingCardId = 'jeju-fishing-control-zones-2022-233';
const harvestCardId = 'jeju-non-fisher-harvest-restriction';
const harvestStandardsCardId = 'jeju-non-fisher-harvest-standards';

/// 목록에 없는 곳.
const otherPlace = 'other';

/// 「어디로 가나요」.
const visitPlaces = [
  Choice('udo', '우도', '차량 운행제한'),
  Choice('oreum', '오름', '차량 출입·취사·야영, 자연휴식년제'),
  Choice('hallasan', '한라산', '탐방예약제'),
  Choice('fishing', '바다 낚시', '낚시통제구역'),
  Choice('harvest', '해루질', '바닷가에서 수산물 채취'),
];

class _Branch {
  const _Branch({
    required this.value,
    required this.summary,
    required this.items,
    required this.citations,
    this.questions = const [],
    this.penalties = false,
    this.notes = const [],
  });
  final String value;
  final List<Msg> summary;
  final List<String> items;
  final List<Citation> citations;
  final List<String> questions;
  final bool penalties;
  final List<Object> notes;
}

Citation _restricted(RCard card, [String id = 'R1']) {
  for (final r in card.restricted) {
    if (r['id'] == id) {
      return citation(
        card,
        id,
        js(r['scope']) ?? '',
        r['quote'],
        r['locator'],
        js(r['src']),
      );
    }
  }
  throw StateError('${card.cardId}: 제한 항목 $id이 없습니다');
}

Citation _areaCite(RCard card) {
  final ta = card.targetArea;
  return citation(
    card,
    '대상 지역',
    js(ta?['value']) ?? '',
    ta?['quote'],
    ta?['locator'],
    js(ta?['src']),
  );
}

/// 카드의 예외는 몇 가지인지만 알린다.
List<Msg> _exceptionNote(RCard card) {
  final n = jl(card.exceptions?['items']).length;
  return n > 0
      ? [
          Msg('군사 목적, 영농 출입 등 예외가 {n}가지 있어요. 규제 카드에서 볼 수 있어요.', {'n': n}),
        ]
      : const [];
}

CheckResult _result(
  String kind,
  RCard card,
  _Branch branch,
  String today,
  FinalVerdict fin, [
  bool referenceOnly = false,
]) => CheckResult(
  kind: kind,
  card: cardRef(card),
  preliminary: Preliminary(
    value: branch.value,
    summary: branch.summary,
    items: branch.items,
    referenceOnly: referenceOnly,
  ),
  finalVerdict: fin,
  premise: null,
  citations: uniqueCitations(branch.citations),
  alternatives: const [],
  proof: null,
  procedure: null,
  penalties: branch.penalties ? penaltyViews(card) : const [],
  openQuestions: openQuestions(card, branch.questions),
  notes: branch.notes,
  related: const [],
  asOf: asOfCard(card, today),
  disclaimer: disclaimerMsg,
);

bool _outside(RCard card, String date) {
  final until = card.validUntil, from = card.validFrom;
  return (until != null && until.isNotEmpty && date.compareTo(until) > 0) ||
      (from != null && from.isNotEmpty && date.compareTo(from) < 0);
}

// ── 오름 ─────────────────────────────────────────────────────
const oreumActs = [
  Choice('walk', '걸어서 오르기'),
  Choice('vehicle', '차·오토바이로 오르기', '차마를 이용한 출입'),
  Choice('cook', '취사'),
  Choice('camp', '야영'),
];

class OreumCheckInput {
  const OreumCheckInput({
    required this.date,
    required this.oreum,
    required this.act,
    this.summit = false,
  });
  final String date;
  final String oreum;
  final String act;

  /// 정상부만 제한된 오름에서 정상부 봉우리까지 가는지.
  final bool summit;
}

/// 고를 수 있는 오름 — 제한 고시의 27곳과 휴식년제 카드의 오름 (가나다순).
List<String> oreumNames([RCard? acts, RCard? rest]) {
  final a = acts ?? rulesData.requireCard(oreumCardId);
  final r = rest ?? rulesData.requireCard(restYearCardId);
  final names = <String>{
    for (final x in jml(a.targetArea?['areas'])) js(x['name']) ?? '',
    for (final i in r.instances) js(i['name']) ?? '',
  }..remove('');
  return names.toList()..sort();
}

Json? _instance(RCard rest, String name) {
  for (final i in rest.instances) {
    if (i['name'] == name) return i;
  }
  return null;
}

/// 휴식년제 카드에서 정상부만 제한된 오름인지.
bool summitOnly(String oreum, [RCard? rest]) {
  final i = _instance(rest ?? rulesData.requireCard(restYearCardId), oreum);
  return i != null &&
      i['status'] != 'lifted' &&
      (js(i['method']) ?? '').contains('정상부');
}

_Branch _oreumActs(RCard card, OreumCheckInput input) {
  final areas = jml(card.targetArea?['areas']);
  Json? area;
  for (final a in areas) {
    if (a['name'] == input.oreum) area = a;
  }
  final n = areas.length;
  if (area == null) {
    return _Branch(
      value: V.notRestricted,
      items: const [],
      summary: [
        Msg('고시의 오름 {n}곳 목록에 없어요.', {'n': n}),
      ],
      citations: [_areaCite(card)],
    );
  }
  final row = citation(
    card,
    '대상 오름',
    '${js(area['name']) ?? ''} · ${js(area['location']) ?? ''}',
    area['quote'],
    card.targetArea?['locator'],
  );
  final citations = [_restricted(card), row];
  if (input.act == 'vehicle') {
    return _Branch(
      value: V.conflict,
      items: const ['R1'],
      summary: [
        Msg('고시의 오름 {n}곳 목록에 있어요. 차마를 이용한 출입은 제한돼요.', {'n': n}),
      ],
      citations: citations,
      penalties: true,
      notes: _exceptionNote(card),
    );
  }
  if (input.act == 'walk') {
    return _Branch(
      value: V.notRestricted,
      items: const ['R1'],
      summary: [
        Msg(
          '고시의 오름 {n}곳 목록에 있어요. 이 고시가 제한하는 것은 차마를 이용한 출입, 취사, 야영이에요. 걸어서 오르는 것은 이 고시의 제한 대상이 아니에요.',
          {'n': n},
        ),
      ],
      citations: citations,
    );
  }
  return _Branch(
    value: V.check,
    items: const ['R1'],
    summary: [
      Msg(
        '고시의 오름 {n}곳 목록에 있어요. 취사·야영이 차마를 이용한 경우에만 제한되는지, 걸어서 들어가 하는 것도 제한되는지 고시 문언이 분명하지 않아요.',
        {'n': n},
      ),
    ],
    citations: citations,
    questions: const ['걸어서 들어가'],
    penalties: true,
  );
}

/// 휴식년제는 오름마다 기간과 상태가 달라, 그 오름의 기간을 카드의 기간처럼
/// 놓고 최종 판정을 낸다.
CheckResult _oreumRestYear(RCard card, OreumCheckInput input, String today) {
  final instances = card.instances;
  final i = _instance(card, input.oreum);
  if (i == null) {
    final branch = _Branch(
      value: V.check,
      items: const ['R1'],
      summary: [
        Msg(
          '이 카드에 옮긴 휴식년제 고시 {n}건에 없는 오름이에요. 다른 오름의 고시는 카드에 없어 휴식년제 대상인지 판정하지 않아요.',
          {'n': instances.length},
        ),
      ],
      citations: [_restricted(card)],
      questions: const ['다른 오름의 고시'],
    );
    return _result(
      'oreum-rest-year',
      card,
      branch,
      today,
      finalVerdict(card, branch.value),
    );
  }
  final first = card.restricted.isEmpty ? null : card.restricted.first;
  final name = js(i['name']) ?? '';
  final row = citation(
    card,
    '대상 오름',
    '$name · ${js(i['method']) ?? ''}',
    i['quote'],
    first?['locator'],
    js(i['src']),
  );
  final lifted = i['status'] == 'lifted';
  final view = card.copyWith({
    'validity': {
      'valid_from': js(lifted ? i['lifted_on'] : i['valid_from']),
      'valid_until': js(i['valid_until']),
      'until': ?js(i['until']),
    },
    'enforcement_status': lifted ? 'in_force' : js(i['status']),
  });
  _Branch branch;
  if (lifted) {
    branch = _Branch(
      value: V.notRestricted,
      items: const [],
      summary: [
        Msg('자연휴식년제가 {date}부터 해제된 오름이에요.', {'date': js(i['lifted_on']) ?? '—'}),
      ],
      citations: [row],
    );
  } else if ((js(i['method']) ?? '').contains('정상부')) {
    branch = input.summit
        ? _Branch(
            value: V.conflict,
            items: const ['R1'],
            summary: const [Msg('정상부 봉우리는 자연휴식년제로 출입이 제한돼요.')],
            citations: [_restricted(card), row],
            penalties: true,
            notes: _exceptionNote(card),
          )
        : _Branch(
            value: V.notRestricted,
            items: const ['R1'],
            summary: const [
              Msg(
                '자연휴식년제로 출입이 제한되는 곳은 정상부 봉우리예요. 그 밖의 탐방로는 이 고시의 제한 대상이 아니에요.',
              ),
            ],
            citations: [_restricted(card), row],
          );
  } else {
    branch = _Branch(
      value: V.conflict,
      items: const ['R1'],
      summary: [
        Msg('자연휴식년제로 출입이 제한된 오름이에요({from} ~ {until}). 걸어서 오르는 것도 제한돼요.', {
          'from': js(i['valid_from']) ?? '…',
          'until': js(i['valid_until']) ?? '…',
        }),
      ],
      citations: [_restricted(card), row],
      penalties: true,
      notes: _exceptionNote(card),
      questions: ['$name의'],
    );
  }
  return _result(
    'oreum-rest-year',
    card,
    branch,
    today,
    finalVerdict(
      view,
      branch.value,
      FinalContext(date: input.date, dateLabel: '방문일'),
    ),
    _outside(view, input.date),
  );
}

/// 오름 한 곳을 두 카드로 본다 — [차마 출입·취사·야영 제한, 자연휴식년제].
List<CheckResult> checkOreum(
  OreumCheckInput input,
  String today, [
  RCard? acts,
  RCard? rest,
]) {
  final a = acts ?? rulesData.requireCard(oreumCardId);
  final r = rest ?? rulesData.requireCard(restYearCardId);
  final branch = _oreumActs(a, input);
  return [
    _result(
      'oreum-acts',
      a,
      branch,
      today,
      finalVerdict(
        a,
        branch.value,
        FinalContext(date: input.date, dateLabel: '방문일'),
      ),
      _outside(a, input.date),
    ),
    _oreumRestYear(r, input, today),
  ];
}

// ── 한라산 ───────────────────────────────────────────────────
const hallasanTrails = [
  Choice('seongpanak', '성판악 탐방로', '정상 구간'),
  Choice('gwaneumsa', '관음사 탐방로', '정상 구간'),
  Choice('other', '그 밖의 탐방로', '어리목·영실·돈내코 등'),
];
const _trailName = {'seongpanak': '성판악', 'gwaneumsa': '관음사'};

class HallasanInput {
  const HallasanInput({required this.date, required this.trail});
  final String date;
  final String trail;
}

CheckResult checkHallasan(HallasanInput input, String today, [RCard? card]) {
  final c = card ?? rulesData.requireCard(hallasanCardId);
  final since = Msg(
    '이 카드는 {date} 공고 기준이에요. 그 뒤의 운영 변경은 확인하지 못했어요. 지금의 대상 구간과 인원은 한라산탐방예약시스템에서 확인하세요.',
    {'date': js(c.source['published']) ?? '—'},
  );
  _Branch branch;
  if (input.trail == 'other') {
    branch = _Branch(
      value: V.notRestricted,
      items: const [],
      summary: const [
        Msg('탐방예약제의 대상은 성판악·관음사 탐방로의 정상 구간이에요. 그 밖의 탐방로는 이 공고의 대상이 아니에요.'),
      ],
      citations: [_areaCite(c)],
      notes: [since],
      questions: const ['다른 탐방로'],
    );
  } else {
    Json? figure;
    final prefix = _trailName[input.trail] ?? input.trail;
    for (final f in c.figures) {
      if ((js(f['name']) ?? '').startsWith(prefix)) {
        figure = f;
        break;
      }
    }
    final noShow = c.noShowRules;
    branch = _Branch(
      value: V.reservation,
      items: const ['R1'],
      summary: const [
        Msg('성판악·관음사 탐방로의 정상 구간은 탐방예약제 대상이에요. 예약한 사람만 정해진 인원 안에서 탐방할 수 있어요.'),
      ],
      citations: [
        _restricted(c),
        _areaCite(c),
        if (figure != null)
          citation(
            c,
            '수용인원',
            '${js(figure['name']) ?? ''}: ${enNumber(jn(figure['value']) ?? 0)}${js(figure['unit']) ?? ''}',
            figure['quote'],
            c.targetArea?['locator'],
          ),
      ],
      questions: const ['2022년 이후', '예약 없이'],
      notes: [
        since,
        for (final r in jml(noShow?['items']))
          OriginalNote(js(r['summary']) ?? '', js(noShow?['locator'])),
      ],
    );
  }
  return _result(
    'hallasan',
    c,
    branch,
    today,
    finalVerdict(
      c,
      branch.value,
      FinalContext(date: input.date, dateLabel: '방문일'),
    ),
    _outside(c, input.date),
  );
}

// ── 낚시 ─────────────────────────────────────────────────────
class FishingInput {
  const FishingInput({required this.date, required this.zone});
  final String date;
  final String zone;
}

/// 낚시통제구역의 이름 — 고시의 표에 적힌 순서 그대로.
List<String> fishingZones([RCard? card]) => [
  for (final a in jml(
    (card ?? rulesData.requireCard(fishingCardId)).targetArea?['areas'],
  ))
    js(a['name']) ?? '',
];

CheckResult checkFishing(FishingInput input, String today, [RCard? card]) {
  final c = card ?? rulesData.requireCard(fishingCardId);
  final areas = jml(c.targetArea?['areas']);
  Json? area;
  for (final a in areas) {
    if (a['name'] == input.zone) area = a;
  }
  const where = Msg(
    '고시는 지명으로만 적혀 있고 경계 좌표가 없어요. 가려는 곳이 통제구역 안인지는 현장 안내로 확인하세요.',
  );
  final branch = area != null
      ? _Branch(
          value: V.conflict,
          items: const ['R1'],
          summary: const [Msg('낚시통제구역이에요. 연중 낚시를 할 수 없어요.')],
          citations: [
            _restricted(c),
            citation(
              c,
              '통제구역',
              '${js(area['name']) ?? ''} · ${js(area['location']) ?? ''}',
              area['quote'],
              c.targetArea?['locator'],
            ),
          ],
          penalties: true,
          notes: const [where],
          questions: const ['정확한 범위'],
        )
      : _Branch(
          value: V.notRestricted,
          items: const [],
          summary: [
            Msg('낚시통제구역 {n}곳 목록에 없어요.', {'n': areas.length}),
          ],
          citations: [_areaCite(c)],
          notes: const [where],
          questions: const ['정확한 범위'],
        );
  return _result(
    'fishing',
    c,
    branch,
    today,
    finalVerdict(
      c,
      branch.value,
      FinalContext(date: input.date, dateLabel: '방문일'),
    ),
    _outside(c, input.date),
  );
}

// ── 해루질 ───────────────────────────────────────────────────
/// 폐지된 고시라 판정하지 않고, 폐지 사실과 지금 적용되는 법률 조문만 보인다.
CheckResult checkHarvest(String today, [RCard? card]) {
  final c = card ?? rulesData.requireCard(harvestCardId);
  final law = c.currentLaw;
  final repeal = c.repeal;
  final branch = _Branch(
    value: V.check,
    items: const ['폐지'],
    summary: [
      Msg('마을어장에서 비어업인의 포획·채취를 제한하던 제주도 고시는 {date}에 폐지됐어요.', {
        'date': js(c.validity?['repealed_on']) ?? '—',
      }),
      const Msg(
        '지금은 법률과 시행령이 정한 포획·채취 기준이 적용되는 것으로 읽혀요. 제주 조례로 달리 정했는지는 확인하지 못했어요.',
      ),
    ],
    citations: [
      citation(
        c,
        '폐지',
        js(repeal?['summary']) ?? '',
        repeal?['quote'],
        repeal?['locator'],
      ),
      for (final item in jml(law?['items']))
        citation(
          c,
          '현행 법률',
          js(item['summary']) ?? '',
          item['quote'],
          law?['locator'],
          js(law?['src']),
        ),
    ],
  );
  final standards = rulesData.getCard(harvestStandardsCardId);
  return _result(
    'harvest',
    c,
    branch,
    today,
    finalVerdict(c, branch.value),
  ).withRelated([
    if (standards != null)
      Related(
        id: standards.cardId,
        cardId: standards.cardId,
        name: standards.title,
        status: labelMsg(gradeLabel, standards.evidenceGrade),
        note: const Msg('지금 적용되는 포획·채취 기준(쓸 수 있는 어구와 장비)과 벌칙은 이 카드에 있어요.'),
      ),
  ]);
}
