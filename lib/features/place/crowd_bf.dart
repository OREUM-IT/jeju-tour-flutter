/// 혼잡 예측 막대 (crowd.tsx CrowdSection) and 무장애 여행 정보
/// (PlaceSheet.tsx BfSection, GET /api/course/bf/:id once per id).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/kst.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/course_place.dart';
import '../../models/crowd.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/feedback.dart';
import 'links.dart';

/// JS number → text ('45', '45.5').
String jsNum(num v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toString();

/// One day of the 14-day bar chart.
class CrowdDay {
  const CrowdDay(this.date, this.rate, this.wd, this.md);
  final String date;
  final double rate;
  final int wd;

  /// 'M/D'.
  final String md;
}

/// The bars from [from] (index clamped at the forecast start), days without
/// a value dropped.
List<CrowdDay> crowdDays(CrowdForecast f, String placeId, String from) {
  final start = f.start;
  final values = f.places[placeId];
  if (start == null || values == null) return const [];
  final s0 = Kst.isIsoDate(from) ? Kst.daysBetween(start, from) : 0;
  final first = s0 < 0 ? 0 : s0;
  return [
    for (var i = 0; i < 14; i++)
      if (first + i < values.length && values[first + i] != null)
        () {
          final date = Kst.addDays(start, first + i);
          final p = date.split('-');
          return CrowdDay(
            date,
            values[first + i]!,
            Kst.weekdayOf(date),
            '${int.parse(p[1])}/${int.parse(p[2])}',
          );
        }(),
  ];
}

/// The「가장 한산한 날」line of the forecast (crowd.tsx): the day as M/D, its
/// weekday as the browser's Intl writes it ([intlShortWeekday] — Vietnamese
/// 'Thứ 2', not the calendar's 'T2') and the rate.
String quietestDayLine(Translator t, CrowdDay best) =>
    '${t('가장 한산한 날')}: '
    '${best.md}(${intlShortWeekday(best.wd, t.locale)}) ${jsNum(best.rate)}%';

class CrowdSection extends ConsumerWidget {
  const CrowdSection({
    super.key,
    required this.placeId,
    required this.from,
    this.highlight = const [],
  });
  final String placeId;
  final String from;
  final List<String> highlight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(crowdRepositoryProvider).value;
    if (f == null || f.start == null || f.places[placeId] == null) {
      return const SizedBox.shrink();
    }
    final days = crowdDays(f, placeId, from);
    if (days.isEmpty) return const SizedBox.shrink();
    final k = context.tokens;
    final t = context.translator;
    final best = days.reduce((a, b) => b.rate < a.rate ? b : a);
    Color bar(double r) => switch (crowdLevel(r)) {
      CrowdLevel.quiet => k.success,
      CrowdLevel.normal => k.warning,
      CrowdLevel.busy => k.danger,
    };
    final micro = OreumType.micro.copyWith(color: k.fgSubtle);
    Widget legend(Color c, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 2),
        Text(t(label), style: micro),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 4,
            runSpacing: 4,
            children: [
              Text(
                '📈 ${t('혼잡 예측 (일자별)')}',
                style: OreumType.caption
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg),
              ),
              Text(quietestDayLine(t, best), style: micro),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            image: true,
            label: days
                .map(
                  (d) =>
                      '${d.md} ${t(crowdLevel(d.rate).label)} ${jsNum(d.rate)}%',
                )
                .join(', '),
            child: ExcludeSemantics(
              child: SizedBox(
                height: 80,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < days.length; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Opacity(
                              opacity: highlight.contains(days[i].date)
                                  ? 1
                                  : .8,
                              child: Container(
                                height:
                                    days[i].rate.clamp(6, 100).toDouble() * .56,
                                decoration: BoxDecoration(
                                  color: bar(days[i].rate),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                  border: highlight.contains(days[i].date)
                                      ? Border.all(color: k.fg, width: 2)
                                      : null,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              days[i].md.split('/')[1],
                              style: TextStyle(
                                fontFamily: OreumType.family,
                                fontSize: 10,
                                height: 1,
                                fontWeight: highlight.contains(days[i].date)
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                color: highlight.contains(days[i].date)
                                    ? k.fg
                                    : days[i].wd == 0 || days[i].wd == 6
                                    ? k.danger
                                    : k.fgSubtle,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              legend(k.success, '여유'),
              legend(k.warning, '보통'),
              legend(k.danger, '혼잡'),
              if (highlight.isNotEmpty) Text('▢ ${t('내 여행 날짜')}', style: micro),
              Text('· ${t('한국관광공사 관광지 집중률 예측')}', style: micro),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${t('실시간 인원수가 아닌 날짜별 상대 집중률 예측입니다.')}${f.stale ? ' ${t('갱신 지연: 최근 예측을 사용 중입니다.')}' : ''}',
            style: micro,
          ),
        ],
      ),
    );
  }
}

/// GET /api/course/bf/:id — cached per id for the session.
final _bfCache = <String, JsonMap>{};

const _bfIcon = {0: '·', 1: '⚠', 2: '♿', 3: '🅿'};

class BfSection extends ConsumerStatefulWidget {
  const BfSection({super.key, required this.bf});
  final CourseBf bf;
  @override
  ConsumerState<BfSection> createState() => _BfSectionState();
}

class _BfSectionState extends ConsumerState<BfSection> {
  JsonMap? _d;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(BfSection old) {
    super.didUpdateWidget(old);
    if (old.bf.id != widget.bf.id) _load();
  }

  void _load() {
    final id = widget.bf.id;
    _d = _bfCache[id];
    _err = null;
    if (_d != null) return;
    ref
        .read(apiClientProvider)
        .get('/course/bf/$id')
        .then((x) {
          _bfCache[id] = asMap(x);
          if (mounted && widget.bf.id == id) setState(() => _d = asMap(x));
        })
        .catchError((Object e) {
          if (mounted && widget.bf.id == id) setState(() => _err = '$e');
        });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final bf = widget.bf;
    final d = _d;
    final pts = d == null
        ? const <JsonMap>[]
        : asMaps(d['points'])
              .where((p) => asInt(p['a']) > 0 || asInt(p['r']) != 0)
              .take(12)
              .toList();
    final caption = OreumType.caption.copyWith(color: k.fgSubtle);
    return Container(
      padding: const EdgeInsets.all(16),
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
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '♿ ${t('무장애 여행 정보')} '),
                    TextSpan(
                      text: t('제주특별자치도 조사'),
                      style: OreumType.caption
                          .weight(FontWeight.w500)
                          .copyWith(color: k.fgSubtle),
                    ),
                  ],
                ),
                style: OreumType.label
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg),
              ),
              if (bf.url.isNotEmpty)
                SheetLink(
                  label: t('원자료 (제주데이터허브, 새 창)'),
                  url: bf.url,
                  style: OreumType.caption.weight(FontWeight.w600),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            translatePublicText(t.call, bf.summary),
            style: OreumType.label.copyWith(color: k.fgMuted),
          ),
          if (d == null && _err == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  const Spinner(size: 12),
                  const SizedBox(width: 6),
                  Text(t('조사 지점 불러오는 중…'), style: caption),
                ],
              ),
            ),
          if (_err != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${t('조사 지점을 불러오지 못했어요')}: ${t(_err!)}',
                style: OreumType.caption.copyWith(color: k.danger),
              ),
            ),
          if (d != null && asString(d['kind']) == 'points' && pts.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: k.fill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: LayoutBuilder(
                builder: (context, c) {
                  final two = MediaQuery.sizeOf(context).width >= 640;
                  final w = two ? (c.maxWidth - 16) / 2 : c.maxWidth;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 4,
                    children: [
                      for (final p in pts)
                        SizedBox(
                          width: w,
                          child: Text(
                            '${_bfIcon[asInt(p['a'])] ?? '·'} ${translatePublicText(t.call, asString(p['n']))}${asText(p['d']) != null ? ' — ${translatePublicText(t.call, asString(p['d']))}' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: OreumType.caption.copyWith(color: k.fgMuted),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          const SizedBox(height: 8),
          Text(
            '${t(bf.kind == 'track' ? '휠체어·유모차로 다녀온 GPS 동선은 「코스 그리기」 불러오기의 \'무장애 동선\' 그룹에서 지도·고도와 함께 볼 수 있어요.' : '추천 동선 지점은 「코스 그리기」 불러오기의 \'무장애 동선\' 그룹에서 지도·고도와 함께 볼 수 있어요.')} ♿ ${t('장애인화장실')} · 🅿 ${t('주차')} · ⚠ ${t('경사·계단 주의')}',
            style: OreumType.micro.copyWith(color: k.fgSubtle),
          ),
        ],
      ),
    );
  }
}
