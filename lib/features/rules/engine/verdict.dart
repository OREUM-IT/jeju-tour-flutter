/// 판정 값과 최종 판정 규칙 — client/features/rules/verdict.ts (from
/// OREUM-IT/jeju-overtoutism docs/10 §4). Sentences are [Msg]s (i18n keys);
/// text from the cards stays Korean and is drawn as an original.
library;

import 'package:flutter/foundation.dart';

import '../../../i18n/msg.dart';
import 'data.dart';
import 'json.dart';

/// Raw verdict values (jeju-overtoutism vocabulary, kept for logic).
abstract final class V {
  static const conflict = '저촉';
  static const permit = '허가 대상';
  static const notPermittable = '허가 대상 아님';
  static const reservation = '예약 대상';
  static const allowed = '반입 허용';
  static const notRestricted = '제한 대상 아님';
  static const check = '확인 필요';
}

const verdictValues = [
  V.conflict,
  V.permit,
  V.notPermittable,
  V.reservation,
  V.allowed,
  V.notRestricted,
  V.check,
];

enum Tone { red, amber, green, blue, slate }

class VerdictInfo {
  const VerdictInfo(this.label, this.meaning, this.tone);
  final String label;
  final String meaning;
  final Tone tone;
}

/// 판정 값의 화면 이름 · 뜻(번역 키)과 색.
const verdictInfo = <String, VerdictInfo>{
  V.conflict: VerdictInfo('제한됨', '이 규제가 제한하는 경우예요', Tone.red),
  V.permit: VerdictInfo('허가 필요', '미리 허가를 받으면 할 수 있어요', Tone.amber),
  V.notPermittable: VerdictInfo(
    '허가 불가',
    '그 근거로는 허가를 받을 수 없어요. 다른 근거로 가능한지는 따로 봐야 해요',
    Tone.red,
  ),
  V.reservation: VerdictInfo(
    '예약 필요',
    '미리 예약한 사람만 정해진 인원 안에서 갈 수 있어요',
    Tone.amber,
  ),
  V.allowed: VerdictInfo('예외 허용', '예외에 해당해요. 증빙이 필요해요', Tone.green),
  V.notRestricted: VerdictInfo(
    '해당 없음',
    '이 규제가 제한하는 경우가 아니에요. 다른 규제는 보지 않았어요',
    Tone.blue,
  ),
  V.check: VerdictInfo('확인 필요', '판정할 근거가 부족해요', Tone.slate),
};

String verdictLabel(String value) => verdictInfo[value]?.label ?? value;
bool isVerdictValue(String value) => verdictInfo.containsKey(value);

/// 근거 등급 · 시행 상태 · 수집 대상 확인 상태 — 번역 키.
const gradeLabel = {
  'verified': '검수 완료',
  'extracted': '검수 전',
  'candidate': '원문 없음',
};
const statusLabel = {
  'in_force': '시행',
  'unconfirmed': '현재 효력 미확인',
  'in_force_until_notice': '별도 공고 때까지 시행',
  'varies': '대상마다 다름',
  'suspended': '유예',
  'discussed': '논의',
  'repealed': '폐지',
  'lifted': '해제',
};
const checkStatusLabel = {
  'provision_read': '원문 확인',
  'existence_observed': '이름·시행일만 확인',
  'official_record': '공식 등록 정보 확인',
  'secondary_only': '보도만 있음',
  'not_found': '찾지 못함',
};

/// labelMsg — a [Msg] for a known value, else the raw value ('—' if none).
Object labelMsg(Map<String, String> table, String? value) =>
    value != null && table.containsKey(value)
    ? Msg(table[value]!)
    : (value ?? '—');

/// 카드의 항목 하나를 가리키는 근거. summary · quote · document 는 카드 원문.
@immutable
class Citation {
  const Citation({
    required this.cardId,
    required this.itemId,
    required this.summary,
    required this.quote,
    required this.locator,
    required this.document,
  });
  final String cardId;

