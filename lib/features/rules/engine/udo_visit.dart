/// ① 방문 전 체크 — 우도 차량 운행제한 카드(제주특별자치도 공고 제2026-715호)
/// (client/features/rules/udo-visit.ts). Only what follows from the card's
/// wording is decided; anything else is 「확인 필요」.
library;

import 'package:flutter/foundation.dart';

import '../../../i18n/msg.dart';
import 'data.dart';
import 'json.dart';
import 'verdict.dart';

/// A radio/checkbox option (label and hint are i18n keys).
class Choice {
  const Choice(this.value, this.label, [this.hint]);
  final String value;
  final String label;
  final String? hint;
}

/// 메모의 첫 문장 — 「. 」 앞까지(마침표 포함).
String firstSentence(String text) {
  final i = text.indexOf('. ');
  return i > 0 ? text.substring(0, i + 1) : text;
}

const visitModes = [
  Choice('rental_car', '렌터카', '자동차 대여사업용 자동차'),
  Choice('charter_bus', '전세버스', '전세버스 운송사업용 자동차'),
  Choice('own_car', '내 차', '본인 소유 자가용'),
  Choice('udo_rental', '우도에서 빌리는 이동수단', '킥보드·스쿠터·자전거 등'),
  Choice('no_vehicle', '차 없이 들어가기', '걷기·도항선만'),
];

const fuels = [
  Choice('combustion', '내연기관', '휘발유·경유·LPG'),
  Choice('hybrid', '하이브리드'),
  Choice('electric', '전기'),
  Choice('hydrogen', '수소'),
];

const operators = [
  Choice('outside', '우도 밖', '제주 본섬 등'),
  Choice('udo', '우도면', '우도에 차고지'),
  Choice('unknown', '모름', '업체에 확인 전'),
];

const udoRentals = [
  Choice('bicycle', '자전거'),
  Choice('e_bicycle', '전기자전거'),
  Choice('pm', '전동킥보드 등 개인형 이동장치'),
  Choice('moped', '원동기장치자전거(소형 스쿠터 등)'),
  Choice('e_motorcycle', '전기 이륜자동차(사용신고함)'),
  Choice('motorcycle', '그 밖의 이륜자동차'),
];

/// 교통약자(P1)의 대상 — keyword 로 카드의 인용문을 찾는다.
const companions = [
  (value: 'age65', label: '65세 이상', keyword: '65세 이상'),
  (value: 'child7', label: '7세 이하 취학 전 아동', keyword: '7세 이하'),
  (value: 'pregnant', label: '임신부', keyword: '임신부'),
  (value: 'severe_disability', label: '장애의 정도가 심한 장애인', keyword: '장애의 정도가 심한'),
  (value: 'wheelchair', label: '일시적으로 휠체어를 이용하는 사람', keyword: '휠체어'),
];

@immutable
class VisitInput {
  const VisitInput({
    required this.date,
    this.mode = 'rental_car',
    this.fuel = 'combustion',
    this.operator = 'outside',
    this.seats,
    this.rental,
    this.companions = const [],
    this.stay = false,
    this.longTerm = false,
    this.approval = false,
  });
  final String date;
  final String mode;
  final String fuel;
  final String operator;
  final num? seats;
  final String? rental;
  final List<String> companions;

  /// P3 우도면 내 숙박시설 이용.
  final bool stay;

  /// P2 제주도민 · 우도면 사업장 등록자의 6개월 이상 장기 대여.
  final bool longTerm;

  /// P4 도지사(또는 시장) 승인.
  final bool approval;

