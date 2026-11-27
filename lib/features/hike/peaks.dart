/// 0 to 1947 챌린지 단계 (client/features/challenge/peaks.ts PEAKS) — the
/// planner's StagePicker and ChallengePlanCard need the display data. WP6 owns
/// the challenge screens; this is a read-only copy inside the hike slot.
library;

import '../../i18n/i18n.dart';

class Peak {
  const Peak({
    required this.id,
    required this.label,
    required this.elev,
    required this.desc,
    required this.peak,
    required this.place,
  });
  final String id;
  final String label;
  final String elev;
  final String desc;
  final String peak;
  final String place;
}

const List<Peak> peaks = [
  Peak(
    id: 'zero',
    label: '올레길',
    elev: '0m',
    desc: '제주 바다에서 시작 · 날씨·교통·체력에 맞춘 올레 1개 코스',
    peak: 'Zero-Peak',
    place: '올레길',
  ),
  Peak(
    id: 'p600',
    label: '한라산둘레길',
    elev: '600m',
    desc: '숲길 구간 시점 → 종점 (비 오는 날은 다른 날로)',
    peak: '600-Peak',
    place: '한라산둘레길',
  ),
  Peak(
    id: 'p1100',
    label: '어승생악·사라오름',
    elev: '1,100m',
    desc: '어리목 → 어승생악 정상 · 성판악 → 사라오름 전망대',
    peak: '1100-Peak',
    place: '어승생악·사라오름',
  ),
  Peak(
    id: 'p1700',
    label: '윗세오름',
    elev: '1,700m',
    desc: '영실 또는 어리목 입구 → 윗세오름',
    peak: '1700-Peak',
    place: '윗세오름',
  ),
  Peak(
    id: 'p1947',
    label: '백록담',
    elev: '1,947m',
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

/// peakName — 'Zero-Peak · 올레길 (0m)', the place in the screen language.
String peakName(Peak p, [Translate? tr]) =>
    '${p.peak} · ${(tr ?? _tr)(p.place)} (${p.elev})';

String _tr(String key, [Map<String, Object?>? vars]) => t(key, vars);