  /// 카드 안의 항목 ID(원문 표기) — R1-다, R1-다 단서, P3, E1 …
  final String itemId;
  final String summary;
  final String? quote;
  final String? locator;
  final String document;

  String get key => '$cardId|$itemId|${quote ?? ''}';
}

enum ReasonCode {
  notVerified('not_verified'),
  repealed('repealed'),
  outsideValidity('outside_validity'),
  statusUnconfirmed('status_unconfirmed'),
  areaUnresolved('area_unresolved'),
  preliminaryUnresolved('preliminary_unresolved');

  const ReasonCode(this.id);
  final String id;
}

class ReasonDetail {
  const ReasonDetail({required this.label, required this.original});
  final Msg label;
  final String original;
}

class FinalReason {
  const FinalReason(this.code, this.message, [this.detail]);
  final ReasonCode code;
  final Msg message;
  final ReasonDetail? detail;
}

class FinalVerdict {
  const FinalVerdict(this.value, this.reasons);
  final String value;
  final List<FinalReason> reasons;
}

/// 벌칙 — 종류 · 위반 · 근거는 카드 원문, 금액은 숫자.
class PenaltyView {
  const PenaltyView({
    required this.id,
    required this.type,
    required this.violation,
    required this.basis,
    required this.summary,
    required this.amount,
    required this.amountMax,
    required this.ranges,
    required this.quote,
    required this.locator,
    required this.document,
  });
  final String id;
  final String type;
  final String violation;
  final String? basis;
  final String? summary;
  final num? amount;
  final num? amountMax;
  final List<({String vehicle, num min, num max})> ranges;
  final String? quote;
  final String? locator;
  final String document;
}

class CardRef {
  const CardRef({
    required this.cardId,
    required this.title,
    required this.document,
    required this.issuer,
    required this.evidenceGrade,
    required this.enforcementStatus,
    required this.validFrom,
    required this.validUntil,
    required this.url,
  });
  final String cardId;
  final String title;
  final String document;
  final String? issuer;
  final String evidenceGrade;
  final String? enforcementStatus;
  final String? validFrom;
  final String? validUntil;
  final String? url;
}

/// 원문(한국어) 메모 — 카드나 수집 대상 목록에서 온 글.
class OriginalNote {
  const OriginalNote(this.original, [this.locator]);
  final String original;
  final String? locator;
}

class Preliminary {
  const Preliminary({
    required this.value,
    required this.summary,
    required this.items,
    required this.referenceOnly,
  });
  final String value;
  final List<Msg> summary;
  final List<String> items;
  final bool referenceOnly;
}

class Alternative {
  const Alternative(this.itemId, this.text);
  final String itemId;
  final Msg text;
}

class Proof {
  const Proof(this.summary, this.quote, this.locator);
  final String summary;
  final String? quote;
  final String? locator;
}

class ProcedureStep {
  const ProcedureStep(this.label, this.summary, this.quote);
  final Msg label;
  final String summary;
  final String? quote;
}

class Procedure {
  const Procedure({
    required this.authority,
    required this.steps,
    required this.locator,
    required this.document,
  });
  final String? authority;
  final List<ProcedureStep> steps;
  final String? locator;
  final String document;
}

/// 함께 볼 규제 — [status] is a [Msg] or a raw string, [note] a [Msg] or an
/// [OriginalNote].
class Related {
  const Related({
    required this.id,
    required this.name,
    required this.status,
    required this.note,
    this.cardId,
  });
  final String id;
  final String name;
  final Object status;
  final Object note;
  final String? cardId;
}

class AsOf {
  const AsOf({
    required this.today,
    required this.cardExtractedAt,
    required this.sourceRetrievedAt,
    required this.sourcePublished,
  });
  final String today;
  final String? cardExtractedAt;
  final String? sourceRetrievedAt;
  final String? sourcePublished;
}