  VisitInput copyWith({
    String? date,
    String? mode,
    String? fuel,
    String? operator,
    num? seats,
    String? rental,
    List<String>? companions,
    bool? stay,
    bool? longTerm,
    bool? approval,
  }) => VisitInput(
    date: date ?? this.date,
    mode: mode ?? this.mode,
    fuel: fuel ?? this.fuel,
    operator: operator ?? this.operator,
    seats: seats ?? this.seats,
    rental: rental ?? this.rental,
    companions: companions ?? this.companions,
    stay: stay ?? this.stay,
    longTerm: longTerm ?? this.longTerm,
    approval: approval ?? this.approval,
  );
}

// ── 카드 항목 찾기 ───────────────────────────────────────────
Json _restrictedItem(RCard card, String id) {
  for (final r in card.restricted) {
    if (r['id'] == id) return r;
  }
  throw StateError('${card.cardId}: 제한 항목 $id가 없습니다');
}

({Json parent, Json cond}) _condition(RCard card, String id) {
  for (final parent in card.restricted) {
    for (final c in jml(parent['conditions'])) {
      if (c['id'] == id) return (parent: parent, cond: c);
    }
  }
  throw StateError('${card.cardId}: 세부 조건 $id가 없습니다');
}

Json? _permittedItem(RCard card, String id) {
  for (final p in jml(card.permittedEntry?['items'])) {
    if (p['id'] == id) return p;
  }
  return null;
}

/// udoCite — citations into the Udo card.
abstract final class UdoCite {
  static Citation scope(RCard card, String id) {
    final r = _restrictedItem(card, id);
    return citation(card, id, js(r['scope']) ?? '', r['quote'], r['locator']);
  }

  static Citation cond(RCard card, String id) {
    final (:parent, :cond) = _condition(card, id);
    return citation(
      card,
      id,
      js(cond['summary']) ?? '',
      cond['quote'],
      parent['locator'],
    );
  }

  static Citation exclusion(RCard card, String id) {
    final (:parent, :cond) = _condition(card, id);
    final ex = jml(cond['exclusions']);
    if (ex.isEmpty) throw StateError('${card.cardId}: $id에 단서가 없습니다');
    return citation(
      card,
      '$id 단서',
      js(ex.first['summary']) ?? '',
      ex.first['quote'],
      parent['locator'],
    );
  }

  static Citation definition(RCard card, String id) {
    final (:parent, :cond) = _condition(card, id);
    final defs = jml(cond['definitions']);
    if (defs.isEmpty) throw StateError('${card.cardId}: $id에 정의가 없습니다');
    final d = defs.first;
    return citation(
      card,
      '$id 정의',
      '${js(d['term']) ?? ''}: ${js(d['summary']) ?? ''}',
      d['quote'],
      parent['locator'],
    );
  }

  static Citation permitted(RCard card, String id) {
    final p = _permittedItem(card, id);
    if (p == null) throw StateError('${card.cardId}: 반입 허용 항목 $id가 없습니다');
    return citation(
      card,
      id,
      js(p['summary']) ?? '',
      p['quote'],
      card.permittedEntry?['locator'],
    );
  }

  static Citation? who(RCard card, String keyword) {
    final p1 = _permittedItem(card, 'P1');
    for (final w in jml(p1?['who'])) {
      final quote = js(w['quote']) ?? '';
      final summary = js(w['summary']) ?? '';
      if (quote.contains(keyword) || summary.contains(keyword)) {
        return citation(
          card,
          'P1',
          summary,
          w['quote'],
          card.permittedEntry?['locator'],
        );
      }
    }
    return null;
  }
}

// ── 판정 ─────────────────────────────────────────────────────
class _Branch {
  const _Branch({
    required this.value,
    required this.summary,
    required this.items,
    required this.citations,
    this.alternatives = const [],
    this.questions = const [],
    this.proof = false,
    this.penalties = false,
    this.notes = const [],
  });
  final String value;
  final List<Msg> summary;
  final List<String> items;
  final List<Citation> citations;
  final List<Alternative> alternatives;
  final List<String> questions;
  final bool proof;
  final bool penalties;
  final List<Msg> notes;
}

