/// 지역 보고서의 시와 지역별 현황 지도의 읍 · 면 · 동지역
/// (client/features/rules/regions.ts). Places a card names are split by the
/// location text written on the card; nothing is guessed.
library;

import 'data.dart';
import 'json.dart';

class City {
  const City(this.value, this.name);
  final String value;
  final String name;
}

const cities = [City('jeju-si', '제주시'), City('seogwipo-si', '서귀포시')];

City? getCity(String id) {
  for (final c in cities) {
    if (c.value == id) return c;
  }
  return null;
}

class Region {
  const Region(this.value, this.city, this.name);
  final String value;
  final String city;
  final String name;
}

/// 읍 · 면 · 동지역 14곳 — 지도의 원 (shared ids with src/shared/jeju-regions.ts).
const regions = [
  Region('jeju-dong', 'jeju-si', '동지역'),
  Region('hallim', 'jeju-si', '한림읍'),
  Region('aewol', 'jeju-si', '애월읍'),
  Region('gujwa', 'jeju-si', '구좌읍'),
  Region('jocheon', 'jeju-si', '조천읍'),
  Region('hangyeong', 'jeju-si', '한경면'),
  Region('chuja', 'jeju-si', '추자면'),
  Region('udo', 'jeju-si', '우도면'),
  Region('seogwipo-dong', 'seogwipo-si', '동지역'),
  Region('daejeong', 'seogwipo-si', '대정읍'),
  Region('namwon', 'seogwipo-si', '남원읍'),
  Region('seongsan', 'seogwipo-si', '성산읍'),
  Region('andeok', 'seogwipo-si', '안덕면'),
  Region('pyoseon', 'seogwipo-si', '표선면'),
];

Region? getRegion(String id) {
  for (final r in regions) {
    if (r.value == id) return r;
  }
  return null;
}

/// 지역이 속한 시의 이름(「제주시」).
String regionCityName(Region r) => getCity(r.city)!.name;

List<String> _townsOf(String city) => [
  for (final r in regions)
    if (r.city == city && r.name != '동지역') r.name,
];

/// 시마다 읍 · 면.
final towns = <String, List<String>>{
  'jeju-si': _townsOf('jeju-si'),
  'seogwipo-si': _townsOf('seogwipo-si'),
};

/// 잘 알려진 지명 → 시 (이 앱이 정한 표).
const placeWords = <String, List<String>>{
  'jeju-si': ['우도', '추자', '차귀도', '수월봉', '도두', '관탈'],
  'seogwipo-si': [
    '서귀포',
    '성산',
    '마라',
    '가파',
    '송악산',
    '형제섬',
    '문섬',
    '범섬',
    '섶섬',
    '서건도',
  ],
};

Set<String> _citiesNamed(String location) {
  final hits = <String>{};
  for (final c in cities) {
    if (location.contains(c.name)) hits.add(c.value);
    if (towns[c.value]!.any(location.contains)) hits.add(c.value);
    if (placeWords[c.value]!.any(location.contains)) hits.add(c.value);
  }
  return hits;
}

final _split = RegExp(r'[\s,·]+');
final _dong = RegExp(r'^[가-힣0-9]+동$');

/// 소재지 글자 → 읍 · 면 · 동지역 (지도). 짐작하지 않는다.
String? regionOfLocation(String location) {
  if (_citiesNamed(location).length > 1) return null;
  final words = location.split(_split).where((w) => w.isNotEmpty).toList();
  String? city;
  for (final c in cities) {
    if (words.contains(c.name)) {
      city = c.value;
      break;
    }
  }
  Region? town;
  for (final r in regions) {
    if (r.name != '동지역' && words.contains(r.name)) {
      town = r;
      break;
    }
  }
  if (town != null) {
    return city == null || city == town.city ? town.value : null;
  }
  if (city != null) {
    final i = words.indexOf(getCity(city)!.name);
    final next = i + 1 < words.length ? words[i + 1] : '';
    if (_dong.hasMatch(next)) {
      for (final r in regions) {
        if (r.city == city && r.name == '동지역') return r.value;
      }
    }
  }
  return null;
}

