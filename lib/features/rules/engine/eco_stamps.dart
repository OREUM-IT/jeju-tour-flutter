/// 에코 스탬프(참여형) — pure part of client/features/rules/eco-stamps.ts
/// (the device storage lives in ui/stamp_store.dart). No location or
/// behaviour tracking; not a government certification.
library;

import 'dart:convert';

import 'eco.dart';
import 'json.dart';

enum CycleId { nature, climate, lowcarbon, economy, life }

/// 생태관광이 이어지는 다섯 효과(번역 키) — 그림에서 시계 방향.
const cycle = [
  (id: CycleId.life, label: '삶의 질 향상'),
  (id: CycleId.economy, label: '지역경제 활성화'),
  (id: CycleId.lowcarbon, label: '저탄소 녹색성장'),
  (id: CycleId.climate, label: '지구온난화 방지'),
  (id: CycleId.nature, label: '자연보전'),
];

String cycleLabel(CycleId id) => cycle.firstWhere((c) => c.id == id).label;

/// 실천 스탬프가 잇는 효과.
const practiceCycle = {
  'T1': [CycleId.nature],
  'T2': [CycleId.lowcarbon, CycleId.climate],
  'T3': [CycleId.nature],
  'T4': [CycleId.nature, CycleId.life],
  'T5': [CycleId.nature, CycleId.life],
};

/// 참여 스탬프가 잇는 효과 — 아이템이 채운 기준으로.
List<CycleId> participationCycle(EcoBadgeResult badge) => [
  if (badge.criteria['C3'] == true) CycleId.nature,
  if (badge.criteria['C2'] == true) ...[CycleId.lowcarbon, CycleId.climate],
  if (badge.criteria['C4'] == true) ...[CycleId.economy, CycleId.life],
];

class PracticeStamp {
  const PracticeStamp({
    required this.id,
    required this.key,
    required this.name,
    required this.action,
    required this.relatedCards,
    required this.cycle,
  });
  final String id;
  final String key;
  final String name;
  final String action;
  final List<String> relatedCards;
  final List<CycleId> cycle;
}

String practiceKey(String id) => 'practice:$id';
String itemKey(String id) => 'item:$id';

/// 실천 스탬프 — 테마 자료의 여행자 실천 표시 그대로.
List<PracticeStamp> practiceStamps() => [
  for (final b in jml(jm(ecoBadges?['traveler_badges'])?['items']))
    PracticeStamp(
      id: js(b['id']) ?? '',
      key: practiceKey(js(b['id']) ?? ''),
      name: js(b['name']) ?? '',
      action: js(b['action']) ?? '',
      relatedCards: jsl(b['related_cards']),
      cycle: practiceCycle[b['id']] ?? const [],
    ),
];

/// 참여 스탬프를 주는 아이템 — 뱃지 1단계 이상이고 보류 · 대상 아님이 아닌 것.
bool offersStamp(EcoBadgeResult badge) =>
    badge.level >= 1 &&
    (badge.state == EcoState.confirmed || badge.state == EcoState.provisional);

List<EcoRow> participationItems(String asOf) => [
  for (final r in ecoRows(asOf).rows)
    if (offersStamp(r.badge)) r,
];

/// 스탬프 책 — 스탬프 키 → 찍은 날(YYYY-MM-DD).
typedef StampBook = Map<String, String>;

const stampStorageKey = 'oreum-eco-stamps';
const stampLimit = 200;
final _keyRe = RegExp(r'^(practice|item):[A-Za-z0-9_-]{1,80}$');
final _dateRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// 저장된 값에서 모양이 맞는 것만 남긴다.
StampBook sanitizeBook(Object? value) {
  if (value is! Map) return {};
  final out = <String, String>{};
  value.forEach((k, v) {
    if (k is String &&
        _keyRe.hasMatch(k) &&
        v is String &&
        _dateRe.hasMatch(v)) {
      out[k] = v;
    }
  });
  return out;
}

/// Parses the stored JSON ('{}' when missing or broken).
StampBook parseBook(String? text) {
  try {
    return sanitizeBook(jsonDecode(text == null || text.isEmpty ? '{}' : text));
  } catch (_) {
    return {};
  }
}

/// 찍기 / 지우기 — 찍으면 그날 날짜를 적는다.
StampBook toggleStamp(StampBook book, String key, String date) {
  final next = {...book};
  if (next.containsKey(key)) {
    next.remove(key);
  } else {
    next[key] = date;
  }
  return next;
}

/// 찍은 스탬프가 잇는 효과 — 지금 스탬프를 주지 않는 아이템의 지난 스탬프도 센다.
Set<CycleId> litCycles(
  StampBook book,
  List<PracticeStamp> practices,
  List<EcoRow> items,
) {
  final lit = <CycleId>{};
  for (final p in practices) {
    if (book.containsKey(p.key)) lit.addAll(p.cycle);
  }
  for (final r in items) {
    if (book.containsKey(itemKey(r.id))) {
      lit.addAll(participationCycle(r.badge));
    }
  }
  return lit;
}
