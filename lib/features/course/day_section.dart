/// 📆 일자별 일정 (DaySection.tsx) — 가는 길 · 도착 후 구간 · 날씨 · 장소 ·
/// 숙소 · 돌아오는 길 · 장소 추가.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/kst.dart';
import '../../data/providers.dart';
import '../../data/static/udo_ferry.dart';
import '../../i18n/i18n.dart';
import '../../models/categories.dart';
import '../../models/course_place.dart';
import '../../models/crowd.dart';
import '../../models/json.dart';
import '../../models/weather.dart';
import '../../theme/tokens.dart';
import '../../ui/common.dart' show openLink;
import '../../ui/containers.dart';
import '../../ui/icons/cat_icons.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/selection.dart';
import '../../ui/wx_credit_widget.dart';
import '../place/entry.dart' show UdoFerryCardEntry;
import 'course_ctx.dart';
import 'engine/hub_travel.dart';
import 'engine/jeju.dart';
import 'engine/live_transport.dart' show AirUiCopy;
import 'engine/schedule.dart';
import 'widgets.dart';

String legText(Leg l, String Function(String, [Map<String, Object?>?]) t) =>
    '${t(switch (l.mode) {
      LegMode.walk => '도보',
      LegMode.transit => '대중교통',
      LegMode.own => '자가용',
      LegMode.driving => '렌트카',
    })} · ${durLabel(l.min)} · ${l.road ? t('도로 {km}km', {'km': l.km}) : t('약 {km}km', {'km': l.km})}';

String modeIcon(Leg l) => switch (l.mode) {
  LegMode.walk => 'walk',
  LegMode.transit => 'bus',
  _ => 'car',
};

class ChainCard extends StatelessWidget {
  const ChainCard({
    super.key,
    required this.chain,
    required this.title,
    required this.book,
  });
  final Chain chain;
  final String title;
  final Link book;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final x = chain.transport;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: panelBox(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Kicker(title),
          const SizedBox(height: 2),
          Text(chain.label, style: body(context, w: FontWeight.w700)),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: LinkChip(t(book.label), book.href),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: k.line)),
            ),
            child: Column(
              children: [
                for (final s in chain.steps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 48,
                          child: Text(
                            clockHM(s.localAt ?? s.at),
                            style: caption(
                              context,
                              color: k.fg,
                              w: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: s.name,
                                  style: caption(
                                    context,
                                    color: k.fg,
                                    w: FontWeight.w600,
                                  ),
                                ),
                                TextSpan(
                                  text: ' · ${s.note}',
                                  style: caption(context, color: k.fgSubtle),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Text(
            x != null
                ? '${x.name} · ${x.time} · ${t(x.planned ? AirUiCopy.planChain : '조회 당시 운항 시각을 반영했어요. 다른 구간은 예상치이며 출발 전 다시 확인해 주세요.')} (${Kst.stamp(x.checkedAt)} KST)'
                : t('시각은 평균 소요 기준 예상치예요. 예매할 때 실제 시간표를 확인하세요.'),
            style: micro(context),
          ),
        ],
      ),
    );
  }
}

class _LegLine extends StatelessWidget {
  const _LegLine({required this.leg, required this.children, this.indent = 0});
  final Leg leg;
  final List<InlineSpan> children;
  final double indent;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Padding(
      padding: EdgeInsets.only(left: indent, bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: OreumIcon(modeIcon(leg), size: 16, color: k.fgSubtle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(children: children),
              style: caption(context, color: k.fgSubtle),
            ),
          ),
        ],
      ),
    );
  }
}

WidgetSpan _route(BuildContext context, String url) => WidgetSpan(
  alignment: PlaceholderAlignment.middle,
  child: Padding(
    padding: const EdgeInsets.only(left: 4),
    child: TextLink(
      context.t('길찾기'),
      small: true,
      external: true,
      onPressed: () => openLink(context, url),
    ),
  ),
);

