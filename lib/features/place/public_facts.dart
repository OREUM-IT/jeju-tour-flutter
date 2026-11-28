/// 공공자료 inside 「더 알아보기」: PublicPlaceFacts (HubDirectory.tsx,
/// GET /api/course/public-data/place/:id?v=3, never for hub-* ids) with the
/// summary rules of src/shared/public-facts.ts, and HubPlaceFacts
/// (HubTravel.tsx: 전통시장 장날 · 해수욕장 facts by exact name/alias).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/course_place.dart';
import '../../models/hub.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/pressable.dart';
import 'hub_travel_data.dart';
import 'links.dart';
import 'place_logic.dart' show groupInt;

const _units = <String, String>{
  '주차가능수': '대',
  '주차장(대)': '대',
  '주차구획수': '면',
  '화장실(동)': '동',
  '샤워장': '곳',
  '식수대': '곳',
  '수용인원수': '명',
  '2025년 이용객': '명',
  '가격1': '원',
  '가격2': '원',
  '가격3': '원',
  '가격4': '원',
  '어른관람료': '원',
  '주차기본요금': '원',
  '추가단위요금': '원',
  '1일주차권요금': '원',
};

/// publicFactValue — y/n → 있음/없음, bare numbers get their unit.
String publicFactValue(String label, String value) {
  final v = value.trim();
  if (RegExp(r'^[yn]$', caseSensitive: false).hasMatch(v)) {
    return v.toLowerCase() == 'y' ? '있음' : '없음';
  }
  final unit = _units[label];
  if (unit != null && RegExp(r'^\d+$').hasMatch(value)) {
    return '${groupInt(int.parse(value))}$unit';
  }
  return value;
}

const _labels = <String, String>{
  '장애인주차구역': '장애인 주차장',
  '장애인주차구역보유여부': '장애인 주차장',
  '장애인화장실': '장애인 화장실',
  '주차가능수': '주차 규모',
  '주차장(대)': '주차 규모',
  '운영시작일자': '해수욕장 개장일',
  '운영종료일자': '해수욕장 폐장일',
  '체크인시간': '체크인',
  '체크아웃시간': '체크아웃',
  '조식여부': '조식',
  '노키즈존': '노키즈존',
  '화장실(동)': '화장실',
  '샤워장': '샤워장',
  '식수대': '식수대',
  '휠체어 대여 여부': '휠체어 대여',
  '공공편익시설정보': '편의시설',
  '휴관정보': '휴관일',
  '어른관람료': '성인 관람료',
};

class PublicFact {
  const PublicFact(this.label, this.value, this.asOf, this.source);
  final String label, value, asOf, source;
}

final _top = RegExp('체크|영업시간|메뉴·가격|쉬는 시간');