/// 소재지 글자가 가리키는 시 — 두 시를 가리키거나 아무것도 없으면 null.
String? cityOfLocation(String location) {
  final hits = _citiesNamed(location);
  if (hits.length != 1) return null;
  final region = regionOfLocation(location);
  return region != null ? getRegion(region)!.city : hits.first;
}

const jurisdictionTypes = {'jurisdiction'};
const zoneTypes = {'designated', 'designated_zone'};
const naturalParkCardId = 'jeju-natural-park-prohibited-acts';

bool isZoneCard(RCard card) =>
    zoneTypes.contains(js(card.targetArea?['type']) ?? '') ||
    card.cardId == naturalParkCardId;

/// 카드가 이름으로 적은 장소 하나.
class PlaceEntry {
  const PlaceEntry({
    required this.card,
    required this.name,
    required this.location,
    required this.quote,
    required this.locator,
    required this.src,
    required this.region,
    required this.city,
    required this.status,
    required this.validFrom,
    required this.validUntil,
    required this.until,
    required this.liftedOn,
    required this.instance,
    required this.periodQuote,
  });
  final RCard card;
  final String name;
  final String location;
  final String? quote;
  final String? locator;
  final String? src;
  final String? region;
  final String? city;
  final String? status;
  final String? validFrom;
  final String? validUntil;
  final String? until;
  final String? liftedOn;
  final String? instance;
  final String? periodQuote;
}

List<PlaceEntry> placeEntries() {
  final out = <PlaceEntry>[];
  for (final card in rulesData.cards) {
    final ta = card.targetArea;
    final type = js(ta?['type']) ?? '';
    if (ta == null ||
        jurisdictionTypes.contains(type) ||
        zoneTypes.contains(type)) {
      continue;
    }
    final areas = jml(ta['areas']);
    final instances = card.instances;
    PlaceEntry ofCard(String name, String location, Object? quote) =>
        PlaceEntry(
          card: card,
          name: name,
          location: location,
          quote: js(quote),
          locator: js(ta['locator']),
          src: js(ta['src']),
          region: location.isEmpty ? null : regionOfLocation(location),
          city: location.isEmpty ? null : cityOfLocation(location),
          status: card.enforcementStatus,
          validFrom: card.validFrom,
          validUntil: card.validUntil,
          until: js(card.validity?['until']),
          liftedOn: null,
          instance: null,
          periodQuote: null,
        );
    for (final a in areas) {
      out.add(ofCard(js(a['name']) ?? '', js(a['location']) ?? '', a['quote']));
    }
    for (final i in instances) {
      final location = js(i['location']) ?? '';
      out.add(
        PlaceEntry(
          card: card,
          name: js(i['name']) ?? '',
          location: location,
          quote: js(i['quote']),
          locator: null,
          src: js(i['src']),
          region: location.isEmpty ? null : regionOfLocation(location),
          city: location.isEmpty ? null : cityOfLocation(location),
          status: js(i['status']) ?? card.enforcementStatus,
          validFrom: js(i['valid_from']),
          validUntil: js(i['valid_until']),
          until: js(i['until']),
          liftedOn: js(i['lifted_on']),
          instance: js(i['name']),
          periodQuote:
              js(jm(i['effective'])?['quote']) ?? js(jm(i['period'])?['quote']),
        ),
      );
    }
    if (areas.isEmpty && instances.isEmpty) {
      final v = js(ta['value']) ?? '';
      out.add(ofCard(v, v, ta['quote']));
    }
  }
  return out;
}

/// 예전 읍 · 면 · 동지역 값(?scope=aewol 등) → 그 시 (udo 는 우도 보고서).
final legacyScopeCity = <String, String>{
  for (final r in regions)
    if (r.value != 'udo') r.value: r.city,
};
