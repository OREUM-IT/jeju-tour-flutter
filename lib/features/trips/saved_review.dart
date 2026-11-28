/// 저장한 등반 일정 보기 (client/features/misc/SavedReview.tsx). A saved
/// product without its plan is regenerated with POST /api/plan (up to
/// ~120 s). The day timeline and route map are compact local versions — the
/// planner's DayTimeline / RouteMap (WP5) have no entry slot.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../core/api/api_config.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/json.dart';
import '../../models/plan.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/map/oreum_map.dart';
import '../../ui/map/pins.dart';
import '../../ui/page_scroll.dart';
import '../../ui/pressable.dart';
import '../../ui/selection.dart';
import '../../ui/wx_credit_widget.dart';
import '../account/form_kit.dart';
import '../account/member_call.dart';

/// PACE / MOVE (i18n keys).
const _pace = {'easy': '천천히', 'normal': '보통', 'fast': '빠르게'};
const _move = {'rent': '렌터카', 'bus': '버스'};

/// 0 to 1947 stages (challenge/peaks.ts PEAKS): id, peak, place, elevation.
const peaks = [
  ('zero', 'Zero-Peak', '올레길', '0m'),
  ('p600', '600-Peak', '한라산둘레길', '600m'),
  ('p1100', '1100-Peak', '어승생악·사라오름', '1,100m'),
  ('p1700', '1700-Peak', '윗세오름', '1,700m'),
  ('p1947', '1947-Peak', '백록담', '1,947m'),
];

/// planPlacements — stage id → day indexes.
Map<String, List<({int day, int idx})>> planPlacements(Plan plan) {
  final out = <String, List<({int day, int idx})>>{};
  final ch = plan.challenge;
  if (ch != null) {
    final byDay = asMaps(ch['byDay']);
    for (var i = 0; i < byDay.length; i++) {
      for (final s in asMaps(byDay[i]['stages'])) {
        final stage = asString(s['stage']);
        if (stage.isEmpty) continue;
        (out[stage] ??= []).add((day: asInt(byDay[i]['day']), idx: i));
      }
    }
  } else {
    final days = plan.days;
    for (var i = 0; i < days.length; i++) {
      for (final s in days[i].steps) {
        final stage = asString(s.challenge?['stage']);
        if (stage.isEmpty) continue;
        (out[stage] ??= []).add((day: days[i].day, idx: i));
      }
    }
  }
  return out;
}

/// '{m}월 {d}일 ({w})'.
String reviewDate(String iso, Translate t, AppLocale l) {
  final p = iso.split('-');
  if (p.length < 3) return iso;
  return t('{m}월 {d}일 ({w})', {
    'm': int.tryParse(p[1]) ?? p[1],
    'd': int.tryParse(p[2]) ?? p[2],
    'w': weekday(iso, l),
  });
}

/// Regenerates a plan (POST /api/plan, 120 s). Tests override it.
final regeneratePlanProvider =
    Provider<Future<Plan> Function(PlanRequestEcho request, int nights)>((ref) {
      final api = ref.watch(apiClientProvider);
      return (request, nights) async {
        final data = await api.post('/plan', {
          ...request.raw,
          'nights': nights,
        }, timeout: ApiConfig.planTimeout);
        final p = Plan.fromJson(data);
        if (p == null) throw StateError('요청 실패');
        return p;
      };
    });

class SavedReview extends ConsumerStatefulWidget {
  const SavedReview({
    super.key,
    required this.item,
    required this.onBack,
    this.showMap = true,
  });
  final SavedProduct item;
  final VoidCallback onBack;

  /// Off in widget tests (network tiles).
  final bool showMap;

  @override
  ConsumerState<SavedReview> createState() => _SavedReviewState();
}

class _SavedReviewState extends ConsumerState<SavedReview> {
  Plan? _plan;
  bool _loading = false;
  String? _error;

  /// Day index, or -1 for 전체 지도.
  int _active = 0;
  int? _hl;
  bool _cancelled = false;

  int get _nights => asInt(widget.item.product['nights']);

  @override
  void initState() {
    super.initState();
    _plan = widget.item.plan;
    if (_plan == null) _regenerate();
  }

  @override
  void dispose() {
    _cancelled = true;
    super.dispose();
  }