const _exceptionLabel = {
  'P1': '교통약자 이용',
  'P2': '도민·우도 사업장 등록자의 6개월 이상 장기 대여',
  'P3': '우도 숙박시설 이용',
  'P4': '도지사 인정',
};

({List<String> ids, List<Msg> labels, List<Citation> citations}) _exceptionsFor(
  RCard card,
  VisitInput input,
) {
  final ids = <String>[];
  final citations = <Citation>[];
  if (input.companions.isNotEmpty) {
    ids.add('P1');
    citations.add(UdoCite.permitted(card, 'P1'));
    for (final value in input.companions) {
      String? keyword;
      for (final c in companions) {
        if (c.value == value) keyword = c.keyword;
      }
      final who = keyword != null ? UdoCite.who(card, keyword) : null;
      if (who != null) citations.add(who);
    }
    if (input.companions.any((c) => c != 'child7')) {
      final family = UdoCite.who(card, '동반하는 가족');
      if (family != null) citations.add(family);
    }
  }
  if (input.longTerm) {
    ids.add('P2');
    citations.add(UdoCite.permitted(card, 'P2'));
  }
  if (input.stay) {
    ids.add('P3');
    citations.add(UdoCite.permitted(card, 'P3'));
  }
  if (input.approval) {
    ids.add('P4');
    citations.add(UdoCite.permitted(card, 'P4'));
  }
  return (
    ids: ids,
    labels: [for (final id in ids) Msg(_exceptionLabel[id]!)],
    citations: citations,
  );
}

_Branch _udoOperatorBranch(RCard card, String what) => _Branch(
  value: V.check,
  items: const ['R1-가', 'R1-나'],
  summary: [
    what == '렌터카'
        ? const Msg(
            '우도면에 차고지를 둔 업체의 렌터카는 공고일에 이미 영업하던 업체의 기존 차량이면 제외되고, 공고일 이후 새로 차고지를 둔 업체의 차량이나 증차한 차량은 제한돼요. 어느 쪽인지 업체에 확인하세요.',
          )
        : const Msg(
            '우도면에 차고지를 둔 운송사의 전세버스는 공고일에 이미 영업하던 운송사의 기존 차량이면 제외되고, 공고일 이후 새로 차고지를 둔 운송사의 차량이나 증차한 차량은 제한돼요. 어느 쪽인지 운송사에 확인하세요.',
          ),
  ],
  citations: [
    UdoCite.cond(card, 'R1-가'),
    UdoCite.exclusion(card, 'R1-가'),
    UdoCite.cond(card, 'R1-나'),
  ],
  questions: const ['공고일', '과태료'],
  penalties: true,
);

_Branch _unknownOperatorBranch(RCard card) => _Branch(
  value: V.check,
  items: const ['R1-가', 'R1-나', 'R1-다'],
  summary: const [
    Msg('업체의 본거지·차고지가 우도 밖인지 우도면인지에 따라 제한 조건이 달라요. 업체 위치를 골라 주세요.'),
  ],
  citations: [
    UdoCite.cond(card, 'R1-다'),
    UdoCite.cond(card, 'R1-가'),
    UdoCite.cond(card, 'R1-나'),
  ],
  questions: const ['공고일'],
  penalties: true,
);

