/// 지역별 현황 지도 (client/features/rules/region-map.ts) — 14 circles on the
/// Jeju coastline (800×500 frame shared with the weather map). Points are
/// representative spots, not administrative boundaries.
library;

import 'dart:math' as math;

import '../../../i18n/msg.dart';
import 'data.dart';
import 'json.dart';
import 'regions.dart';
import 'wide.dart';

/// 대표 지점(위도 · 경도) — 추자면은 inset.
const regionPoints = <String, ({double lat, double lon})>{
  'jeju-dong': (lat: 33.497, lon: 126.531),
  'hallim': (lat: 33.405, lon: 126.270),
  'aewol': (lat: 33.445, lon: 126.360),
  'gujwa': (lat: 33.492, lon: 126.810),
  'jocheon': (lat: 33.505, lon: 126.665),
  'hangyeong': (lat: 33.330, lon: 126.215),
  'udo': (lat: 33.505, lon: 126.953),
  'seogwipo-dong': (lat: 33.253, lon: 126.545),
  'daejeong': (lat: 33.235, lon: 126.265),
  'namwon': (lat: 33.282, lon: 126.715),
  'seongsan': (lat: 33.425, lon: 126.880),
  'andeok': (lat: 33.275, lon: 126.365),
  'pyoseon': (lat: 33.332, lon: 126.805),
};

/// 800×500 틀 안의 백분율 [x, y].
(double, double) projectPoint(double lat, double lon) =>
    ((lon - 126.1) / 0.93 * 100, (33.65 - lat) / 0.5 * 100);

/// 추자면 inset 의 원 자리(틀의 백분율).
const chujaInset = (x: 12.0, y: 14.0);

(double, double) regionPoint(String id) {
  if (id == 'chuja') return (chujaInset.x, chujaInset.y);
  final p = regionPoints[id]!;
  return projectPoint(p.lat, p.lon);
}

/// 지역 이름 — 「제주시 애월읍」 · 「서귀포시 동지역」.
Msg regionName(Region r) => r.name == '동지역'
    ? Msg('{city} 동지역', {'city': Msg(regionCityName(r))})
    : Msg('{city} {area}', {
        'city': Msg(regionCityName(r)),
        'area': Msg(r.name),
      });

/// 짧은 이름 — 읍 · 면은 그 이름, 동지역은 「제주시 동지역」.
Msg regionLabel(Region r) => r.name == '동지역' ? regionName(r) : Msg(r.name);

/// 원 · 목록을 누르면 여는 보고서 (ReportScope id).
String regionScope(String id) => id == 'udo' ? 'udo' : getRegion(id)!.city;

/// 고른 보고서가 이 지역을 담는가(테두리).
bool regionInScope(String scope, String id) => scope == 'udo'
    ? id == 'udo'
    : scope != 'jeju' && getRegion(id)!.city == scope;

class RegionStat {
  const RegionStat({
    required this.id,
    required this.city,
    required this.name,
    required this.active,
    required this.lifted,
    required this.cards,
    required this.periodAlert,
  });
  final String id;
  final String city;
  final String name;
  final int active;
  final int lifted;
  final List<({String cardId, String title, int n})> cards;
  final bool periodAlert;
}

class RegionMapData {
  const RegionMapData({
    required this.regions,
    required this.unplaced,
    required this.jurisdiction,
    required this.zones,
    required this.max,
  });
  final List<RegionStat> regions;
  final List<PlaceEntry> unplaced;
  final int jurisdiction;
  final int zones;
  final int max;
}

RegionMapData regionMapData(String today) {
  final entries = placeEntries();
  final exp = {
    for (final x in expiring(today))
      if (x.state != ExpiryState.untilNotice) '${x.cardId}|${x.instance ?? ''}',
  };
  final stats = [
    for (final r in regions)
      () {
        final here = entries.where((e) => e.region == r.value).toList();
        final active = here.where((e) => e.status != 'lifted').toList();
        final byCard = <String, ({String cardId, String title, int n})>{};
        for (final e in active) {
          final c =
              byCard[e.card.cardId] ??
              (cardId: e.card.cardId, title: e.card.title, n: 0);
          byCard[e.card.cardId] = (
            cardId: c.cardId,
            title: c.title,
            n: c.n + 1,
          );
        }
        final cards = byCard.values.toList()
          ..sort((a, b) {
            final d = b.n - a.n;
            return d != 0 ? d : a.cardId.compareTo(b.cardId);
          });
        return RegionStat(
          id: r.value,
          city: r.city,
          name: r.name,
          active: active.length,
          lifted: here.length - active.length,
          cards: cards,
          periodAlert: active.any(
            (e) => exp.contains('${e.card.cardId}|${e.instance ?? ''}'),
          ),
        );
      }(),
  ];
  return RegionMapData(
    regions: stats,
    unplaced: [
      for (final e in entries)
        if (e.region == null) e,
    ],
    jurisdiction: rulesData.cards
        .where(
          (c) => jurisdictionTypes.contains(js(c.targetArea?['type']) ?? ''),
        )
        .length,
    zones: rulesData.cards.where(isZoneCard).length,
    max: math.max(1, stats.fold(0, (m, r) => math.max(m, r.active))),
  );
}

/// 원의 지름(지도 폭의 %) — √(장소 수)로 커진다. 0 은 작은 빈 원.
double bubbleSize(int n) => n > 0 ? 3.4 + 2.2 * math.sqrt(n) : 3;

/// 오버투어리즘 진단 보기의 원 지름 — 지도 폭의 %, 최소 1.75rem(28 px).
const diagSize = 6.0;
const diagMinRem = 1.75;
