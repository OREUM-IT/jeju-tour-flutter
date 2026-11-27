/// 5-Peak 챌린지 단계 (challenge/peaks.ts) — display data.
library;

import '../../i18n/i18n.dart';
import '../../ui/containers.dart' show BadgeTone;

class Peak {
  const Peak({
    required this.id,
    required this.label,
    required this.elev,
    required this.icon,
    required this.title,
    required this.desc,
    required this.peak,
    required this.place,
  });
  final String id, label, elev, icon, title, desc, peak, place;
}

const peaks = <Peak>[
  Peak(
    id: 'zero',
    label: '올레길',
    elev: '0m',
    icon: '올레',
    title: '올레길',
    desc: '제주 바다에서 시작 · 날씨·교통·체력에 맞춘 올레 1개 코스',
    peak: 'Zero-Peak',
    place: '올레길',
  ),
  Peak(
    id: 'p600',
    label: '한라산둘레길',
    elev: '600m',
    icon: '둘레',
    title: '한라산둘레길',
    desc: '숲길 구간 시점 → 종점 (비 오는 날은 다른 날로)',
    peak: '600-Peak',
    place: '한라산둘레길',
  ),
  Peak(
    id: 'p1100',
    label: '어승생악·사라오름',
    elev: '1,100m',
    icon: '1100',
    title: '어승생악·사라오름',
    desc: '어리목 → 어승생악 정상 · 성판악 → 사라오름 전망대',
    peak: '1100-Peak',
    place: '어승생악·사라오름',
  ),
  Peak(
    id: 'p1700',
    label: '윗세오름',
    elev: '1,700m',
    icon: '1700',
    title: '윗세오름',
    desc: '영실 또는 어리목 입구 → 윗세오름',
    peak: '1700-Peak',
    place: '윗세오름',
  ),
  Peak(
    id: 'p1947',
    label: '백록담',
    elev: '1,947m',
    icon: '1947',
    title: '백록담',
    desc: '성판악 또는 관음사 → 백록담 (그날은 단독)',
    peak: '1947-Peak',
    place: '백록담',
  ),
];

Peak? peakOf(String? id) {
  for (final p in peaks) {
    if (p.id == id) return p;
  }
  return null;
}

/// 공통 표기. 예: Zero-Peak · 올레길 (0m) — 지점 이름은 화면 언어로.
String peakName(Peak p, [Translate? tr]) =>
    '${p.peak} · ${(tr ?? t)(p.place)} (${p.elev})';

String peakNameOf(String? id, [Translate? tr]) {
  final p = peakOf(id);
  return p == null ? '' : peakName(p, tr);
}

/// CH_TONE — badge tone per session status.
BadgeTone chTone(String status) => switch (status) {
  'active' => BadgeTone.blue,
  'review' || 'weather_review' => BadgeTone.amber,
  'achieved' => BadgeTone.green,
  'rejected' || 'weather_rejected' => BadgeTone.red,
  'weather_stop' => BadgeTone.purple,
  _ => BadgeTone.slate,
};

/// 등급 이름 — 한국어 키 (MyProgress TIER).
const tierNames = {
  'gold': '골드',
  'silver': '실버',
  'bronze': '브론즈',
  'finish': '완주',
};

/// 구간 없이 정상석만 인증할 수 있는 단계 → 단독 인증 지점 (ChallengePage
/// STAGE_TARGET).
const stageTarget = {
  'p1947': 'baengnokdam',
  'p1700': 'witse',
  'p1100': 'eoseungsaeng',
};
