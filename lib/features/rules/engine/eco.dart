/// 에코투어리즘 테마 · 뱃지 (client/features/rules/eco.ts, same rules as
/// jeju-overtoutism scripts/eco_badge.py). Verdicts are not computed here —
/// the theme data's human-written preliminary verdicts are read.
library;

import '../../../i18n/msg.dart';
import 'conservation_plan.dart';
import 'data.dart';
import 'json.dart';
import 'udo_visit.dart';
import 'verdict.dart';

enum EcoState {
  confirmed('confirmed'),
  provisional('provisional'),
  onHold('on_hold'),
  notEligible('not_eligible');

  const EcoState(this.id);
  final String id;
}

/// 상태 이름(번역 키).
const ecoStateLabel = {
  EcoState.confirmed: '확인됨',
  EcoState.provisional: '예비(검수 전)',
  EcoState.onHold: '보류',
  EcoState.notEligible: '대상 아님',
};
const ecoStateTone = {
  EcoState.confirmed: Tone.green,
  EcoState.provisional: Tone.amber,
  EcoState.onHold: Tone.slate,
  EcoState.notEligible: Tone.red,
};

/// 단계 이름(번역 키).
const ecoLevelLabel = {0: '표시 없음', 1: '1단계 확인', 2: '2단계 실천', 3: '3단계 함께'};

/// 기준 이름(번역 키).
const ecoCriterionName = {
  'C1': '규제 확인',
  'C2': '저탄소 이동',
  'C3': '자연 훼손 최소',
  'C4': '지역과 함께',
  'C5': '혼잡 분산',
};

/// 테마 자료가 쓰는 판정 값과 색.
const ecoVerdictTone = {
  '저촉': Tone.red,
  '허가 대상': Tone.amber,
  '반입 허용': Tone.green,
  '제한 대상 아님': Tone.blue,
  '해당 행위 없음': Tone.blue,
  '확인 필요': Tone.slate,
};

/// 이유 문장(번역 키).
const ecoReason = {
  'conflict': '「제한됨」 판정이 있어요.',
  'needs_check': '판정에 「확인 필요」가 있어요.',
  'permit_unconfirmed': '허가 대상인데 허가를 받았다는 운영자의 확인이 없어요.',
  'card_repealed': '근거 카드의 규제가 폐지됐어요.',
  'card_expired': '근거 카드의 기간이 {date}에 끝났어요.',
  'card_not_started': '근거 카드의 규제는 {date}부터 시행돼요.',
  'card_unconfirmed': '근거 카드의 현재 효력을 확인하지 못했어요.',
  'no_practice': '저탄소 이동과 자연 훼손 최소 가운데 채운 기준이 없어요.',
  'not_verified': '근거 카드가 사람의 검수 전이에요.',
};

class EcoReason {
  const EcoReason(this.code, this.message, [this.cardId]);
  final String code;
  final Msg message;
  final String? cardId;
}

class EcoBadgeResult {
  const EcoBadgeResult({
    required this.level,
    required this.state,
    required this.criteria,
    required this.reasons,
  });
  final int level;
  final EcoState state;

  /// C1..C4.
  final Map<String, bool> criteria;
  final List<EcoReason> reasons;
}

/// 근거 카드에 붙는 주의 — eco_badge.py card_caution 과 같은 순서.
EcoReason? cardCaution(RCard card, String asOf) {
  final until = card.validUntil;
  final from = card.validFrom;
  final id = card.cardId;
  if (card.enforcementStatus == 'repealed') {
    return EcoReason('card_repealed', Msg(ecoReason['card_repealed']!), id);
  }
  if (until != null && until.isNotEmpty && until.compareTo(asOf) < 0) {
    return EcoReason(
      'card_expired',
      Msg(ecoReason['card_expired']!, {'date': until}),
      id,
    );
  }
  if (from != null && from.isNotEmpty && from.compareTo(asOf) > 0) {
    return EcoReason(
      'card_not_started',
      Msg(ecoReason['card_not_started']!, {'date': from}),
      id,
    );
  }
  if (card.enforcementStatus == 'unconfirmed' &&
      (until == null || until.isEmpty)) {
    return EcoReason(
      'card_unconfirmed',
      Msg(ecoReason['card_unconfirmed']!),
      id,
    );
  }
  return null;
}

