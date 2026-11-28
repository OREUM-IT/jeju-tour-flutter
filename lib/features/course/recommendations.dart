/// 추천 (CourseRecommendations.tsx) + 숙소·시티투어·여행 안내
/// (CourseInfoTab.tsx · HubTravel.tsx).
library;

import 'package:flutter/material.dart';

import '../../app/menus.dart';
import '../../data/static/origins.dart';
import '../../i18n/i18n.dart';
import '../../models/course_place.dart';
import '../../theme/tokens.dart';
import '../../ui/bilingual.dart';
import '../../ui/buttons.dart';
import '../../ui/common.dart' show openLink;
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/pressable.dart';
import '../../ui/selection.dart';
import 'course_ctx.dart';
import 'day_section.dart' show MarketNotice;
import 'engine/crowd_order.dart';
import 'engine/hub_travel.dart';
import 'engine/jeju.dart';
import 'engine/schedule.dart';
import 'engine/stable_sort.dart';
import 'hub_directory.dart';
import 'transport_view.dart' show AirlineStatisticsView;
import 'widgets.dart';

class CourseRecommendations extends StatelessWidget {
  const CourseRecommendations({super.key, required this.ctx});
  final CourseCtx ctx;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final d = ctx.draft;
    final ids = recommend(d, ctx.places, ctx.today);
    final suggested = [
      for (final id in crowdOrder(
        d.copyWith(placeIds: ids),
        ctx.places,
        ctx.today,
        ctx.crowd,
        ctx.legs.legOf,
      ))
        if (ctx.byId[id] case final p? when p.cat != CourseCat.stay) p,
    ];
    final picks =
        (ctx.places.where((p) => p.cat != CourseCat.stay && p.auto).toList()
              ..sortStable(
                (a, b) => _rank(a, 99999).compareTo(_rank(b, 99999)),
              ))
            .take(12)
            .toList();
    final missing = suggested.where((p) => !ctx.store.has(p.id)).toList();
    return Pad(
      top: 24,
      bottom: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('추천'), style: pageTitle(context)),
          const SizedBox(height: 8),
          Text(
            t('마음에 드는 장소를 담아 나만의 일정을 만들어 보세요.'),
            style: label(context, color: k.fgMuted),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: k.primaryWeak,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t('여행 날짜에 맞춘 추천 코스'), style: sectionTitle(context)),
                const SizedBox(height: 12),
                Text(
                  suggested.isNotEmpty
                      ? suggested.map((p) => p.name).join(' → ')
                      : t('일정 정보를 조정하면 추천 코스를 확인할 수 있어요.'),
                  style: label(context).copyWith(height: 1.625),
                ),
                const SizedBox(height: 12),
                OreumButton(
                  block: true,
                  onPressed: missing.isEmpty
                      ? null
                      : () async {
                          await ctx.store.replace([
                            ...d.placeIds,
                            ...missing.map((p) => p.id),
                          ]);
                          ctx.flash(t('추천 장소를 담았어요. 담은 장소에서 일정을 생성하세요.'));
                          ctx.goTab(CourseTab.basket);
                        },
                  child: Text(
                    t(
                      suggested.isNotEmpty && missing.isEmpty
                          ? '모두 담았어요'
                          : '추천 코스 담기',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(t('이미 담은 장소와 숙소는 유지됩니다.'), style: caption(context)),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(t('추천 장소'), style: sectionTitle(context)),
          const SizedBox(height: 12),
          for (final (i, p) in picks.indexed) ...[
            if (i > 0) Divider(height: 1, color: k.line),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Pressable(
                      onTap: () => ctx.openPlace(context, p.id),
                      borderRadius: BorderRadius.circular(8),
                      builder: (_, s) => ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              p.name,
                              style: body(context, w: FontWeight.w600),
                            ),
                            Text(
                              '${ctx.zoneName(p.zone)} · ${durLabel(p.stay)}',
                              style: caption(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OreumButton(
                    size: ButtonSize.sm,
                    variant: ctx.store.has(p.id)
                        ? ButtonVariant.secondary
                        : ButtonVariant.primary,
                    semanticLabel: t(
                      ctx.store.has(p.id) ? '{name} 일정에서 빼기' : '{name} 일정에 담기',
                      {'name': p.name},
                    ),
                    onPressed: () async {
                      final on = await ctx.store.toggle(p.id);
                      ctx.flash(
                        t(on ? '일정에 담았어요: {name}' : '코스에서 뺐어요: {name}', {
                          'name': p.name,
                        }),
                      );
                    },
                    child: Text(t(ctx.store.has(p.id) ? '담음 ✓' : '일정에 담기')),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          Disclosure(
            boxed: false,
            title: t('숙소·시티투어·여행 안내'),
            child: CourseInfoTab(ctx: ctx),
          ),
        ],
      ),
    );
  }
}

class CourseInfoTab extends StatefulWidget {
  const CourseInfoTab({super.key, required this.ctx});
  final CourseCtx ctx;
  @override
  State<CourseInfoTab> createState() => _CourseInfoTabState();
}

class _CourseInfoTabState extends State<CourseInfoTab> {
  int _tourAt = 0, _stayAt = 0;

  Widget _section(
    BuildContext context,
    String title, {
    String? meta,
    String? desc,
    required List<Widget> children,
  }) => Padding(
    padding: const EdgeInsets.only(top: 32),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(child: Text(title, style: sectionTitle(context))),
            if (meta != null) Text(meta, style: UiText.meta(context.tokens)),
          ],
        ),
        if (desc != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              desc,
              style: label(context, color: context.tokens.fgMuted),
            ),
          ),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final ctx = widget.ctx;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final tours = [
      for (final x in cityTours)
        (x: x, matched: matchStops(x.stops, ctx.places)),
    ];
    final stays = ctx.places.where((p) => p.cat == CourseCat.stay).toList()
      ..sortStable((a, b) => (b.pop ?? 0).compareTo(a.pop ?? 0));
    final ti = _tourAt.clamp(0, tours.length - 1);
    final si = stays.isEmpty ? 0 : _stayAt.clamp(0, stays.length - 1);
    final tour = tours[ti];
    final stay = stays.isEmpty ? null : stays[si];
    final stayOn = stay != null && ctx.draft.placeIds.contains(stay.id);
    final stayPage = stay == null ? null : placePageUrl(stay);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t('여행 정보'), style: pageTitle(context)),
        Container(
          margin: const EdgeInsets.only(top: 20),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: k.fill,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t('선택한 지역'), style: caption(context, w: FontWeight.w600)),
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: k.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: k.line),
                ),
                child: Row(
                  children: [
                    OreumIcon('map-pin', size: 16, color: k.primary),
                    const SizedBox(width: 8),
                    Text(t('제주'), style: body(context, w: FontWeight.w700)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(t('광역 관문'), style: caption(context, w: FontWeight.w600)),
              for (final h in [hubAir, hubPort])
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            t(h.name),
                            style: body(context, w: FontWeight.w700),
                          ),
                          OreumBadge(
                            t(h.key == 'airport' ? '항공' : '배'),
                            tone: BadgeTone.blue,
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${h.lat.toStringAsFixed(4)}, ${h.lon.toStringAsFixed(4)}',
                            style: caption(context),
                          ),
                          TextLink(
                            t('길찾기'),
                            icon: 'navigation',
                            small: true,
                            external: true,
                            onPressed: () =>
                                openLink(context, kakaoToUrl(h.name, h)),
                          ),
                        ],
                      ),
                      Text(
                        t(
                          h.key == 'airport'
                              ? '도착층 렌터카 셔틀 탑승장에서 업체 셔틀(5~10분)로 렌터카하우스 이동 후 인수'
                              : '항구 앞 렌터카 업체는 적음 — 터미널 인수(딜리버리) 예약 또는 공항 렌터카하우스(차량 약 15분)',
                        ),
                        style: caption(context),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        _section(
          context,
          t('제주 시티투어'),
          meta: t('{n}개 코스', {'n': cityTours.length}),
          children: [
            Pager(
              index: ti,
              total: tours.length,
              onChanged: (i) => setState(() => _tourAt = i),
              prevLabel: t('이전 코스'),
              nextLabel: t('다음 코스'),
            ),
            const SizedBox(height: 8),
            _TourCard(
              key: ValueKey(tour.x.name),
              tour: tour.x,
              matched: tour.matched,
              onPut: () async {
                final ids = tour.matched.map((p) => p.id).toList();
                await ctx.store.replace(
                  {...ctx.draft.placeIds, ...ids}.toList(),
                );
                ctx.flash(
                  t('「{name}」 경유지 {n}곳을 담았어요', {
                    'name': tour.x.name,
                    'n': ids.length,
                  }),
                );
                ctx.goTab(CourseTab.basket);
              },
            ),
            const SizedBox(height: 12),
            Text(t('출처: 전국시티투어정보표준데이터 (공공데이터포털)'), style: micro(context)),
          ],
        ),
        _section(
          context,
          t('제주 숙소'),
          meta: t('{n}곳', {'n': stays.length}),
          desc: t(
            '앱 장소 목록의 숙박 장소를 방문객 집계 순으로 보여요. 「숙소로 지정」을 누르면 코스의 그날 밤 숙소가 돼요.',
          ),
          children: [
            Pager(
              index: si,
              total: stays.length,
              onChanged: (i) => setState(() => _stayAt = i),
              prevLabel: t('이전 숙소'),
              nextLabel: t('다음 숙소'),
            ),
            if (stay != null)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(16),
                decoration: panelBox(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Kicker(t('앱 장소')),
                    const SizedBox(height: 4),
                    Text(
                      stay.name,
                      style: body(
                        context,
                        w: FontWeight.w700,
                      ).copyWith(fontSize: 17),
                    ),
                    Text(
                      '${ctx.zoneName(stay.zone)} · ${(stay.kind ?? '').isNotEmpty ? t(stay.kind!) : t('숙박')}',
                      style: label(context, color: k.fgMuted),
                    ),
                    Text(
                      t('공항에서 {km}km', {
                        'km':
                            (straightKm(hubAir, stay.position) * 10).round() /
                            10,
                      }),
                      style: caption(context, color: k.fgSubtle),
                    ),
                    Wrap(
                      spacing: 20,
                      children: [
                        if (stayPage != null)
                          ExternalLink(t('지도'), stayPage, small: false),
                        ExternalLink(
                          t('숙박 예약'),
                          stayQueryUrl(stay.koName),
                          small: false,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    OreumButton.icon(
                      block: true,
                      size: ButtonSize.lg,
                      icon: stayOn ? 'check' : 'plus',
                      variant: stayOn
                          ? ButtonVariant.primary
                          : ButtonVariant.secondary,
                      onPressed: () async {
                        final now = await ctx.store.toggle(stay.id);
                        ctx.flash(
                          t(
                            now ? '숙소로 지정했어요: {name}' : '숙소 지정을 해제했어요: {name}',
                            {'name': stay.name},
                          ),
                        );
                      },
                      child: Text(t(stayOn ? '지정됨' : '숙소로 지정')),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final l in Booking.stay)
                  LinkChip(t(l.label), l.href, filled: false),
              ],
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 32),
          child: HubTravelInfo(ctx: ctx),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 32),
          child: PublicDataDirectory(ctx: ctx),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 32),
          child: HubApiDirectory(ctx: ctx),
        ),
        _section(
          context,
          t('제주 배편 요약'),
          children: [
            Container(
              decoration: panelBox(context),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 600),
                  child: Table(
                    defaultColumnWidth: const IntrinsicColumnWidth(),
                    children: [
                      TableRow(
                        decoration: BoxDecoration(color: k.fillWeak),
                        children: [
                          for (final h in ['출발항', '소요', '운항', '첫 배', '선사 (선박)'])
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Text(
                                t(h),
                                style: caption(
                                  context,
                                  color: k.fgSubtle,
                                  w: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                      for (final o in shipOrigins)
                        TableRow(
                          decoration: BoxDecoration(
                            border: Border(top: BorderSide(color: k.line)),
                          ),
                          children: [
                            for (final c in [
                              '${t(o.label)} → ${t('제주항')}',
                              o.note != null ? t(o.note!) : durLabel(o.dur),
                              t(o.freq ?? ''),
                              '${t(o.first ?? '')}${o.last != null ? ' / ${t(o.last!)}' : ''}',
                              o.airlines != null ? t(o.airlines!) : '',
                            ])
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 220,
                                  ),
                                  child: Text(c, style: caption(context)),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(t('차를 싣는 카페리는 선적·하선에 30분 정도 더 걸려요.'), style: micro(context)),
            Align(
              alignment: Alignment.centerLeft,
              child: ExternalLink(
                t(Booking.ship.label),
                Booking.ship.href,
                small: false,
              ),
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.only(top: 32),
          child: AirlineStatisticsView(),
        ),
        _section(
          context,
          t('관광 안내'),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final l in Booking.info)
                  LayoutBuilder(
                    builder: (context, _) => LinkChip(t(l.label), l.href),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              t(
                '장소·영업시간·방문객 집계: 앱 데이터(카카오맵·OpenStreetMap·제주 관광객 도착 집계) · 뱃지: 한국관광 100선(2025~2026, 문체부·한국관광공사), 유네스코 세계자연유산, 열린관광지(한국관광공사), 무장애여행정보(제주특별자치도) · 날씨: 기상청 단기·중기예보(오름잇 재가공)·Open-Meteo(CC BY 4.0) · 도로 구간: OpenStreetMap(ODbL) 공개 OSRM',
              ),
              style: micro(context),
            ),
          ],
        ),
      ],
    );
  }
}

class _TourCard extends StatefulWidget {
  const _TourCard({
    super.key,
    required this.tour,
    required this.matched,
    required this.onPut,
  });
  final CityTour tour;
  final List<CoursePlace> matched;
  final VoidCallback onPut;
  @override
  State<_TourCard> createState() => _TourCardState();
}

class _TourCardState extends State<_TourCard> {
  bool _open = false;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final x = widget.tour;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    Widget row(String name, String value) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 40,
            child: Text(
              name,
              style: caption(context, color: k.fgSubtle, w: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(value, style: caption(context))),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: panelBox(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Kicker(t(x.kind)),
          const SizedBox(height: 4),
          Text(
            t(x.name),
            style: body(context, w: FontWeight.w700).copyWith(fontSize: 17),
          ),
          if (x.tags.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final g in x.tags) OreumTag(t(g))],
              ),
            ),
          const SizedBox(height: 12),
          Text(
            t(x.route),
            maxLines: _open ? null : 3,
            overflow: _open ? null : TextOverflow.ellipsis,
            style: label(context, color: k.fgMuted).copyWith(height: 1.625),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextLink(
              _open ? t('접기') : t('경로 전체 보기'),
              onPressed: () => setState(() => _open = !_open),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: k.line)),
            ),
            child: Column(
              children: [
                row(t('탑승'), t(x.board)),
                row(t('운행'), x.time),
                row(t('요금'), t(x.fare)),
              ],
            ),
          ),
          Wrap(
            spacing: 20,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ExternalLink(t('홈페이지'), x.url, small: false),
              TextLink(
                x.tel,
                icon: 'phone',
                onPressed: () => openLink(context, 'tel:${x.tel}'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          OreumButton.icon(
            block: true,
            size: ButtonSize.lg,
            icon: 'plus',
            onPressed: widget.matched.isEmpty ? null : widget.onPut,
            child: Text(t('코스빌더에 넣기')),
          ),
          const SizedBox(height: 8),
          Text(
            widget.matched.isNotEmpty
                ? t('경유지 중 앱에 있는 장소 {n}곳을 코스에 담아요', {
                    'n': widget.matched.length,
                  })
                : t('이 코스가 들르는 곳이 아직 앱에 없어 담을 수 없어요'),
            style: caption(context, color: k.fgSubtle),
          ),
          Text(
            t('기준일 {date} · 시티투어는 버스 시간에 맞춰 움직여서 코스빌더의 일정 시간은 참고용이에요', {
              'date': x.date,
            }),
            style: micro(context),
          ),
        ],
      ),
    );
  }
}

/// 여행 날짜에 맞는 장날 + 관광안내소 (HubTravelInfo).
class HubTravelInfo extends StatefulWidget {
  const HubTravelInfo({super.key, required this.ctx});
  final CourseCtx ctx;
  @override
  State<HubTravelInfo> createState() => _HubTravelInfoState();
}

class _HubTravelInfoState extends State<HubTravelInfo> {
  String? _picked;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final ctx = widget.ctx;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final dates = tripDates(ctx.draft, ctx.today);
    final selected = dates.contains(_picked) ? _picked! : dates.first;
    final hub = HubTravel.instance;
    final markets = hub.markets
        .where((m) => marketDay(m, selected) == true)
        .toList();
    String search(String name) =>
        'https://map.kakao.com/link/search/${Uri.encodeComponent(name)}';
    Widget source(String kind, String asOf) {
      final s = hub.sources[kind];
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${t('자료 기준 {date}', {'date': asOf})} · ',
              style: micro(context),
            ),
            if (s != null) ExternalLink(t(s.title), s.url),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t('여행 날짜에 맞는 장날'), style: sectionTitle(context)),
        const SizedBox(height: 4),
        Text(
          t('2021년 서귀포시 자료의 정기 장날을 여행 날짜와 대조합니다. 현재 영업 여부는 확인이 필요합니다.'),
          style: label(context, color: k.fgMuted),
        ),
        const SizedBox(height: 12),
        PanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OreumSelect<String>(
                label: t('여행 날짜'),
                value: selected,
                options: [for (final d in dates) SelectOption(d, dateLabel(d))],
                onChanged: (v) => setState(() => _picked = v),
              ),
              for (final m in markets)
                Builder(
                  builder: (context) {
                    CoursePlace? place;
                    for (final p in ctx.places) {
                      if (marketFor(p)?.name == m.name) place = p;
                    }
                    final added =
                        place != null && ctx.draft.placeIds.contains(place.id);
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: k.line)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t(m.name),
                                  style: body(context, w: FontWeight.w700),
                                ),
                                Wrap(
                                  children: [
                                    Text(
                                      '${m.daily ? t('매일') : t('매월 날짜 끝자리 {days}일', {'days': m.days.join('·')})} · ',
                                      style: caption(
                                        context,
                                        color: k.fgSubtle,
                                      ),
                                    ),
                                    Bilingual(m.address),
                                  ],
                                ),
                                MarketNotice(name: m.name),
                                ExternalLink(t('지도'), search('서귀포 ${m.name}')),
                              ],
                            ),
                          ),
                          if (place != null)
                            MiniChip(
                              label: added ? t('담김') : t('코스에 담기'),
                              icon: added ? 'check' : 'plus',
                              onPressed: added
                                  ? null
                                  : () async {
                                      final p = place!;
                                      await ctx.store.add(p.id);
                                      ctx.flash(
                                        t('코스에 담았어요: {name}', {'name': p.name}),
                                      );
                                    },
                            ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: MarketNotice(name: '성산오일시장'),
        ),
        Text(
          t('담은 장소는 기존 코스 끝에 추가됩니다. 원하는 날짜의 일정인지 코스 탭에서 확인하세요.'),
          style: micro(context),
        ),
        source('markets', '2021-11-24'),
        const SizedBox(height: 16),
        Disclosure(
          icon: 'info',
          title: '${t('관광안내소 찾기')} · ${hub.offices.length}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('안내소 운영시간은 2021년 자료입니다. 지도에서 현재 위치와 운영시간을 다시 확인하세요.'),
                style: micro(context),
              ),
              for (final o in hub.offices)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: k.line)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t('${o['name']}'),
                              style: label(context, w: FontWeight.w600),
                            ),
                            Text(
                              t('${o['hours']}'),
                              style: caption(context, color: k.fgSubtle),
                            ),
                          ],
                        ),
                      ),
                      ExternalLink(t('지도'), search('제주 ${o['name']} 관광안내소')),
                    ],
                  ),
                ),
              source('offices', '2021-02-18'),
            ],
          ),
        ),
      ],
    );
  }
}

/// `p.popRank || fallback` — a popRank of 0 counts as unranked.
int _rank(CoursePlace p, int fallback) {
  final r = p.popRank;
  return r == null || r == 0 ? fallback : r;
}