class WeatherLine extends StatelessWidget {
  const WeatherLine({
    super.key,
    required this.day,
    required this.w,
    required this.ctx,
  });
  final DayPlan day;
  final DayWx? w;
  final CourseCtx ctx;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final w = this.w;
    if (w == null || !w.isComplete) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OreumIcon('cloud', size: 16, color: k.fgSubtle),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              t('날씨 · 예보 범위 밖이거나 아직 불러오는 중이에요'),
              style: caption(context, color: k.fgSubtle),
            ),
          ),
        ],
      );
    }
    final rainy = isRainy(w), hot = isHot(w), windy = isWindy(w);
    final outdoor = day.stops
        .where((s) => !s.place.indoor)
        .map((s) => s.place)
        .toList();
    final inCourse = ctx.draft.placeIds.toSet();
    final icon = rainy
        ? 'rain'
        : hot
        ? 'thermometer'
        : windy
        ? 'wind'
        : (w.code != null && w.code! <= 1)
        ? 'sun'
        : 'cloud';
    final missing = w.amountsMissing;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              OreumIcon(
                icon,
                size: 20,
                color: rainy
                    ? k.primary
                    : hot
                    ? k.warning
                    : k.fgMuted,
              ),
              const SizedBox(width: 8),
              Text(t('날씨'), style: label(context, w: FontWeight.w700)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  day.zone != null
                      ? t('{zone} 권역 예보', {'zone': ctx.zoneName(day.zone!)})
                      : t('권역 예보'),
                  textAlign: TextAlign.right,
                  style: micro(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${t(wxLabel(w.code))} · ${t('최고 {n}°', {'n': w.tmax!.round()})} · '
            '${t('최저 {n}°', {'n': w.tmin!.round()})} · '
            '${t('강수 {mm}mm ({p}%)', {'mm': missing ? '–' : w.rain!.toStringAsFixed(1), 'p': w.prob!.round()})} · '
            '${t('바람 {n}m/s', {'n': missing ? '–' : w.wind!.round()})}',
            style: caption(context),
          ),
          WxCredit(
            spec: specFromSrc([
              w.src,
            ], show: missing ? const [] : const [WxShown.rain]),
          ),
          if (rainy && outdoor.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: k.line)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    t('비 예보예요. 야외 장소 {n}곳은 우산을 챙기거나 실내 장소로 바꿔 보세요.', {
                      'n': outdoor.length,
                    }),
                    style: label(context, w: FontWeight.w500),
                  ),
                  for (final p in outdoor.take(3))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            p.name,
                            style: caption(
                              context,
                              color: k.fg,
                              w: FontWeight.w600,
                            ),
                          ),
                          OreumBadge(t('야외'), tone: BadgeTone.blue),
                          ...() {
                            final alts = indoorAlternatives(
                              p,
                              ctx.places,
                              inCourse,
                            );
                            return [
                              if (alts.isNotEmpty)
                                Text(
                                  t('실내 대안'),
                                  style: caption(context, color: k.fgSubtle),
                                ),
                              for (final a in alts)
                                MiniChip(
                                  label: a.name,
                                  icon: 'plus',
                                  filled: false,
                                  onPressed: () async {
                                    await ctx.store.insertAfter(a.id, p.id);
                                    ctx.flash(
                                      t('{day}일차에 넣었어요: {name}', {
                                        'day': day.day,
                                        'name': a.name,
                                      }),
                                    );
                                  },
                                ),
                            ];
                          }(),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (hot)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                t('폭염 예보예요. 한낮 야외 일정은 줄이고 물을 챙기세요.'),
                style: label(context),
              ),
            ),
          if (windy)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                t('바람이 강해요. 해안·오름·한라산 일정은 기상 특보를 확인하세요.'),
                style: label(context),
              ),
            ),
        ],
      ),
    );
  }
}