/// 아이템의 뱃지 — 단계(무엇을 실천하는가)와 상태(근거가 얼마나 확실한가).
EcoBadgeResult ecoBadge(
  Json item,
  String asOf, [
  RCard? Function(String id)? cardOf,
]) {
  final lookup = cardOf ?? rulesData.getCard;
  final checks = jml(item['regulation_checks']);
  if (checks.any((c) => c['verdict'] == '저촉')) {
    return const EcoBadgeResult(
      level: 0,
      state: EcoState.notEligible,
      criteria: {'C1': false, 'C2': false, 'C3': false, 'C4': false},
      reasons: [EcoReason('conflict', Msg('「제한됨」 판정이 있어요.'))],
    );
  }
  final reasons = <EcoReason>[];
  var c1 = true;
  if (checks.any((c) => c['verdict'] == '확인 필요')) {
    c1 = false;
    reasons.add(EcoReason('needs_check', Msg(ecoReason['needs_check']!)));
  }
  if (checks.any((c) => c['verdict'] == '허가 대상') &&
      item['permit_obtained'] != true) {
    c1 = false;
    reasons.add(
      EcoReason('permit_unconfirmed', Msg(ecoReason['permit_unconfirmed']!)),
    );
  }
  var onHold = !c1;
  var unverified = false;
  final ids = <String>{for (final c in checks) js(c['card_id']) ?? ''};
  for (final id in ids) {
    final card = lookup(id);
    if (card == null) {
      throw StateError('에코투어리즘 아이템 ${item['id']}: 없는 규제 카드 $id');
    }
    final caution = cardCaution(card, asOf);
    if (caution != null) {
      onHold = true;
      reasons.add(caution);
    }
    if (card.evidenceGrade != 'verified') unverified = true;
  }
  bool met(String key) => jm(jm(item['criteria'])?[key])?['met'] == true;
  final criteria = {
    'C1': c1,
    'C2': met('C2'),
    'C3': met('C3'),
    'C4': met('C4'),
  };
  var level = 0;
  if (c1 && (criteria['C2']! || criteria['C3']!)) level = 1;
  if (c1 && criteria['C2']! && criteria['C3']!) level = 2;
  if (level == 2 && criteria['C4']!) level = 3;
  if (c1 && level == 0) {
    reasons.add(EcoReason('no_practice', Msg(ecoReason['no_practice']!)));
  }
  var state = EcoState.confirmed;
  if (onHold) {
    state = EcoState.onHold;
  } else if (unverified) {
    state = EcoState.provisional;
    reasons.add(EcoReason('not_verified', Msg(ecoReason['not_verified']!)));
  }
  return EcoBadgeResult(
    level: level,
    state: state,
    criteria: criteria,
    reasons: reasons,
  );
}

class EcoRow {
  const EcoRow(this.item, this.badge);
  final Json item;
  final EcoBadgeResult badge;
  String get id => js(item['id']) ?? '';
}

Json? get ecoTheme => jm(rulesData.eco?['theme']);
Json? get ecoBadges => jm(rulesData.eco?['badges']);

/// 테마의 아이템 전부와 상태별 건수.
({List<EcoRow> rows, Map<EcoState, int> counts}) ecoRows(String asOf) {
  final rows = [
    for (final item in jml(ecoTheme?['items']))
      EcoRow(item, ecoBadge(item, asOf)),
  ];
  final counts = {for (final s in EcoState.values) s: 0};
  for (final r in rows) {
    counts[r.badge.state] = counts[r.badge.state]! + 1;
  }
  return (rows: rows, counts: counts);
}

/// 판정 화면(방문 전 체크 · 기획 점검)으로 이어지는 입력 — exactly one of
/// [visit] / [plan].
class EcoRuleLink {
  const EcoRuleLink.check(VisitInput this.visit) : plan = null;
  const EcoRuleLink.plan(PlanInput this.plan) : visit = null;
  final VisitInput? visit;
  final PlanInput? plan;

  /// 'check' | 'plan'.
  String get tab => visit != null ? 'check' : 'plan';

  CheckResult check(String today) =>
      visit != null ? checkVisit(visit!, today) : checkPlan(plan!, today);
}

VisitInput _visit(String today) => VisitInput(date: today);

final Map<String, EcoRuleLink Function(String today)> _ruleLinks = {
  'udo-low-carbon-pass': (t) =>
      EcoRuleLink.check(_visit(t).copyWith(fuel: 'electric')),
  'udo-accessible-trip': (t) =>
      EcoRuleLink.check(_visit(t).copyWith(companions: const ['age65'])),
  'udo-one-night-stay': (t) =>
      EcoRuleLink.check(_visit(t).copyWith(stay: true)),
  'udo-rhodolith-walk': (_) =>
      const EcoRuleLink.plan(PlanInput(activity: 'guided_program')),
  'udo-coast-monitoring': (_) =>
      const EcoRuleLink.plan(PlanInput(activity: 'monitoring')),
  'udo-kickboard-rental': (t) =>
      EcoRuleLink.check(_visit(t).copyWith(mode: 'udo_rental', rental: 'pm')),
};

List<String> get ecoRuleLinkIds => _ruleLinks.keys.toList();

EcoRuleLink? ecoRuleLink(String itemId, String today) =>
    _ruleLinks[itemId]?.call(today);