  Future<void> _regenerate() async {
    setState(() => _loading = true);
    try {
      final p = await ref.read(regeneratePlanProvider)(
        widget.item.request,
        _nights,
      );
      if (_cancelled) return;
      setState(() {
        _plan = p;
        _active = 0;
        _hl = null;
      });
    } catch (e) {
      if (!_cancelled) setState(() => _error = errorKey(e));
    } finally {
      if (!_cancelled) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final locale = context.appLocale;
    final item = widget.item;
    final intents = ref.read(appIntentsProvider);
    final plan = _plan;
    final start = plan?.request.startDate.isNotEmpty == true
        ? plan!.request.startDate
        : item.request.startDate;
    final days = plan?.days ?? const <PlanDay>[];
    final end = days.isEmpty ? null : days.last.date;
    final when = end != null && end != start
        ? '${reviewDate(start, t, locale)} – ${reviewDate(end, t, locale)}'
        : reviewDate(start, t, locale);
    final hubName = asString(plan?.hub['name']);
    final hub = hubName.isNotEmpty ? t(hubName) : t('제주');
    final summary = item.summary;
    final placements = plan == null
        ? const <String, List<({int day, int idx})>>{}
        : planPlacements(plan);
    final challengeCount = placements.length;
    final transport = asString(item.request.raw['transport']);
    final pace = item.request.pace;
    final highlights = asStrings(summary['highlights']);
    final hikeDay = asInt(summary['hikeDay']);
    final hikeLabel = asString(summary['hikeLabel']);
    final xl = context.screen.xl;
    final allWx = mergeSpecs([
      for (final d in days)
        if (d.steps.any(
          (s) => s.type == 'hike' && s.title.contains('등반 불가 예상'),
        ))
          specFromPlanDay(d).summit,
    ]);

    final header = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 16,
      runSpacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Pressable(
              onTap: widget.onBack,
              borderRadius: BorderRadius.circular(8),
              builder: (_, s) => ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OreumIcon(
                      'chevron-left',
                      size: 16,
                      color: s.hovered ? k.fg : k.fgMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      t('내 일정 목록'),
                      style: OreumType.label
                          .weight(FontWeight.w500)
                          .copyWith(color: s.hovered ? k.fg : k.fgMuted),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Kicker(t('저장한 일정')),
            const SizedBox(height: 4),
            Text(item.title, style: UiText.pageTitle(k)),
            const SizedBox(height: 4),
            Text('$when · $hub', style: UiText.body(k)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                OreumBadge(
                  asString(item.product['label']),
                  tone: BadgeTone.green,
                ),
                OreumTag(t(_move[transport] ?? transport)),
                OreumTag(t(_pace[pace] ?? pace)),
              ],
            ),
          ],
        ),
        OreumButton(
          variant: ButtonVariant.outline,
          icon: 'refresh',
          onPressed: () => intents.loadSaved(item.request, _nights),
          child: Text(t('이 조건으로 다시 짜기')),
        ),
      ],
    );

    final children = <Widget>[header];
    if (_error != null) {
      children.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: k.dangerWeak,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OreumIcon('alert', size: 20, color: k.danger),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t(_error!),
                  style: OreumType.label.copyWith(color: k.danger),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_loading) {
      children.add(
        StatusLine(
          t('저장한 일정을 펼치는 중…'),
          center: true,
          padding: const EdgeInsets.symmetric(vertical: 64),
          style: OreumType.label.copyWith(color: k.fgSubtle),
        ),
      );
    }
    if (plan != null && !_loading) {
      final stats = [
        StatTile(label: t('기간'), value: nightsLabel(_nights, locale)),
        StatTile(
          label: t('산행'),
          value: hikeDay > 0
              ? t('{n}일차', {'n': hikeDay})
              : (hikeLabel.isNotEmpty ? hikeLabel : t('올레길')),
        ),
        StatTile(
          label: t('이동'),
          value: '${jsString(summary['totalDriveKm'])}km',
        ),
        StatTile(
          label: t('0 to 1947 챌린지'),
          value: t('{n}/5단계', {'n': challengeCount}),
        ),
      ];
      final cols = context.screen.sm ? 4 : 2;
      children.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: k.line,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: k.line),
              ),
              child: TwoColumns(
                columns: cols,
                gap: 1,
                children: [
                  for (final s in stats) ColoredBox(color: k.surface, child: s),
                ],
              ),
            ),
            if (highlights.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(highlights.map(t).join(' · '), style: UiText.body(k)),
            ],
          ],
        ),
      );
      if (challengeCount > 0) {
        children.add(
          _ChallengeCard(
            plan: plan,
            placements: placements,
            onDay: (i) => setState(() {
              _active = i;
              _hl = null;
            }),
            onGo: () => intents.goCertify(),
          ),
        );
      }
      final dayView = _active >= 0 && _active < days.length
          ? _DayTimeline(
              day: days[_active],
              color: DayColors.plannerDay(_active),
              highlight: _hl,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListCard(
                  children: [
                    for (var i = 0; i < days.length; i++)
                      ListRow(
                        onTap: () => setState(() => _active = i),
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: DayColors.plannerDay(i),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.end,
                                  children: [
                                    Text(
                                      '${t('{n}일차', {'n': days[i].day})} · ${weekday(days[i].date, locale)}',
                                      style: OreumType.body
                                          .weight(FontWeight.w700)
                                          .copyWith(color: k.fg),
                                    ),
                                    Text(
                                      days[i].isHike
                                          ? t('산행')
                                          : days[i].stages.isNotEmpty
                                          ? t('올레')
                                          : t('주변'),
                                      style: OreumType.caption
                                          .weight(FontWeight.w600)
                                          .copyWith(
                                            color: days[i].isHike
                                                ? k.success
                                                : days[i].stages.isNotEmpty
                                                ? k.textPrimary
                                                : k.warning,
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  days[i].steps
                                      .where(
                                        (s) => !const {
                                          'rest',
                                          'wake',
                                          'move',
                                        }.contains(s.type),
                                      )
                                      .map((s) => s.title.split(' · ').last)
                                      .take(4)
                                      .join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: OreumType.caption.copyWith(
                                    color: k.fgSubtle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          OreumIcon(
                            'chevron-right',
                            size: 20,
                            color: k.fgSubtle,
                          ),
                        ],
                      ),
                  ],
                ),
                WxCredit(spec: allWx, brief: true),
              ],
            );
      final map = widget.showMap
          ? SizedBox(
              height: 420,
              child: _RouteMap(
                plan: plan,
                active: _active,
                onStep: (di, si) => setState(() {
                  _active = di;
                  _hl = si;
                }),
              ),
            )
          : const SizedBox.shrink();
      children.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OreumTabs<int>(
              value: _active,
              onChanged: (v) => setState(() {
                _active = v;
                _hl = null;
              }),
              tabs: [
                for (var i = 0; i < days.length; i++)
                  TabItem(i, t('{n}일차', {'n': days[i].day})),
                TabItem(-1, t('전체 지도')),
              ],
            ),
            const SizedBox(height: 16),
            if (xl)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: dayView),
                  const SizedBox(width: 24),
                  SizedBox(width: 420, child: map),
                ],
              )
            else ...[
              dayView,
              const SizedBox(height: 24),
              map,
            ],
          ],
        ),
      );
    }
    return PageScroll(
      padding: EdgeInsets.only(top: context.screen.md ? 32 : 24, bottom: 64),
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 32),
          children[i],
        ],
      ],
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.plan,
    required this.placements,
    required this.onDay,
    required this.onGo,
  });
  final Plan plan;
  final Map<String, List<({int day, int idx})>> placements;
  final ValueChanged<int> onDay;
  final VoidCallback onGo;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final selected = asStrings(plan.challenge?['selected']);
    final unplaced = asList(plan.challenge?['unplaced']);
    return Container(
      padding: EdgeInsets.all(context.screen.sm ? 20 : 16),
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text.rich(
                    TextSpan(
                      text: t('0 to 1947 챌린지'),
                      children: [
                        TextSpan(
                          text: '  ${t('{n}/5단계', {'n': placements.length})}',
                          style: OreumType.label
                              .weight(FontWeight.w600)
                              .copyWith(color: k.textPrimary),
                        ),
                      ],
                    ),
                    style: OreumType.bodyLg
                        .weight(FontWeight.w700)
                        .copyWith(color: k.fg),
                  ),
                  const SizedBox(height: 2),
                  Text(t('이 일정에 들어 있는 단계입니다.'), style: UiText.desc(k)),
                ],
              ),
              OreumButton(
                size: ButtonSize.sm,
                variant: ButtonVariant.secondary,
                onPressed: onGo,
                child: Text(t('챌린지 보기')),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ListCard(
            children: [
              for (final p in peaks)
                () {
                  final at = placements[p.$1];
                  final sel = selected.contains(p.$1);
                  return ListRow(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: at != null
                              ? k.primary
                              : sel
                              ? k.warningWeak
                              : k.fill,
                        ),
                        child: OreumIcon(
                          at != null
                              ? 'check'
                              : sel
                              ? 'alert'
                              : 'minus',
                          size: 14,
                          strokeWidth: at != null ? 3 : 2.4,
                          color: at != null
                              ? Colors.white
                              : sel
                              ? k.warning
                              : k.fgDisabled,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.$2,
                              style: OreumType.label
                                  .weight(FontWeight.w700)
                                  .copyWith(
                                    color: at != null ? k.primaryStrong : k.fg,
                                  ),
                            ),
                            Text(
                              '${t(p.$3)} (${p.$4})',
                              style: OreumType.caption.copyWith(
                                color: k.fgSubtle,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (at != null)
                        Wrap(
                          spacing: 4,
                          children: [
                            for (final a in at)
                              OreumButton(
                                size: ButtonSize.sm,
                                variant: ButtonVariant.outline,
                                trailingIcon: 'chevron-right',
                                onPressed: () => onDay(a.idx),
                                child: Text(t('{n}일차', {'n': a.day})),
                              ),
                          ],
                        )
                      else
                        Text(
                          sel ? t('불가') : '—',
                          style: OreumType.caption
                              .weight(FontWeight.w500)
                              .copyWith(color: sel ? k.warning : k.fgDisabled),
                        ),
                    ],
                  );
                }(),
            ],
          ),
          if (unplaced.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              t('일부 코스는 이 기간에 넣을 수 없습니다.'),
              style: OreumType.caption.copyWith(color: k.warning),
            ),
          ],
        ],
      ),
    );
  }
}

