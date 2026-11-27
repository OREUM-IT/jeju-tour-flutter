/// 장소 → 규제 카드 연결 (client/features/rules/place-links.ts) — used by the
/// place sheet's 「이 장소의 규제」. Reads only the small place-links table,
/// never the heavy card bundle.
library;

import 'dart:convert';

import '../../../app/menus.dart' show RulesQuery;
import '../../../data/static/udo_ferry.dart' show isUdoPlace;
import '../data/place_links.g.dart';
import 'json.dart';

const udoCardId = 'udo-vehicle-restriction-2026-715';
const _oreumActsCard = 'jeju-oreum-vehicle-cooking-camping-2026-140';
const _oreumRestCard = 'jeju-oreum-rest-year';
const _fishingCard = 'jeju-fishing-control-zones-2022-233';
const _parkCard = 'jeju-natural-park-prohibited-acts';

Json? _data;
Json get _links => _data ??= (jsonDecode(placeLinksJson) as Map).cast();

/// {card_id: title} (5 cards).
Map<String, String> get placeLinkCards => {
  for (final e in (jm(_links['cards']) ?? const {}).entries)
    e.key: '${e.value}',
};

/// Normalised names in the table.
List<String> get placeLinkNames =>
    (jm(_links['names']) ?? const {}).keys.toList();

/// {repo, commit}.
Json get placeLinkSource => jm(_links['source']) ?? const {};

/// 띄어쓰기를 지운 이름.
String normalizeName(String name) => name.replaceAll(RegExp(r'\s+'), '');

const _skipCats = {'food', 'cafe', 'stay'};

/// 화면 문구(번역 키).
abstract final class PlaceLinkText {
  static const udo = '우도 안의 장소예요. 렌터카·전세버스와 우도 안에서 빌리는 이동수단은 운행이 제한될 수 있어요.';
  static const oreumActs = '차로 오르기·취사·야영을 제한하는 고시의 오름 목록에 있어요.';
  static const oreumRest = '자연휴식년제 고시에 나오는 오름이에요. 지금 출입이 제한되는지 확인하세요.';
  static const fishing = '낚시통제구역 목록에 있는 곳이에요.';
  static const park = '도립공원의 이름과 같은 장소예요. 공원 안에서 금지되는 행위를 규제 카드에서 볼 수 있어요.';
  static const other = '이 장소의 이름이 규제 카드에 있어요.';
  static const check = '방문 전 체크';
  static const card = '규제 카드 보기';
  static const all = [
    udo,
    oreumActs,
    oreumRest,
    fishing,
    park,
    other,
    check,
    card,
  ];
}

class PlaceRuleLink {
  const PlaceRuleLink({
    required this.cardId,
    required this.title,
    required this.note,
    required this.action,
    required this.query,
  });
  final String cardId;

  /// 카드 제목(한국어 원문).
  final String title;

  /// 한 줄 설명 · 버튼 문구 — 번역 키.
  final String note;
  final String action;

  /// The in-app address (web href `?rules=&place=…` / `?rules=cards&card=…`).
  final RulesQuery query;

  /// The web href ('?rules=&place=udo' …).
  String get href {
    final params = <String, String>{
      'rules': query.tab ?? '',
      if (query.place != null) 'place': query.place!,
      if (query.oreum != null) 'oreum': query.oreum!,
      if (query.zone != null) 'zone': query.zone!,
      if (query.card != null) 'card': query.card!,
    };
    return '?${params.entries.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
  }
}

PlaceRuleLink _linkFor(String cardId, String place) => switch (cardId) {
  _oreumActsCard => PlaceRuleLink(
    cardId: cardId,
    title: '',
    note: PlaceLinkText.oreumActs,
    action: PlaceLinkText.check,
    query: RulesQuery(tab: '', place: 'oreum', oreum: place),
  ),
  _oreumRestCard => PlaceRuleLink(
    cardId: cardId,
    title: '',
    note: PlaceLinkText.oreumRest,
    action: PlaceLinkText.check,
    query: RulesQuery(tab: '', place: 'oreum', oreum: place),
  ),
  _fishingCard => PlaceRuleLink(
    cardId: cardId,
    title: '',
    note: PlaceLinkText.fishing,
    action: PlaceLinkText.check,
    query: RulesQuery(tab: '', place: 'fishing', zone: place),
  ),
  _parkCard => PlaceRuleLink(
    cardId: cardId,
    title: '',
    note: PlaceLinkText.park,
    action: PlaceLinkText.card,
    query: RulesQuery(tab: 'cards', card: cardId),
  ),
  _ => PlaceRuleLink(
    cardId: cardId,
    title: '',
    note: PlaceLinkText.other,
    action: PlaceLinkText.card,
    query: RulesQuery(tab: 'cards', card: cardId),
  ),
};

/// 이 장소에 이어진 규제 카드 — 없으면 빈 목록(규제가 없다는 뜻이 아니다).
List<PlaceRuleLink> placeRuleLinksFor({
  required String name,
  required double lat,
  required double lon,
  String? cat,
}) {
  final out = <PlaceRuleLink>[];
  if (isUdoPlace(lat, lon)) {
    out.add(
      const PlaceRuleLink(
        cardId: udoCardId,
        title: '',
        note: PlaceLinkText.udo,
        action: PlaceLinkText.check,
        query: RulesQuery(tab: '', place: 'udo'),
      ),
    );
  }
  if (cat == null || !_skipCats.contains(cat)) {
    for (final row in jml(jm(_links['names'])?[normalizeName(name)])) {
      out.add(_linkFor(js(row['card_id']) ?? '', js(row['card_place']) ?? ''));
    }
  }
  final cards = placeLinkCards;
  return [
    for (final l in out)
      if (cards.containsKey(l.cardId))
        PlaceRuleLink(
          cardId: l.cardId,
          title: cards[l.cardId]!,
          note: l.note,
          action: l.action,
          query: l.query,
        ),
  ];
}