class CheckResult {
  const CheckResult({
    required this.kind,
    required this.card,
    required this.preliminary,
    required this.finalVerdict,
    required this.premise,
    required this.citations,
    required this.alternatives,
    required this.proof,
    required this.procedure,
    required this.penalties,
    required this.openQuestions,
    required this.notes,
    required this.related,
    required this.asOf,
    required this.disclaimer,
  });

  /// udo-visit | conservation-plan | oreum-acts | oreum-rest-year | hallasan |
  /// fishing | harvest | relative-conservation | rental-business.
  final String kind;
  final CardRef card;
  final Preliminary preliminary;
  final FinalVerdict finalVerdict;
  final Msg? premise;
  final List<Citation> citations;
  final List<Alternative> alternatives;
  final Proof? proof;
  final Procedure? procedure;
  final List<PenaltyView> penalties;
  final List<String> openQuestions;

  /// [Msg] or [OriginalNote].
  final List<Object> notes;
  final List<Related> related;
  final AsOf asOf;
  final Msg disclaimer;

  CheckResult withRelated(List<Related> r) => CheckResult(
    kind: kind,
    card: card,
    preliminary: preliminary,
    finalVerdict: finalVerdict,
    premise: premise,
    citations: citations,
    alternatives: alternatives,
    proof: proof,
    procedure: procedure,
    penalties: penalties,
    openQuestions: openQuestions,
    notes: notes,
    related: r,
    asOf: asOf,
    disclaimer: disclaimer,
  );
}

String documentFor(RCard card, [String? src]) {
  if (src != null && src != js(card.source['source_id'])) {
    for (final s in card.additionalSources) {
      if (s['source_id'] == src) return js(s['document']) ?? '';
    }
  }
  return js(card.source['document']) ?? '';
}

Citation citation(
  RCard card,
  String itemId,
  String summary,
  Object? quote,
  Object? locator, [
  String? src,
]) => Citation(
  cardId: card.cardId,
  itemId: itemId,
  summary: summary,
  quote: js(quote),
  locator: js(locator),
  document: documentFor(card, src),
);

CardRef cardRef(RCard card) => CardRef(
  cardId: card.cardId,
  title: card.title,
  document: js(card.source['document']) ?? '',
  issuer: js(card.source['issuer']),
  evidenceGrade: card.evidenceGrade,
  enforcementStatus: card.enforcementStatus,
  validFrom: card.validFrom,
  validUntil: card.validUntil,
  url: js(card.source['url']),
);

AsOf asOfCard(RCard card, String today) => AsOf(
  today: today,
  cardExtractedAt: card.extractedAt,
  sourceRetrievedAt: js(card.source['retrieved_at']),
  sourcePublished: js(card.source['published']),
);

const disclaimerMsg = Msg('법률 자문이 아니에요. 최종 확인은 담당 기관에 해 주세요.');

List<PenaltyView> penaltyViews(RCard card) => [
  for (final p in card.penalties)
    PenaltyView(
      id: js(p['id']) ?? '',
      type: js(p['type']) ?? '',
      violation: js(p['violation']) ?? '',
      basis: js(p['basis']),
      summary: js(p['summary']),
      amount: jn(p['amount_krw']),
      amountMax: jn(p['amount_krw_max']),
      ranges: [
        for (final r in jml(p['amount_krw_range']))
          (
            vehicle: js(r['vehicle']) ?? '',
            min: jn(r['min']) ?? 0,
            max: jn(r['max']) ?? 0,
          ),
      ],
      quote:
          js(p['quote']) ??
          js(jm(p['applies_quote'])?['quote']) ??
          js(jm(p['law'])?['quote']),
      locator: js(p['locator']),
      document: documentFor(card),
    ),
];

/// 카드의 열린 질문 가운데 낱말이 든 것 (카드 순서 그대로).
List<String> openQuestions(RCard card, List<String> keywords) => [
  for (final q in card.openQuestions)
    if (keywords.any(q.contains)) q,
];