_Branch _rentalCar(RCard card, VisitInput input) {
  final lowEmission = input.fuel == 'electric' || input.fuel == 'hydrogen';
  if (input.operator == 'outside' && lowEmission) {
    return _Branch(
      value: V.notRestricted,
      items: const ['R1-다 단서'],
      summary: [
        input.fuel == 'electric'
            ? const Msg('우도 밖 업체의 렌터카라도 전기차는 제1종 저공해자동차라서 제한에서 제외돼요.')
            : const Msg('우도 밖 업체의 렌터카라도 수소차는 제1종 저공해자동차라서 제한에서 제외돼요.'),
      ],
      citations: [
        UdoCite.cond(card, 'R1-다'),
        UdoCite.exclusion(card, 'R1-다'),
        UdoCite.definition(card, 'R1-다'),
      ],
    );
  }
  final exceptions = _exceptionsFor(card, input);
  if (exceptions.ids.isNotEmpty) {
    final outside = input.operator == 'outside';
    return _Branch(
      value: V.allowed,
      items: [if (outside) 'R1-다', ...exceptions.ids],
      summary: [
        outside
            ? Msg('우도 밖 업체의 렌터카는 제한 대상이지만 {exceptions}에 해당해 반입이 허용돼요.', {
                'exceptions': exceptions.labels,
              })
            : Msg(
                '업체에 따라 제한 대상인지가 달라지지만, 제한 대상이더라도 {exceptions}에 해당해 반입이 허용돼요.',
                {'exceptions': exceptions.labels},
              ),
        const Msg('신분증이나 증명 서류를 보여 줘야 해요.'),
      ],
      citations: [
        if (outside) UdoCite.cond(card, 'R1-다'),
        ...exceptions.citations,
      ],
      proof: true,
    );
  }
  if (input.operator == 'udo') return _udoOperatorBranch(card, '렌터카');
  if (input.operator == 'unknown') return _unknownOperatorBranch(card);
  return _Branch(
    value: V.conflict,
    items: const ['R1-다'],
    summary: input.fuel == 'hybrid'
        ? const [
            Msg('우도 밖에 본거지·차고지를 둔 업체의 하이브리드 렌터카는 제한 대상이에요.'),
            Msg('하이브리드 차는 카드의 제1종 저공해자동차 정의(전기·태양광·수소전기)에 들지 않아요.'),
          ]
        : const [Msg('우도 밖에 본거지·차고지를 둔 업체의 휘발유·경유·LPG 렌터카는 제한 대상이에요.')],
    citations: [
      UdoCite.scope(card, 'R1'),
      UdoCite.cond(card, 'R1-다'),
      UdoCite.definition(card, 'R1-다'),
    ],
    alternatives: const [
      Alternative('R1-다 단서', Msg('전기·수소 렌터카(제1종 저공해자동차)는 제외돼요.')),
      Alternative('P3', Msg('우도면 안 숙박시설을 이용하면 반입이 허용돼요. 증빙이 필요해요.')),
      Alternative(
        'P1',
        Msg('65세 이상, 임신부, 7세 이하 아동 동반 등 교통약자와 함께라면 반입이 허용돼요. 증빙이 필요해요.'),
      ),
    ],
    questions: const ['과태료'],
    penalties: true,
  );
}

_Branch _charterBus(RCard card, VisitInput input) {
  if (input.operator == 'udo') return _udoOperatorBranch(card, '전세버스');
  if (input.operator == 'unknown') return _unknownOperatorBranch(card);
  final seats = input.seats ?? 0;
  if (seats == 16) {
    return _Branch(
      value: V.notRestricted,
      items: const ['R1-다 단서'],
      summary: const [Msg('우도 밖 운송사의 전세버스라도 승차정원이 16인승인 자동차는 제한에서 제외돼요.')],
      citations: [UdoCite.cond(card, 'R1-다'), UdoCite.exclusion(card, 'R1-다')],
    );
  }
  if (seats < 16) {
    return _Branch(
      value: V.check,
      items: const ['R1-다', 'R1-다 단서'],
      summary: [
        Msg('제외 문언은 「승차정원이 16인승인 자동차」예요. {seats}인승이 여기에 드는지는 문언만으로 판단하지 않아요.', {
          'seats': seats,
        }),
      ],
      citations: [UdoCite.cond(card, 'R1-다'), UdoCite.exclusion(card, 'R1-다')],
      questions: const ['16인승'],
      penalties: true,
    );
  }
  return _Branch(
    value: V.conflict,
    items: const ['R1-다'],
    summary: [
      Msg(
        '우도 밖에 본거지·차고지를 둔 운송사의 {seats}인승 전세버스는 제한 대상이에요. 제외되는 전세버스는 승차정원이 16인승인 자동차예요.',
        {'seats': seats},
      ),
    ],
    citations: [
      UdoCite.scope(card, 'R1'),
      UdoCite.cond(card, 'R1-다'),
      UdoCite.exclusion(card, 'R1-다'),
    ],
    alternatives: const [Alternative('R1-다 단서', Msg('승차정원 16인승 전세버스는 제외돼요.'))],
    questions: const ['과태료'],
    penalties: true,
  );
}

