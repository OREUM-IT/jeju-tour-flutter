import '../../models/transport.dart';
import 'udo_ferry.dart';

/// Islands with ferry cards (src/shared/island-ferry.ts).
enum FerryIsland { udo, gapado, marado, chuja }

/// Islands served by KOMSA live data (우도 uses the published timetable).
const liveFerryIslands = [
  FerryIsland.gapado,
  FerryIsland.marado,
  FerryIsland.chuja,
];

/// Lat/lon rectangle.
class GeoBox {
  const GeoBox(this.latMin, this.latMax, this.lonMin, this.lonMax);
  const GeoBox.around(double lat, double lon, [double d = 0.003])
    : latMin = lat - d,
      latMax = lat + d,
      lonMin = lon - d,
      lonMax = lon + d;
  final double latMin, latMax, lonMin, lonMax;
  bool contains(double lat, double lon) =>
      lat >= latMin && lat <= latMax && lon >= lonMin && lon <= lonMax;
}

/// One island's ferry card data (IslandFerryInfo). title/notes are i18n keys.
class IslandFerryInfo {
  const IslandFerryInfo({
    required this.title,
    required this.name,
    required GeoBox island,
    required List<GeoBox> ports,
    required this.route,
    required this.vessels,
    required this.contacts,
    required this.notes,
    required this.infoUrl,
    required this.infoVerifiedOn,
  }) : _island = island,
       _ports = ports;
  final String title;

  /// Matched against the sailing's departure port.
  final String name;
  final GeoBox _island;
  final List<GeoBox> _ports;

  /// Recognises this island's routes by route name (never the call list).
  final String route;
  final List<String> vessels;
  final List<({String name, String phone})> contacts;
  final List<String> notes;
  final String infoUrl;
  final String infoVerifiedOn;
  bool onIsland(double lat, double lon) => _island.contains(lat, lon);
  bool atPort(double lat, double lon) =>
      _ports.any((b) => b.contains(lat, lon));
}

const islandFerries = <FerryIsland, IslandFerryInfo>{
  FerryIsland.gapado: IslandFerryInfo(
    title: '가파도 배편',
    name: '가파도',
    island: GeoBox(33.155, 33.185, 126.255, 126.285),
    // 운진항(모슬포 남항)
    ports: [GeoBox.around(33.2096, 126.2585)],
    route: '가파',
    vessels: ['블루레이2호', '블루레이3호'],
    contacts: [(name: '아름다운 섬나라', phone: '064-794-5490')],
    notes: ['가파도 배표는 당일 선착순으로 발매해요.'],
    infoUrl: 'https://www.jeju.go.kr/dorip/mara.htm',
    infoVerifiedOn: '2026-11-22',
  ),
  FerryIsland.marado: IslandFerryInfo(
    title: '마라도 배편',
    name: '마라도',
    island: GeoBox(33.105, 33.128, 126.258, 126.275),
    // 운진항 · 송악산 산이수동항
    ports: [GeoBox.around(33.2096, 126.2585), GeoBox.around(33.2066, 126.2909)],
    route: '마라',
    vessels: ['블루레이1호', '마라도1호', '송악산102호'],
    contacts: [(name: '아름다운 섬나라', phone: '064-794-5490')],
    notes: [
      '모슬포(운진항) 출발 마라도 배편은 사전 예약을 받아요.',
      '송악산 산이수동항 출발 배편은 다른 선사가 운항해요. 매표소에서 확인하세요.',
    ],
    infoUrl: 'https://www.jeju.go.kr/dorip/mara.htm',
    infoVerifiedOn: '2026-11-22',
  ),
  FerryIsland.chuja: IslandFerryInfo(
    title: '추자도 배편',
    name: '추자',
    island: GeoBox(33.90, 34.02, 126.22, 126.40),
    ports: [],
    route: '추자',
    vessels: ['송림블루오션', '산타모니카'],
    contacts: [
      (name: '제주항 연안여객선터미널', phone: '1666-0930'),
      (name: '제주항 국제여객선터미널', phone: '064-720-8590'),
    ],
    notes: [
      '추자도에서 제주로 오는 배는 출항지(완도·진도·목포 등)의 출발 시각만 나와요. 추자 출발 시각은 선사·터미널에 확인하세요.',
    ],
    infoUrl: 'https://www.jeju.go.kr/dorip/chuja.htm',
    infoVerifiedOn: '2026-11-22',
  ),
};

/// ferryIslandsOf — islands whose ferry card a place shows (by position only).
List<FerryIsland> ferryIslandsOf(double lat, double lon, [String? name]) {
  if (!lat.isFinite || !lon.isFinite) return const [];
  return [
    if (needsUdoFerry(lat, lon, name)) FerryIsland.udo,
    for (final id in liveFerryIslands)
      if (islandFerries[id]!.onIsland(lat, lon) ||
          islandFerries[id]!.atPort(lat, lon))
        id,
  ];
}

/// 'to' (to the island) | 'from' (leaving it) | 'via' (mainland → Jeju via 추자).
enum SailingDirection { to, from, via }

class IslandSailing {
  const IslandSailing(this.ferry, this.direction);
  final FerryInfo ferry;
  final SailingDirection direction;
}

/// sailingFor — classify one KOMSA row for [island] (route name only).
IslandSailing? sailingFor(FerryIsland island, FerryInfo x) {
  final f = islandFerries[island];
  if (f == null || !x.route.contains(f.route)) return null;
  final fromIsland = x.from.contains(f.name);
  if (island != FerryIsland.chuja) {
    return IslandSailing(
      x,
      fromIsland ? SailingDirection.from : SailingDirection.to,
    );
  }
  if (fromIsland) return IslandSailing(x, SailingDirection.from);
  if (x.from == '제주') return IslandSailing(x, SailingDirection.to);
  return x.route.contains('제주') ? IslandSailing(x, SailingDirection.via) : null;
}

/// islandSailings — de-duplicated by id, sorted by time then vessel.
List<IslandSailing> islandSailings(FerryIsland island, List<FerryInfo> items) {
  final seen = <String>{};
  final out = <IslandSailing>[];
  for (final x in items) {
    final s = sailingFor(island, x);
    if (s != null && seen.add(x.id)) out.add(s);
  }
  out.sort((a, b) {
    final t = (a.ferry.time ?? '99:99').compareTo(b.ferry.time ?? '99:99');
    return t != 0 ? t : a.ferry.vessel.compareTo(b.ferry.vessel);
  });
  return out;
}