/// publicFactSummary(records, limit = 6).
List<PublicFact> publicFactSummary(List<HubRecord> records, [int limit = 6]) {
  final seen = <String>{};
  final enriched = [
    for (final r in records)
      () {
        final facts = [...r.facts];
        String? value(String key) {
          for (final f in r.facts) {
            if (f.label == key) return f.value.trim();
          }
          return null;
        }

        bool has(String? s) => s != null && s.isNotEmpty;
        for (final (label, start, end) in const [
          ('평일 영업시간', '평일오픈시간', '평일클로즈시간'),
          ('주말 영업시간', '주말오픈시간', '주말클로즈시간'),
          ('쉬는 시간', '휴식시작시간', '휴식종료시간'),
        ]) {
          if (has(value(start)) && has(value(end))) {
            facts.insert(0, HubFact(label, '${value(start)} ~ ${value(end)}'));
          }
        }
        for (var i = 4; i >= 1; i--) {
          final menu = value('메뉴$i'), price = value('가격$i');
          if (has(menu) && has(price)) {
            facts.insert(
              0,
              HubFact('메뉴·가격 $i', '$menu · ${publicFactValue('가격$i', price!)}'),
            );
          }
        }
        return (r: r, facts: facts);
      }(),
  ];
  final sorted = [for (var i = 0; i < enriched.length; i++) (i, enriched[i])]
    ..sort((a, b) {
      final c = b.$2.r.asOf.compareTo(a.$2.r.asOf);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
  final out = <PublicFact>[];
  for (final (_, e) in sorted) {
    for (final f in e.facts) {
      final label =
          _labels[f.label] ??
          (RegExp(r'^메뉴·가격 [1-4]$').hasMatch(f.label) ||
                  const ['평일 영업시간', '주말 영업시간', '쉬는 시간'].contains(f.label)
              ? f.label
              : null);
      if (label == null ||
          seen.contains(label) ||
          f.value.isEmpty ||
          f.value.length > 100) {
        continue;
      }
      seen.add(label);
      out.add(
        PublicFact(
          label,
          publicFactValue(f.label, f.value),
          e.r.asOf,
          e.r.source,
        ),
      );
    }
  }
  final ranked = [for (var i = 0; i < out.length; i++) (i, out[i])]
    ..sort((a, b) {
      int rank(PublicFact f) => _top.hasMatch(f.label) ? 0 : 1;
      final c = rank(a.$2) - rank(b.$2);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
  return [for (final e in ranked.take(limit)) e.$2];
}

/// GET /api/course/public-data/place/:id?v=3.
class PublicFacts {
  const PublicFacts(this.raw);
  final JsonMap raw;
  List<HubRecord> get records =>
      asList(raw['records']).map(HubRecord.fromJson).toList();
  List<HubRecord> get nearby =>
      asList(raw['nearby']).map(HubRecord.fromJson).toList();
  List<JsonMap> get sources => asMaps(raw['sources']);
  JsonMap? get menuPrice => asMapOrNull(raw['menuPrice']);
}

final _factsCache = <String, PublicFacts>{};

Widget _details(
  BuildContext context, {
  required String title,
  required bool open,
  required VoidCallback onTap,
  required List<Widget> children,
}) {
  final k = context.tokens;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Pressable(
        onTap: onTap,
        toggled: open,
        builder: (_, _) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: OreumType.label
                      .weight(FontWeight.w600)
                      .copyWith(color: k.fg),
                ),
              ),
              Icon(
                open ? Icons.expand_less : Icons.expand_more,
                size: 18,
                color: k.fgSubtle,
              ),
            ],
          ),
        ),
      ),
      if (open) ...children,
    ],
  );
}

class PublicPlaceFacts extends ConsumerStatefulWidget {
  const PublicPlaceFacts({super.key, required this.place});
  final CoursePlace place;
  @override
  ConsumerState<PublicPlaceFacts> createState() => _PublicPlaceFactsState();
}

class _PublicPlaceFactsState extends ConsumerState<PublicPlaceFacts> {
  PublicFacts? _data;
  bool _loading = false;
  bool _error = false;
  bool _nearbyOpen = false, _allOpen = false;