_Branch _udoRental(RCard card, VisitInput input) {
  switch (input.rental) {
    case 'bicycle':
      return _Branch(
        value: V.notRestricted,
        items: const ['R2-나 단서'],
        summary: const [Msg('우도면 안에서 빌려 타는 이동수단 가운데 자전거로 분류되는 것은 제한에서 제외돼요.')],
        citations: [UdoCite.scope(card, 'R2'), UdoCite.exclusion(card, 'R2-나')],
      );
    case 'e_bicycle':
      return _Branch(
        value: V.check,
        items: const ['R2-나', 'R2-나 단서'],
        summary: const [
          Msg(
            '자전거로 분류되는 이동수단은 제외돼요. 그 전기자전거가 자전거로 분류되는지는 카드에 기준이 없어 대여 업체에 확인해야 해요.',
          ),
        ],
        citations: [
          UdoCite.scope(card, 'R2'),
          UdoCite.cond(card, 'R2-나'),
          UdoCite.exclusion(card, 'R2-나'),
        ],
        penalties: true,
      );
    case 'pm':
    case 'moped':
      return _Branch(
        value: V.conflict,
        items: const ['R2-나'],
        summary: [
          input.rental == 'pm'
              ? const Msg('우도면 안에서 대여 목적으로 운행하는 개인형 이동장치(전동킥보드 등)는 제한 대상이에요.')
              : const Msg('우도면 안에서 대여 목적으로 운행하는 원동기장치자전거는 제한 대상이에요.'),
        ],
        citations: [UdoCite.scope(card, 'R2'), UdoCite.cond(card, 'R2-나')],
        alternatives: const [
          Alternative('R2-나 단서', Msg('자전거로 분류되는 이동수단은 제외돼요.')),
          Alternative('R2-다 단서', Msg('전기를 동력원으로 하고 사용신고를 한 이륜자동차는 제외돼요.')),
        ],
        questions: const ['과태료'],
        penalties: true,
      );
    case 'e_motorcycle':
      return _Branch(
        value: V.notRestricted,
        items: const ['R2-다 단서'],
        summary: const [
          Msg(
            '전기를 동력원으로 하고 사용신고를 한 이륜자동차는 제한에서 제외돼요. 사용신고를 했으므로 사용신고를 하지 않은 이륜자동차의 제한에도 들지 않아요.',
          ),
        ],
        citations: [
          UdoCite.scope(card, 'R2'),
          UdoCite.exclusion(card, 'R2-다'),
          UdoCite.cond(card, 'R2-가'),
        ],
      );
    default:
      return _Branch(
        value: V.check,
        items: const ['R2-가', 'R2-다'],
        summary: const [
          Msg(
            '사용신고를 하지 않은 이륜자동차와 공고일 이후 신규 등록·운행하는 이륜자동차는 제한돼요. 사용신고 여부와 등록 시점을 대여 업체에 확인하세요.',
          ),
        ],
        citations: [
          UdoCite.scope(card, 'R2'),
          UdoCite.cond(card, 'R2-가'),
          UdoCite.cond(card, 'R2-다'),
        ],
        questions: const ['공고일', '과태료'],
        penalties: true,
      );
  }
}

