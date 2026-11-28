import 'dart:convert';

import '../../../models/course_place.dart';
import '../../../models/json.dart';
import 'hub_travel_data.dart';

class HubMarket {
  const HubMarket(this.raw);
  final JsonMap raw;
  String get name => asString(raw['name']);
  String get address => asString(raw['address']);
  List<int> get days =>
      asList(raw['days']).whereType<num>().map((n) => n.toInt()).toList();
  bool get daily => asBool(raw['daily']);
  int? get parking => asIntOrNull(raw['parking']);
  int? get toilets => asIntOrNull(raw['toilets']);
  String get asOf => asString(raw['asOf']);
}

class HubSourceLink {
  const HubSourceLink(this.title, this.url);
  final String title;
  final String url;
}

/// hub-travel.ts hubTravel (markets · beaches · tourist offices).
class HubTravel {
  HubTravel._(JsonMap m)
    : markets = asMaps(m['markets']).map(HubMarket.new).toList(),
      beaches = asMaps(m['beaches']),
      offices = asMaps(m['offices']),
      sources = {
        for (final e in asMap(m['sources']).entries)
          e.key: HubSourceLink(
            asString(asMap(e.value)['title']),
            asString(asMap(e.value)['url']),
          ),
      };
  static final instance = HubTravel._(asMap(jsonDecode(hubTravelJson)));
  final List<HubMarket> markets;
  final List<JsonMap> beaches;
  final List<JsonMap> offices;
  final Map<String, HubSourceLink> sources;
}

/// marketNotice — official exceptions.
({String text, String url})? marketNotice(String name) {
  if (name == '대정오일시장') {
    return (
      text: '대정오일장은 31일에 열고, 그 다음 달 1일은 쉽니다.',
      url:
          'https://www.visitjeju.net/kr/detail/view?contentsid=CNTS_200000000012266',
    );
  }
  if (name == '성산오일시장') {
    return (
      text: '성산오일시장은 운영 재확인이 필요해 장날 추천에서 제외했습니다.',
      url: 'https://jejudatahub.net/data/view/data/985',
    );
  }
  return null;
}

String _norm(String name) => name.replaceAll(RegExp(r'[\s·()]'), '');
const _marketAlias = {'중문향토오일시장': '중문오일시장', '서귀포향토오일장': '서귀포향토오일시장'};

/// Exact names + explicit aliases only.
HubMarket? marketFor(CoursePlace p) {
  if (p.cat != CourseCat.food) return null;
  final n = _norm(p.nameKo ?? p.name);
  final key = _marketAlias[n] ?? n;
  for (final m in HubTravel.instance.markets) {
    if (_norm(m.name) == key) return m;
  }
  return null;
}

/// marketDay — dated rule + the Daejeong exception; null = needs checking.
bool? marketDay(HubMarket m, String iso) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso);
  if (match == null) return null;
  final y = int.parse(match[1]!),
      mo = int.parse(match[2]!),
      day = int.parse(match[3]!);
  final dt = DateTime.utc(y, mo, day);
  if (dt.year != y || dt.month != mo || dt.day != day) return null;
  if (m.name == '성산오일시장') return null;
  if (m.name == '대정오일시장' && day == 1 && DateTime.utc(y, mo, 0).day == 31) {
    return false;
  }
  return m.daily || m.days.any((n) => n % 10 == day % 10);
}