  bool get _hub => widget.place.id.startsWith('hub-');

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    if (_hub) return;
    final id = widget.place.id;
    final c = _factsCache[id];
    if (c != null) {
      _data = c;
      return;
    }
    setState(() {
      _loading = true;
      _error = false;
    });
    ref
        .read(apiClientProvider)
        .get(
          '/course/public-data/place/${Uri.encodeComponent(id)}',
          query: {'v': 3},
        )
        .then((d) {
          final f = PublicFacts(asMap(d));
          _factsCache[id] = f;
          if (mounted) {
            setState(() {
              _data = f;
              _loading = false;
            });
          }
        })
        .catchError((Object _) {
          if (mounted) {
            setState(() {
              _loading = false;
              _error = true;
            });
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final p = widget.place;
    final isFood = p.cat == CourseCat.food || p.cat == CourseCat.cafe;
    final isStay = p.cat == CourseCat.stay;
    final label = OreumType.label.copyWith(color: k.fg, height: 1.625);
    final micro = OreumType.micro.copyWith(color: k.fgSubtle);
    Widget knownHours() => isFood && p.hours != null
        ? Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${t('영업시간')}\n',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: p.hours),
              ],
            ),
            style: label,
          )
        : const SizedBox.shrink();
    final box = BoxDecoration(
      color: k.fill,
      borderRadius: BorderRadius.circular(16),
    );
    if (_hub) {
      if (!isStay) return const SizedBox.shrink();
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: box,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('체크인·숙박 안내'),
              style: label.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(t('체크인·체크아웃 시간은 예약처에 확인하세요.'), style: label),
            const SizedBox(height: 8),
            Text(
              t('객실요금·잔여 객실은 예약 날짜와 인원에 따라 달라집니다. 예약처에서 확인하세요.'),
              style: label,
            ),
          ],
        ),
      );
    }
    if (_loading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          knownHours(),
          Semantics(
            liveRegion: true,
            child: Text(
              t('방문 정보 불러오는 중…'),
              style: OreumType.caption.copyWith(color: k.fgSubtle),
            ),
          ),
        ],
      );
    }
    if (_error) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          knownHours(),
          Pressable(
            onTap: _load,
            borderRadius: BorderRadius.circular(8),
            builder: (_, _) => Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                t('방문 정보 다시 불러오기'),
                style: label.copyWith(decoration: TextDecoration.underline),
              ),
            ),
          ),
        ],
      );
    }
    final r = _data;
    if (r == null) return const SizedBox.shrink();
    final records = r.records, nearby = r.nearby;
    if (!isFood && !isStay && records.isEmpty && nearby.isEmpty) {
      return const SizedBox.shrink();
    }
    final summary = publicFactSummary(records)
        .where((f) => !(isFood && p.hours != null && f.label.contains('영업시간')))
        .toList();
    final price = r.menuPrice;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: box,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t(
              isFood
                  ? '메뉴·영업 안내'
                  : isStay
                  ? '체크인·숙박 안내'
                  : '시설·이용 안내',
            ),
            style: label.copyWith(fontWeight: FontWeight.w700),
          ),
          if (isFood) ...[
            const SizedBox(height: 12),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${t('영업시간')}\n',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text:
                        (p.hours != null
                                ? translatePublicText(t.call, p.hours!)
                                : '')
                            .ifEmpty(
                              summary.any((f) => f.label.contains('영업시간'))
                                  ? t('자료 기준 영업시간은 아래에서 확인하세요.')
                                  : t('영업시간 정보가 없습니다. 방문 전 매장에 확인하세요.'),
                            ),
                  ),
                ],
              ),
              style: label,
            ),
            const SizedBox(height: 8),
            if (price != null) ...[
              Text(
                t('수집 메뉴 가격 범위'),
                style: label.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                t.krw(
                  '${groupInt(asInt(price['min']))}${asInt(price['max']) != asInt(price['min']) ? '~${groupInt(asInt(price['max']))}' : ''}${t('원')}',
                ),
                style: label,
              ),
              Text(
                '${t('자료 기준')}: ${asString(price['asOf'])} · ${t('1인 식사비가 아닌 수집 메뉴의 가격 범위입니다.')}',
                style: micro,
              ),
              SheetLink(
                label: t('최신 메뉴·가격 확인'),
                url: asString(price['url']),
                external: false,
                underline: true,
                minHeight: 44,
                style: OreumType.label.weight(FontWeight.w400),
              ),
            ] else if (!summary.any((f) => f.label.startsWith('메뉴·가격')))
              Text(
                t('확인된 메뉴 가격이 없습니다. 매장 메뉴판에서 확인하세요.'),
                style: OreumType.caption.copyWith(color: k.fgMuted),
              ),
          ],
          if (isStay) ...[
            const SizedBox(height: 12),
            if (!summary.any((f) => f.label == '체크인' || f.label == '체크아웃'))
              Text(t('체크인·체크아웃 시간은 예약처에 확인하세요.'), style: label),
            const SizedBox(height: 8),
            Text(
              t('객실요금·잔여 객실은 예약 날짜와 인원에 따라 달라집니다. 예약처에서 확인하세요.'),
              style: OreumType.caption.copyWith(color: k.fgMuted),
            ),
          ],
          if (summary.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final f in summary)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 10,
                      child: Text(
                        t(f.label),
                        style: label.copyWith(color: k.fgMuted),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 14,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            translatePublicText(t.call, f.value),
                            style: label,
                          ),
                          Text('${t('자료 기준')}: ${f.asOf}', style: micro),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (nearby.isNotEmpty)
            _details(
              context,
              title: t('주변 주차장·안내소·도로 안전'),
              open: _nearbyOpen,
              onTap: () => setState(() => _nearbyOpen = !_nearbyOpen),
              children: [
                Text(
                  t(
                    '직선거리 기준 주변 시설입니다. 주차 면수는 빈자리가 아니며, 결빙 자료는 현재 도로 통제가 아닙니다.',
                  ),
                  style: micro,
                ),
                const SizedBox(height: 8),
                for (final x in nearby)
                  PublicRecordView(r: x, sources: r.sources),
              ],
            ),
          if (records.isNotEmpty)
            _details(
              context,
              title: t('전체 공공자료·출처 보기'),
              open: _allOpen,
              onTap: () => setState(() => _allOpen = !_allOpen),
              children: [
                Text(
                  t('요약은 항목별 최신 자료 기준입니다. 출처마다 조사 범위와 값이 다를 수 있습니다.'),
                  style: micro,
                ),
                const SizedBox(height: 8),
                for (final x in records)
                  PublicRecordView(r: x, sources: r.sources),
              ],
            ),
          const SizedBox(height: 4),
          Text(
            t('등록 정보는 자료 기준일 이후 달라질 수 있습니다. 가격·운영시간·접근성은 방문 전 확인하세요.'),
            style: micro,
          ),
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

