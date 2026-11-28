// GENERATED from client/features/course/hub-travel-data.json (web HEAD) —
// 서귀포시 전통시장 · 제주 해수욕장 (dated public data). Do not edit by hand.

// ignore_for_file: lines_longer_than_80_chars

/// One 전통시장 row.
class HubMarket {
  const HubMarket(
    this.name,
    this.address,
    this.days,
    this.daily,
    this.parking,
    this.toilets,
    this.asOf,
  );
  final String name, address;
  final List<int> days;
  final bool daily;
  final int? parking, toilets;
  final String asOf;
}

/// One 해수욕장 row.
class HubBeach {
  const HubBeach(
    this.name,
    this.asOf,
    this.toilets,
    this.showers,
    this.fountains,
    this.parking,
  );
  final String name, asOf;
  final int? toilets, showers, fountains, parking;
}

const hubTravelSources = <String, ({String title, String url})>{
  "markets": (
    title: "서귀포시 전통시장 정보",
    url: "https://jejudatahub.net/data/view/data/985",
  ),
  "beaches": (
    title: "제주특별자치도 해수욕장 정보",
    url: "https://jejudatahub.net/data/view/data/784",
  ),
  "offices": (
    title: "제주 관광 안내소 현황",
    url: "https://jejudatahub.net/data/view/data/1022",
  ),
};

const hubMarkets = <HubMarket>[
  HubMarket("서귀포 매일올레시장", "서귀동 277-1", [], true, 532, 2, "2021-11-24"),
  HubMarket("서귀포향토 오일시장", "동홍동 774-3", [4, 9], false, 760, 3, "2021-11-24"),
  HubMarket("중문오일시장", "중문동 2123-1", [3, 8], false, 47, 1, "2021-11-24"),
  HubMarket("대정오일시장", "하모리 1089-15", [1, 6], false, 245, 1, "2021-11-24"),
  HubMarket("고성오일시장", "고성리 1180-34", [4, 9], false, 106, 1, "2021-11-24"),
  HubMarket("성산오일시장", "성산리 181-6", [1, 6], false, null, 1, "2021-11-24"),
  HubMarket("표선오일시장", "표선리 1001-1", [2, 7], false, 25, 1, "2021-11-24"),
  HubMarket("모슬포중앙시장", "하모리822-7", [], true, 25, 1, "2021-11-24"),
];

const hubBeaches = <HubBeach>[
  HubBeach("이호테우", "2023-12-31", 1, 1, 0, 125),
  HubBeach("삼양", "2023-12-31", 1, 1, 1, 186),
  HubBeach("협재", "2023-12-31", 4, 2, 0, 800),
  HubBeach("금능", "2023-12-31", 1, 1, 2, 112),
  HubBeach("곽지", "2023-12-31", 3, 1, 4, 287),
  HubBeach("김녕", "2023-12-31", 3, 1, 1, 256),
  HubBeach("월정", "2023-12-31", 1, 1, 1, 314),
  HubBeach("중문색달", "2023-12-31", 1, 1, 0, 152),
  HubBeach("신양섭지", "2023-12-31", 1, 1, 1, 37),
  HubBeach("화순금모래", "2023-12-31", 1, 1, 1, 121),
  HubBeach("표선", "2023-12-31", 1, 1, 1, 100),
];