/// UdoDayAdvice (UdoFerry.tsx) — last boat warnings for Udo stops.
class UdoDayAdvice extends StatelessWidget {
  const UdoDayAdvice({super.key, required this.day});
  final DayPlan day;
  @override
  Widget build(BuildContext context) {
    final stops = day.stops
        .where((s) => isUdoPlace(s.place.lat, s.place.lon))
        .toList();
    final overnight =
        day.lodging != null && isUdoPlace(day.lodging!.lat, day.lodging!.lon);
    if (!day.stops.any(
          (s) => needsUdoFerry(s.place.lat, s.place.lon, s.place.name),
        ) &&
        !overnight) {
      return const SizedBox.shrink();
    }
    final leave = stops.isEmpty
        ? double.nan
        : stops.map((s) => s.leave).reduce((a, b) => a > b ? a : b).toDouble();
    return FutureBuilder<UdoFerryData>(
      future: UdoFerryData.load(),
      builder: (context, snap) {
        final k = context.tokens;
        String t(String key) => context.t(key);
        final data = snap.data;
        final warning = overnight || data == null
            ? null
            : udoReturnWarning(data, day.date, leave);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: warning != null ? k.dangerWeak : k.fill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                t(
                  warning == 'late'
                      ? '우도 일정이 공식 게시 막배 시각을 넘깁니다. 방문을 앞당기거나 체류 시간을 줄여 주세요.'
                      : warning == 'tight'
                      ? '우도 일정이 막배에 가깝습니다. 돌아올 항구까지 이동하고 승선할 시간을 확보해 주세요.'
                      : overnight
                      ? '우도 숙박이 포함돼 있어요. 입도일과 출도일의 배편을 각각 확인하세요.'
                      : '우도 방문에는 배 대기와 항구 이동 시간이 필요해요. 차량 반입 여부도 선사에 확인하세요.',
                ),
                style: caption(
                  context,
                  color: warning != null ? k.danger : k.fgMuted,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                t('표시된 이동 시간에는 배 대기·승선 준비 시간이 포함되지 않아요. 실제 배편에 맞춰 여유를 더해 주세요.'),
                style: caption(context),
              ),
            ),
            UdoFerryCardEntry(date: day.date),
          ],
        );
      },
    );
  }
}

/// MarketDateNote (HubTravel.tsx).
class MarketDateNote extends StatelessWidget {
  const MarketDateNote({super.key, required this.place, required this.date});
  final CoursePlace place;
  final String date;
  @override
  Widget build(BuildContext context) {
    final m = marketFor(place);
    if (m == null || m.daily) return const SizedBox.shrink();
    final on = marketDay(m, date);
    if (on == null) return const SizedBox.shrink();
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${t(on ? '자료상 이 날짜는 장날입니다.' : '자료상 이 날짜는 장날이 아닙니다. 방문일을 확인하세요.')} '
            '${t('매월 날짜 끝자리 {days}일', {'days': m.days.join('·')})} · ${m.asOf}',
            style: micro(context, color: context.tokens.fgMuted),
          ),
          MarketNotice(name: m.name),
        ],
      ),
    );
  }
}

class MarketNotice extends StatelessWidget {
  const MarketNotice({super.key, required this.name});
  final String name;
  @override
  Widget build(BuildContext context) {
    final n = marketNotice(name);
    if (n == null) return const SizedBox.shrink();
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(context.t(n.text), style: micro(context)),
        ExternalLink(context.t('운영 안내'), n.url),
      ],
    );
  }
}

/// PublicStopAdvice (HubDirectory.tsx) — GET
/// /api/course/public-data/place/:id?v=2&date=&driving=.
class PublicStopAdvice extends ConsumerStatefulWidget {
  const PublicStopAdvice({
    super.key,
    required this.place,
    required this.date,
    required this.driving,
    required this.onOpen,
  });
  final CoursePlace place;
  final String date;
  final bool driving;
  final VoidCallback onOpen;
  @override
  ConsumerState<PublicStopAdvice> createState() => _PublicStopAdviceState();
}

final _adviceCache = <String, Future<Object?>>{};

class _PublicStopAdviceState extends ConsumerState<PublicStopAdvice> {
  Future<Object?>? _f;