String _mapUrl(HubRecord r) => r.lat != null && r.lon != null
    ? 'https://map.kakao.com/link/to/${Uri.encodeComponent(r.name)},${r.lat},${r.lon}'
    : 'https://map.kakao.com/link/search/${Uri.encodeComponent('${r.address} ${r.name}')}';

/// PublicRecord (view only — the sheet's records have no 담기).
class PublicRecordView extends StatelessWidget {
  const PublicRecordView({super.key, required this.r, required this.sources});
  final HubRecord r;
  final List<JsonMap> sources;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    JsonMap? source;
    for (final s in sources) {
      if (s['id'] == r.source) source = s;
    }
    final label = OreumType.label.copyWith(color: k.fg, height: 1.625);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t(r.name), style: label.copyWith(fontWeight: FontWeight.w700)),
          if (r.address.isNotEmpty)
            Text(
              translatePublicText(t.call, r.address),
              style: label.copyWith(color: k.fgMuted),
            ),
          if (r.historical)
            Text(
              t('과거 기록입니다. 현재 운항·예약 가능 여부가 아닙니다.'),
              style: label.copyWith(
                color: k.fgMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          const SizedBox(height: 4),
          for (final f in r.facts)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 10,
                    child: Text(
                      t(f.label),
                      style: label.copyWith(color: k.fgSubtle),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 12,
                    child:
                        f.url != null && RegExp(r'^https?://').hasMatch(f.url!)
                        ? SheetLink(
                            label: translatePublicText(t.call, f.value),
                            url: f.url!,
                            external: false,
                            underline: true,
                            minHeight: 20,
                            style: OreumType.label.weight(FontWeight.w400),
                          )
                        : Text(
                            translatePublicText(
                              t.call,
                              publicFactValue(f.label, f.value),
                            ),
                            style: label,
                          ),
                  ),
                ],
              ),
            ),
          if (r.phone != null)
            SheetLink(
              label: r.phone!,
              url: telUrl(r.phone!),
              external: false,
              underline: true,
              minHeight: 44,
              style: OreumType.label.weight(FontWeight.w400),
            ),
          Wrap(
            spacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!const ['festivals', 'history', 'photos'].contains(r.kind))
                SheetLink(
                  label: t('지도'),
                  url: _mapUrl(r),
                  external: false,
                  underline: true,
                  minHeight: 44,
                ),
              if (source != null)
                SheetLink(
                  label: t(asString(source['title'])),
                  url: asString(source['url']),
                  external: false,
                  underline: true,
                  minHeight: 44,
                  style: OreumType.caption.weight(FontWeight.w400),
                ),
            ],
          ),
          if (r.asOf.isNotEmpty)
            Text(
              t('자료 기준·수집일 {date}', {'date': r.asOf}),
              style: OreumType.micro.copyWith(color: k.fgSubtle),
            ),
        ],
      ),
    );
  }
}