_Branch _branchFor(RCard card, VisitInput input) {
  switch (input.mode) {
    case 'rental_car':
      return _rentalCar(card, input);
    case 'charter_bus':
      return _charterBus(card, input);
    case 'udo_rental':
      return _udoRental(card, input);
    case 'own_car':
      return _Branch(
        value: V.notRestricted,
        items: const [],
        summary: const [
          Msg('이 공고가 제한하는 자동차는 전세버스 운송사업용과 자동차 대여사업용이에요. 본인 소유 자가용은 여기에 없어요.'),
          Msg('다른 규제는 확인하지 않았어요.'),
        ],
        citations: [UdoCite.scope(card, 'R1'), UdoCite.scope(card, 'R3')],
        notes: const [Msg('의무보험에 가입하지 않아 도로에서 운행할 수 없는 자동차는 차종과 관계없이 제한돼요.')],
      );
    default:
      return _Branch(
        value: V.notRestricted,
        items: const [],
        summary: const [
          Msg(
            '이 공고는 일부 자동차와 우도 안 대여 이동수단의 운행을 제한해요. 운전하지 않고 들어가는 방문객은 제한 대상에 없어요.',
          ),
          Msg('다른 규제는 확인하지 않았어요.'),
        ],
        citations: [UdoCite.scope(card, 'R1'), UdoCite.scope(card, 'R2')],
      );
  }
}

/// 입력에 빠진 값 — 판정하기 전에 화면이 알린다. [mode] '' = not chosen.
List<Msg> visitInputIssues({
  required String? mode,
  num? seats,
  String? rental,
}) {
  final issues = <Msg>[];
  if (mode == null || mode.isEmpty) issues.add(const Msg('이동수단을 고르세요.'));
  final s = seats;
  final validSeats =
      s != null && s.isFinite && s == s.truncate() && s >= 1 && s <= 100;
  if (mode == 'charter_bus' && !validSeats) {
    issues.add(const Msg('승차정원은 1~100 사이의 정수로 입력하세요.'));
  }
  if (mode == 'udo_rental' && (rental == null || rental.isEmpty)) {
    issues.add(const Msg('우도에서 빌릴 이동수단을 고르세요.'));
  }
  return issues;
}

CheckResult checkVisit(VisitInput input, String today, [RCard? card]) {
  final c = card ?? rulesData.requireCard(udoVehicleCardId);
  final branch = _branchFor(c, input);
  final from = c.validFrom;
  final until = c.validUntil;
  final after = until != null && input.date.compareTo(until) > 0;
  final before = from != null && input.date.compareTo(from) < 0;
  final followUp = rulesData.getSource('N07');
  final fin = finalVerdict(
    c,
    branch.value,
    FinalContext(
      date: input.date,
      dateLabel: '방문일',
      afterValidityDetail: followUp != null
          ? ReasonDetail(
              label: const Msg('참고'),
              original: firstSentence(js(followUp['note']) ?? ''),
            )
          : null,
    ),
  );
  final proof = jm(c.permittedEntry?['proof']);
  return CheckResult(
    kind: 'udo-visit',
    card: cardRef(c),
    preliminary: Preliminary(
      value: branch.value,
      summary: branch.summary,
      items: branch.items,
      referenceOnly: after || before,
    ),
    finalVerdict: fin,
    premise: null,
    citations: uniqueCitations(branch.citations),
    alternatives: branch.alternatives,
    proof: branch.proof && proof != null
        ? Proof(
            js(proof['summary']) ?? '',
            js(proof['quote']),
            js(c.permittedEntry?['locator']),
          )
        : null,
    procedure: null,
    penalties: branch.penalties ? penaltyViews(c) : const [],
    openQuestions: openQuestions(c, [if (after) '연장 공고', ...branch.questions]),
    notes: branch.notes,
    related: const [],
    asOf: asOfCard(c, today),
    disclaimer: disclaimerMsg,
  );
}