/// A compact day timeline: time, step title, description and tips.
class _DayTimeline extends StatelessWidget {
  const _DayTimeline({required this.day, required this.color, this.highlight});
  final PlanDay day;
  final Color color;
  final int? highlight;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final steps = day.steps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${t('{n}일차', {'n': day.day})} · ${weekday(day.date, context.appLocale)}',
                          style: UiText.sectionTitle(k),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    translatePublicText(t, day.title),
                    style: UiText.body(k),
                  ),
                ],
              ),
            ),
            OreumTag('${jsString(day.raw['km'])}km'),
          ],
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < steps.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: highlight == i ? const EdgeInsets.all(8) : null,
            decoration: highlight == i
                ? BoxDecoration(
                    color: k.primaryWeak,
                    borderRadius: BorderRadius.circular(12),
                  )
                : null,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 52,
                  child: Text(
                    steps[i].time,
                    style: OreumType.caption
                        .weight(FontWeight.w600)
                        .copyWith(color: k.fgMuted),
                  ),
                ),
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 5, right: 12),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: steps[i].place != null ? color : k.line,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        translatePublicText(t, steps[i].title),
                        style: OreumType.label
                            .weight(FontWeight.w600)
                            .copyWith(color: k.fg),
                      ),
                      if ((steps[i].desc ?? '').isNotEmpty)
                        Text(
                          translatePublicText(t, steps[i].desc!),
                          style: OreumType.caption.copyWith(color: k.fgMuted),
                        ),
                      for (final tip in steps[i].tips)
                        Text(
                          '· ${translatePublicText(t, tip)}',
                          style: OreumType.caption.copyWith(color: k.fgSubtle),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        WxCredit(spec: specFromPlanDay(day).summit, brief: true),
      ],
    );
  }
}