String _norm(String name) => name.replaceAll(RegExp(r'[\s·()]'), '');
const _marketAlias = {'중문향토오일시장': '중문오일시장', '서귀포향토오일장': '서귀포향토오일시장'};
const _beachAlias = {'곽지과물': '곽지', '월정리': '월정'};

/// marketFor — exact name or alias only (food places).
HubMarket? marketFor(CoursePlace p) {
  if (p.cat != CourseCat.food) return null;
  final n = _norm(p.nameKo ?? p.name);
  final target = _marketAlias[n] ?? n;
  for (final m in hubMarkets) {
    if (_norm(m.name) == target) return m;
  }
  return null;
}

/// beachFor — sea places, 해수욕장/해변 suffix dropped.
HubBeach? beachFor(CoursePlace p) {
  if (p.cat != CourseCat.sea) return null;
  final n = _norm(p.nameKo ?? p.name).replaceAll(RegExp(r'해수욕장$|해변$'), '');
  final target = _beachAlias[n] ?? n;
  for (final b in hubBeaches) {
    if (b.name == target) return b;
  }
  return null;
}

({String text, String url})? marketNotice(String name) => switch (name) {
  '대정오일시장' => (
    text: '대정오일장은 31일에 열고, 그 다음 달 1일은 쉽니다.',
    url:
        'https://www.visitjeju.net/kr/detail/view?contentsid=CNTS_200000000012266',
  ),
  '성산오일시장' => (
    text: '성산오일시장은 운영 재확인이 필요해 장날 추천에서 제외했습니다.',
    url: 'https://jejudatahub.net/data/view/data/985',
  ),
  _ => null,
};

/// 방문 전 확인할 정보 (HubPlaceFacts).
class HubPlaceFacts extends StatelessWidget {
  const HubPlaceFacts({super.key, required this.place});
  final CoursePlace place;

  @override
  Widget build(BuildContext context) {
    final market = marketFor(place);
    final beach = beachFor(place);
    if (market == null && beach == null) return const SizedBox.shrink();
    final k = context.tokens;
    final t = context.translator;
    String number(int? n) => n == null ? t('자료 없음') : '$n';
    final cap = OreumType.caption.copyWith(color: k.fg);
    final micro = OreumType.micro.copyWith(color: k.fgSubtle);
    Widget row(String l, String v) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 100, child: Text(l, style: cap)),
          const SizedBox(width: 4),
          Expanded(child: Text(v, style: cap)),
        ],
      ),
    );
    final src = hubTravelSources[market != null ? 'markets' : 'beaches']!;
    final notice = market == null ? null : marketNotice(market.name);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('방문 전 확인할 정보'),
            style: OreumType.caption
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
          ),
          const SizedBox(height: 8),
          if (market != null)
            row(
              t('자료상 장날'),
              market.daily
                  ? t('매일')
                  : t('매월 날짜 끝자리 {days}일', {'days': market.days.join('·')}),
            ),
          row(
            t(market != null ? '화장실' : '화장실(동)'),
            number(market?.toilets ?? beach?.toilets),
          ),
          row(t('주차 규모(대)'), number(market?.parking ?? beach?.parking)),
          if (beach != null) ...[
            row(t('샤워장(개소)'), number(beach.showers)),
            row(t('식수대(개소)'), number(beach.fountains)),
          ],
          const SizedBox(height: 4),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${t('자료 기준 {date}', {'date': market?.asOf ?? beach!.asOf})} · ',
                style: micro,
              ),
              SheetLink(
                label: t(src.title),
                url: src.url,
                external: false,
                underline: true,
                minHeight: 20,
                style: OreumType.micro.weight(FontWeight.w400),
              ),
            ],
          ),
          if (notice != null)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('${t(notice.text)} ', style: micro),
                SheetLink(
                  label: t('운영 안내'),
                  url: notice.url,
                  external: false,
                  underline: true,
                  minHeight: 20,
                  style: OreumType.micro.weight(FontWeight.w400),
                ),
              ],
            ),
          const SizedBox(height: 4),
          Text(t('과거 공공자료입니다. 현재 운영·개방 여부와 주차 여유는 방문 전 확인하세요.'), style: micro),
        ],
      ),
    );
  }
}