  String get _path =>
      '/course/public-data/place/${Uri.encodeComponent(widget.place.id)}'
      '?v=2&date=${widget.date}&driving=${widget.driving ? '1' : '0'}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load({bool force = false}) {
    if (widget.place.id.startsWith('hub-')) return;
    final p = _path;
    if (force) _adviceCache.remove(p);
    _f = _adviceCache[p] ??= ref.read(apiClientProvider).get(p).catchError((
      Object e,
    ) {
      _adviceCache.remove(p);
      throw e;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.place.id.startsWith('hub-')) return const SizedBox.shrink();
    final k = context.tokens;
    String t(String key) => context.t(key);
    return FutureBuilder<Object?>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: StatusLine(t('방문 정보 불러오는 중…')),
          );
        }
        if (snap.hasError) {
          return TextLink(
            t('방문 정보 다시 불러오기'),
            color: k.fg,
            onPressed: () => setState(() => _load(force: true)),
          );
        }
        final tips = asStrings(asMap(snap.data)['tips']);
        if (tips.isEmpty) {
          return TextLink(t('장소 상세 보기'), onPressed: widget.onOpen);
        }
        final i18n = context.translator;
        return Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: k.fill,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Semantics(
            label: t('방문 전 확인'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t('방문 전 확인'), style: label(context, w: FontWeight.w600)),
                for (final tip in tips)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 4),
                    child: Text(
                      '• ${translatePublicText(i18n.call, tip)}',
                      style: label(context),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextLink(t('시설·출처 자세히 보기'), onPressed: widget.onOpen),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AddPlace extends StatefulWidget {
  const _AddPlace({required this.day, required this.ctx});
  final DayPlan day;
  final CourseCtx ctx;
  @override
  State<_AddPlace> createState() => _AddPlaceState();
}

class _AddPlaceState extends State<_AddPlace> {
  bool _open = false;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final ctx = widget.ctx, day = widget.day;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    if (!_open) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextLink(
          t('장소 추가'),
          icon: 'plus',
          onPressed: () => setState(() => _open = true),
        ),
      );
    }
    final inCourse = ctx.draft.placeIds.toSet();
    final nq = normName(_q);
    final base = ctx.places.where(
      (p) => !inCourse.contains(p.id) && p.cat != CourseCat.stay,
    );
    final list = nq.isNotEmpty
        ? base
              .where(
                (p) =>
                    normName(p.name).contains(nq) ||
                    (p.nameKo != null && normName(p.nameKo!).contains(nq)),
              )
              .take(6)
              .toList()
        : base
              .where((p) => p.auto && (day.zone == null || p.zone == day.zone))
              .take(12)
              .toList();
    final lastId = day.stops.isNotEmpty ? day.stops.last.place.id : null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: panelBox(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: SearchField(
                  autofocus: true,
                  hint: t('이 날에 넣을 장소 검색'),
                  semanticLabel: t('이 날에 넣을 장소 검색'),
                  onChanged: (v) => setState(() => _q = v),
                ),
              ),
              TextLink(
                t('닫기'),
                color: context.tokens.fgMuted,
                onPressed: () => setState(() => _open = false),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _q.isNotEmpty
                ? t('검색 결과')
                : t('{area} 추천 장소 — 그날 마지막 장소 뒤에 들어가요', {
                    'area': day.zone != null
                        ? t('{zone} 권역', {'zone': ctx.zoneName(day.zone!)})
                        : t('제주'),
                  }),
            style: caption(context, color: context.tokens.fgSubtle),
          ),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                t('일치하는 장소가 없어요'),
                style: caption(context, color: context.tokens.fgSubtle),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in list)
                    OreumChip(
                      label: p.name,
                      leading: CatDot(p.cat),
                      onPressed: () async {
                        await ctx.store.insertAfter(p.id, lastId);
                        ctx.flash(
                          t('{day}일차에 넣었어요: {name}', {
                            'day': day.day,
                            'name': p.name,
                          }),
                        );
                        if (mounted) {
                          setState(() {
                            _q = '';
                            _open = false;
                          });
                        }
                      },
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class DaySection extends StatelessWidget {
  const DaySection({
    super.key,
    required this.day,
    required this.idx,
    required this.schedule,
    required this.ctx,
    required this.color,
  });
  final DayPlan day;
  final int idx;
  final Schedule schedule;
  final CourseCtx ctx;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final isFirst = idx == 0, isLast = idx == schedule.days.length - 1;
    final zones = ctx.weather?.zones;
    final w = day.zone != null
        ? zones?[day.zone]?[day.date]
        : zones?['JC']?[day.date];
    final first = day.stops.isNotEmpty ? day.stops.first : null;
    final stays = !isLast && day.lodging == null && day.stops.isNotEmpty
        ? nearbyStays(day.stops.last.place.position, ctx.places)
        : const <CoursePlace>[];
    final inbound = schedule.inbound, outbound = schedule.outbound;
    final children = <Widget>[];
    if (isFirst && inbound != null) {
      children.add(
        ChainCard(
          chain: inbound,
          title: t('가는 길'),
          book: inbound.mode.name == 'air' ? Booking.air : Booking.ship,
        ),
      );
      if (first?.move != null && first?.from != null) {
        children.add(
          _LegLine(
            leg: first!.move!,
            children: [
              TextSpan(
                text: t('도착 후'),
                style: caption(context, color: k.fg, w: FontWeight.w600),
              ),
              TextSpan(
                text:
                    ' ${first.from!.name} → ${first.place.name} · ${legText(first.move!, t)} ',
              ),
              _route(
                context,
                kakaoFromToUrl(
                  first.from!.name,
                  first.from!,
                  first.place.koName,
                  first.place.position,
                  google: first.place.isGoogle,
                ),
              ),
            ],
          ),
        );
      }
    }
    children.add(WeatherLine(day: day, w: w, ctx: ctx));
    children.add(UdoDayAdvice(day: day));
    if (day.stops.isEmpty) {
      children.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          decoration: panelBox(context, color: k.fillWeak),
          child: Text(
            '${t('아직 이 날 일정이 없어요')}'
            '${isFirst && inbound != null && inbound.ready > 20 * 60 ? ' — ${t('도착이 늦어 첫날은 이동·숙박만 해요')}' : ''}',
            textAlign: TextAlign.center,
            style: label(context, color: k.fgSubtle),
          ),
        ),
      );
    } else {
      children.add(
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: panelBox(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, s) in day.stops.indexed) ...[
                if (i > 0) Divider(height: 1, color: k.line),
                _StopRow(
                  ctx: ctx,
                  day: day,
                  stop: s,
                  index: i,
                  isFirst: isFirst,
                  color: color,
                ),
              ],
            ],
          ),
        ),
      );
    }
    if (!isLast) children.add(_lodging(context, stays));
    if (isLast && outbound != null) {
      final lastLeg = schedule.lastLeg, lastPlace = schedule.lastPlace;
      if (lastLeg != null && lastPlace != null) {
        children.add(
          _LegLine(
            leg: lastLeg,
            children: [
              TextSpan(
                text: t('관문으로'),
                style: caption(context, color: k.fg, w: FontWeight.w600),
              ),
              TextSpan(
                text:
                    ' ${lastPlace.name} → ${outbound.hub.name} · ${legText(lastLeg, t)} · '
                    '${t('{hm}까지 도착', {'hm': clockHM(outbound.depart - outbound.buffer)})} ',
              ),
              _route(
                context,
                kakaoFromToUrl(
                  lastPlace.name,
                  lastPlace,
                  outbound.hub.name,
                  outbound.hub,
                ),
              ),
            ],
          ),
        );
      }
      children.add(
        ChainCard(
          chain: outbound,
          title: t('돌아오는 길'),
          book: outbound.mode.name == 'air' ? Booking.air : Booking.ship,
        ),
      );
    }
    children.add(_AddPlace(day: day, ctx: ctx));
    return Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                Semantics(
                  header: true,
                  child: Text(
                    t('{n}일차', {'n': day.day}),
                    style: body(
                      context,
                      w: FontWeight.w700,
                    ).copyWith(fontSize: 17),
                  ),
                ),
                Text(
                  dateLabel(day.date),
                  style: label(context, color: k.fgSubtle, w: FontWeight.w500),
                ),
                Text(
                  '${t('{n}곳', {'n': day.stops.length})} · ${(day.km * 10).round() / 10}km',
                  style: caption(
                    context,
                    color: k.fgSubtle,
                    w: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          for (final (i, c) in children.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            c,
          ],
        ],
      ),
    );
  }

  Widget _lodging(BuildContext context, List<CoursePlace> stays) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final lodging = day.lodging;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: panelBox(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CatIcon(CourseCat.stay),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('{n}일차 숙소', {'n': day.day}),
                      style: label(context, w: FontWeight.w700),
                    ),
                    Text(
                      lodging != null
                          ? '${lodging.name} · ${t(catOf[CourseCat.stay]!.label)}${(lodging.kind ?? '').isNotEmpty ? ' · ${t(lodging.kind!)}' : ''}'
                          : t(
                              '아직 정하지 않았어요 — 지도 탭의 숙박 장소에서 「코스 숙소로 지정」을 누르거나 아래 후보를 지정하세요',
                            ),
                      style: caption(
                        context,
                        color: lodging != null ? k.fgMuted : k.fgSubtle,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (lodging != null &&
              day.lodgingFrom != null &&
              day.lodgingMove != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${day.lodgingFrom!.name} → ${lodging.name} · ${legText(day.lodgingMove!, t)}',
                style: caption(context),
              ),
            ),
          if (lodging != null)
            PublicStopAdvice(
              key: ValueKey('${lodging.id}:${day.date}'),
              place: lodging,
              date: day.date,
              driving: false,
              onOpen: () => ctx.openPlace(context, lodging.id),
            ),
          if (lodging == null && stays.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: k.line)),
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: Text(
                      t('마지막 장소 근처 후보'),
                      style: caption(context, color: k.fgSubtle),
                    ),
                  ),
                  for (final p in stays)
                    MiniChip(
                      label: p.name,
                      icon: 'plus',
                      onPressed: () async {
                        await ctx.store.add(p.id);
                        ctx.flash(t('숙소로 지정했어요: {name}', {'name': p.name}));
                      },
                    ),
                  if (day.stops.isNotEmpty)
                    ExternalLink(
                      t('지도에서 숙소 찾기'),
                      stayQueryUrl(day.stops.last.place.koName),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final l in Booking.stay.take(3))
                LinkChip(t(l.label), l.href),
            ],
          ),
        ],
      ),
    );
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.ctx,
    required this.day,
    required this.stop,
    required this.index,
    required this.isFirst,
    required this.color,
  });
  final CourseCtx ctx;
  final DayPlan day;
  final Stop stop;
  final int index;
  final bool isFirst;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final s = stop, p = s.place;
    final c = placeCategory(p);
    final cw = ctx.crowd?.on(p.id, day.date);
    final crowdBadge = cw == null || cw.level == CrowdLevel.normal
        ? null
        : OreumBadge(
            '${cw.level == CrowdLevel.busy ? '📈 ${t('혼잡 예상')}' : '🌿 ${t('여유 예상')}'} ${cw.rate.round()}%',
            tone: cw.level == CrowdLevel.busy ? BadgeTone.red : BadgeTone.green,
          );
    final hasTags =
        p.badges.isNotEmpty || s.wait > 0 || s.late || crowdBadge != null;
    final i18n = context.translator;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (index > 0 && s.move != null && s.from != null)
            _LegLine(
              leg: s.move!,
              indent: 60,
              children: [
                TextSpan(text: '${legText(s.move!, t)} '),
                _route(
                  context,
                  kakaoFromToUrl(
                    s.from!.name,
                    s.from!,
                    p.koName,
                    p.position,
                    google: p.isGoogle,
                  ),
                ),
              ],
            ),
          if (index == 0 && !isFirst && s.move != null && s.from != null)
            _LegLine(
              leg: s.move!,
              indent: 60,
              children: [
                TextSpan(
                  text:
                      '${t('숙소 {name} 출발', {'name': s.from!.name})} · ${legText(s.move!, t)}',
                ),
              ],
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 48,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      clockHM(s.arrive + s.wait),
                      style: label(context, w: FontWeight.w700),
                    ),
                    Text(
                      '~${clockHM(s.leave)}',
                      style: caption(context, color: k.fgSubtle),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          margin: const EdgeInsets.only(top: 2),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${s.order}',
                            style: micro(
                              context,
                              color: Colors.white,
                              w: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                style: body(context, w: FontWeight.w700),
                              ),
                              Row(
                                children: [
                                  CatGlyph(
                                    p.cat,
                                    fuel: p.hub?.kind == HubKind.fuel,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      '${t(c.label)} · ${t('체류 {d}', {'d': durLabel(s.stay)})}',
                                      style: caption(
                                        context,
                                        color: k.fgSubtle,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (hasTags)
                      Padding(
                        padding: const EdgeInsets.only(left: 32, top: 6),
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final b in p.badges)
                              OreumTag(
                                '${b == CourseBadge.bfj ? '♿ ' : ''}${t(badgeLabel[b]!)}',
                              ),
                            if (s.wait > 0)
                              OreumBadge(
                                t('개장 대기 {d}', {'d': durLabel(s.wait)}),
                                tone: BadgeTone.amber,
                              ),
                            ?crowdBadge,
                            if (s.late)
                              OreumBadge(
                                t('폐장 {hm} 전 마치세요', {
                                  'hm': p.close != null
                                      ? clockHM(p.close!)
                                      : '',
                                }),
                                tone: BadgeTone.red,
                              ),
                          ],
                        ),
                      ),
                    if (p.hours != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 32, top: 4),
                        child: Text(
                          translatePublicText(i18n.call, p.hours!),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: micro(context),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(left: 32),
                      child: MarketDateNote(place: p, date: day.date),
                    ),
                  ],
                ),
              ),
            ],
          ),
          PublicStopAdvice(
            key: ValueKey('${p.id}:${day.date}:${ctx.draft.local.name}'),
            place: p,
            date: day.date,
            driving: ctx.draft.local.name != 'transit',
            onOpen: () => ctx.openPlace(context, p.id),
          ),
        ],
      ),
    );
  }
}