class FinalContext {
  const FinalContext({
    this.date,
    this.dateLabel,
    this.areaResolved = false,
    this.afterValidityDetail,
  });

  /// 판정 기준일(방문일 등). 없으면 카드의 시행 상태로 본다.
  final String? date;

  /// 기준일을 부르는 말(번역 키) — 기본 「기준일」.
  final String? dateLabel;
  final bool areaResolved;
  final ReasonDetail? afterValidityDetail;
}

/// 최종 판정 규칙 — 하나라도 걸리면 최종 판정은 「확인 필요」.
FinalVerdict finalVerdict(
  RCard card,
  String preliminary, [
  FinalContext ctx = const FinalContext(),
]) {
  final reasons = <FinalReason>[];
  if (card.evidenceGrade != 'verified') {
    reasons.add(
      const FinalReason(
        ReasonCode.notVerified,
        Msg('아직 사람이 원문과 대조하지 않은 자료라 확정하지 않았어요.'),
      ),
    );
  }
  final from = card.validFrom;
  final until = card.validUntil;
  final label = Msg(ctx.dateLabel ?? '기준일');
  final status = card.enforcementStatus;
  Msg unconfirmed() => Msg('시행 상태를 확인하지 못했어요({status}).', {
    'status': labelMsg(statusLabel, status),
  });
  final date = ctx.date;
  if (status == 'repealed') {
    reasons.add(
      FinalReason(
        ReasonCode.repealed,
        Msg('이 규제는 {date}에 폐지됐어요. 지금 적용되는 기준은 따로 확인해야 해요.', {
          'date': js(card.validity?['repealed_on']) ?? '—',
        }),
      ),
    );
  } else if ((from != null || until != null) &&
      date != null &&
      date.isNotEmpty) {
    final range = '${from ?? '…'}~${until ?? '…'}';
    if (until != null && date.compareTo(until) > 0) {
      reasons.add(
        FinalReason(
          ReasonCode.outsideValidity,
          Msg(
            '{label}({date})이 이 공고의 제한기간({range}) 뒤예요. 그 뒤의 공고 원문은 확보하지 못했어요.',
            {'label': label, 'date': date, 'range': range},
          ),
          ctx.afterValidityDetail,
        ),
      );
    } else if (from != null && date.compareTo(from) < 0) {
      reasons.add(
        FinalReason(
          ReasonCode.outsideValidity,
          Msg(
            '{label}({date})이 이 공고의 제한기간({range}) 앞이에요. 그 기간에는 이전 공고를 봐야 해요.',
            {'label': label, 'date': date, 'range': range},
          ),
        ),
      );
    } else if (status == 'unconfirmed' && until == null) {
      reasons.add(FinalReason(ReasonCode.statusUnconfirmed, unconfirmed()));
    }
  } else if (status != 'in_force') {
    reasons.add(FinalReason(ReasonCode.statusUnconfirmed, unconfirmed()));
  }
  if (jb(card.targetArea?['resolvable_from_text']) == false &&
      !ctx.areaResolved &&
      status != 'repealed') {
    reasons.add(
      const FinalReason(
        ReasonCode.areaUnresolved,
        Msg(
          '대상 지역은 조문이 아니라 지정 고시와 구역도로 정해져요. 구역 데이터를 연결하지 않아 그 위치가 구역 안인지 판정하지 않아요.',
        ),
      ),
    );
  }
  if (preliminary == V.check) {
    reasons.add(
      const FinalReason(
        ReasonCode.preliminaryUnresolved,
        Msg('규정 문구만으로는 판정할 수 없어요.'),
      ),
    );
  }
  return FinalVerdict(reasons.isEmpty ? preliminary : V.check, reasons);
}

List<Citation> uniqueCitations(Iterable<Citation> list) {
  final seen = <String>{};
  return [
    for (final c in list)
      if (seen.add(c.key)) c,
  ];
}