/// The plan's route on the base map: the active day (or all days) as
/// coloured lines with numbered stops.
class _RouteMap extends StatelessWidget {
  const _RouteMap({
    required this.plan,
    required this.active,
    required this.onStep,
  });
  final Plan plan;
  final int active;
  final void Function(int day, int step) onStep;

  @override
  Widget build(BuildContext context) {
    final days = plan.days;
    final lines = <Polyline>[];
    final markers = <Marker>[];
    final fit = <LatLng>[];
    for (var di = 0; di < days.length; di++) {
      if (active >= 0 && di != active) continue;
      final d = days[di];
      final color = DayColors.plannerDay(di);
      final road = d.roadLine.isNotEmpty ? d.roadLine : d.route;
      final pts = [for (final p in road) LatLng(p.lat, p.lon)];
      lines.addAll(casedLine(pts, color: color));
      for (final l in d.lines) {
        for (final pl in l.polylines) {
          lines.addAll(
            casedLine([for (final p in pl) LatLng(p.lat, p.lon)], color: color),
          );
        }
      }
      fit.addAll(pts);
      var n = 0;
      final steps = d.steps;
      for (var si = 0; si < steps.length; si++) {
        final pl = steps[si].place;
        if (pl == null) continue;
        final lat = asDouble(pl.raw['lat'], double.nan);
        final lon = asDouble(pl.raw['lon'], double.nan);
        if (!lat.isFinite || !lon.isFinite) continue;
        n++;
        final pos = LatLng(lat, lon);
        fit.add(pos);
        markers.add(
          Marker(
            point: pos,
            width: 30,
            height: 30,
            child: GestureDetector(
              onTap: () => onStep(di, si),
              child: NumberPin(label: '$n', color: color),
            ),
          ),
        );
      }
    }
    return OreumMap(
      key: ValueKey('route-$active'),
      radius: 16,
      initialFit: fit.isEmpty ? null : fit,
      layers: [
        PolylineLayer(polylines: lines),
        MarkerLayer(markers: markers),
      ],
    );
  }
}
