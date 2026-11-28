/// 🗓 버스 시간표 보기 (BusTimetable.tsx) — GET /api/bus/timetable?no=&stop=&dest=
/// [&date=&time=]. In the 'now' view the minute is counted on the server's
/// clock (ttClock) every 10 s; at Jeju midnight the day's table is fetched
/// again while the old one stays on screen, keeping the picked direction,
/// stop and opened trip (keepPick).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/kst.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/feedback.dart';
import '../../ui/inputs.dart';
import '../../ui/pressable.dart';
import 'bus_timetable_logic.dart';
import 'links.dart';

const _mark = {'weekday': '*', 'winter': '❄', 'term': '†'};

/// TICK_MS.
const ttTick = Duration(seconds: 10);

/// Device clock (ms since epoch) — swappable in tests.
typedef NowMs = int Function();
int _deviceNow() => DateTime.now().millisecondsSinceEpoch;

class BusTimetable extends ConsumerStatefulWidget {
  const BusTimetable({
    super.key,
    required this.no,
    this.stop,
    this.dest,
    this.at,
    this.now = _deviceNow,
  });

  /// Route number ('281').
  final String no;

  /// Stop name to match a column.
  final String? stop;

  /// Destination (route sub-title) to pick the direction.
  final String? dest;

  /// Fixed reference (date + minutes, may pass midnight); null = now.
  final ({String date, int min})? at;
  final NowMs now;
  @override
  ConsumerState<BusTimetable> createState() => _BusTimetableState();
}

class _BusTimetableState extends ConsumerState<BusTimetable>
    with WidgetsBindingObserver {
  TtView? _data;
  String? _error;
  TtPick _pick = const TtPick(dir: -1, col: 0);
  int? _nowMin;
  TtClock? _clock;
  bool _busy = true;
  int? _failedAt;
  Timer? _timer;
  int _gen = 0;
  final _grid = ScrollController();
  final _nextKey = GlobalKey();
  String _scrolledKey = '';

  String get _atKey =>
      widget.at == null ? '' : '${widget.at!.date} ${widget.at!.min}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void didUpdateWidget(BusTimetable old) {
    super.didUpdateWidget(old);
    final oldAt = old.at == null ? '' : '${old.at!.date} ${old.at!.min}';
    if (old.no != widget.no ||
        old.stop != widget.stop ||
        old.dest != widget.dest ||
        oldAt != _atKey) {
      _start();
    }
  }

  @override
  void dispose() {
    _gen++;
    _timer?.cancel();
    _grid.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
  }

  Map<String, Object?> get _query {
    final q = <String, Object?>{'no': widget.no};
    if (widget.stop != null && widget.stop!.isNotEmpty) q['stop'] = widget.stop;
    if (widget.dest != null && widget.dest!.isNotEmpty) q['dest'] = widget.dest;
    final at = widget.at;
    if (at != null) {
      final roll = (at.min / 1440).floor();
      q['date'] = roll != 0 ? Kst.addDays(at.date, roll) : at.date;
      q['time'] = hhmm(at.min - roll * 1440);
    }
    return q;
  }

  void _start() {
    final gen = ++_gen;
    _timer?.cancel();
    _timer = null;
    _clock = null;
    _busy = true;
    _failedAt = null;
    setState(() {
      _data = null;
      _error = null;
      _nowMin = null;
    });
    ref
        .read(apiClientProvider)
        .get('/bus/timetable', query: _query)
        .then((v) {
          if (gen == _gen && mounted) _show(TtView.fromJson(v), soft: false);
        })
        .catchError((Object e) {
          if (gen == _gen && mounted) setState(() => _error = '$e');
        })
        .whenComplete(() {
          if (gen == _gen) _busy = false;
        });
    if (widget.at == null) {
      _timer = Timer.periodic(ttTick, (_) => _tick());
    }
  }

  void _show(TtView v, {required bool soft}) {
    final prev = _data;
    setState(() {
      _data = v;
      _error = null;
      _pick = soft && prev != null ? keepPick(prev, v, _pick) : firstPick(v);
      if (widget.at == null) {
        _clock = ttClock(v.today, widget.now());
        _nowMin = v.today.nowMin;
      }
    });
    if (!soft) _scrolledKey = '';
  }

  void _tick() {
    final clock = _clock;
    if (!mounted || clock == null || widget.at != null) return;
    final now = widget.now();
    final m = clockMin(clock, now);
    if (m != _nowMin) setState(() => _nowMin = m);
    if (!ttRollover(m, busy: _busy, failedAt: _failedAt, now: now)) return;
    _busy = true;
    final gen = _gen;
    ref
        .read(apiClientProvider)
        .get('/bus/timetable', query: _query)
        .then((v) {
          _failedAt = null;
          if (gen == _gen && mounted) _show(TtView.fromJson(v), soft: true);
        })
        .catchError((Object _) {
          _failedAt = widget.now();
        })
        .whenComplete(() {
          if (gen == _gen) _busy = false;
        });
  }

  /// Scrolls the grid so the next bus shows — only when the direction,
  /// stop or number changes (never while the user browses).
  void _scrollToNext(String key) {
    if (key.isEmpty || key == _scrolledKey) return;
    _scrolledKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _nextKey.currentContext;
      if (ctx == null || !_grid.hasClients) return;
      final box = ctx.findRenderObject() as RenderBox?;
      final gridBox =
          _grid.position.context.storageContext.findRenderObject()
              as RenderBox?;
      if (box == null || gridBox == null) return;
      final dy =
          box.localToGlobal(Offset.zero).dy -
          gridBox.localToGlobal(Offset.zero).dy -
          30;
      _grid.jumpTo(
        (_grid.offset + dy).clamp(0, _grid.position.maxScrollExtent),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final micro = OreumType.micro.copyWith(color: k.fgSubtle);
    final v = _data;
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          '${t('시간표를 불러오지 못했어요')} · ${t(_error!)}',
          style: OreumType.micro.copyWith(color: k.danger),
        ),
      );
    }
    if (v == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            const Spinner(size: 12),
            const SizedBox(width: 6),
            Text(t('조회 중…'), style: micro),
          ],
        ),
      );
    }
    if (v.empty) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          t('{no}번은 제주 버스정보시스템 시간표 파일이 비어 있어요', {'no': v.num}),
          style: OreumType.micro.copyWith(color: k.fgMuted),
        ),
      );
    }
    final today = _nowMin != null ? v.today.withNow(_nowMin!) : v.today;
    final p = _pick;
    final d = p.dir >= 0 && p.dir < v.directions.length
        ? v.directions[p.dir]
        : null;
    Widget chip(String label, bool on, VoidCallback onTap, {bool tab = true}) =>
        Pressable(
          onTap: onTap,
          selected: on,
          borderRadius: BorderRadius.circular(8),
          builder: (_, _) => Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: on ? k.primaryWeak : k.fill,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              style: OreumType.caption
                  .weight(on ? FontWeight.w600 : FontWeight.w500)
                  .copyWith(color: on ? k.primaryStrong : k.fgMuted),
            ),
          ),
        );
    final head = Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 4,
      runSpacing: 2,
      children: [
        Text(
          t('{no}번 시간표', {'no': p.num ?? v.label}),
          style: OreumType.caption
              .weight(FontWeight.w700)
              .copyWith(color: k.fg),
        ),
        if (d != null)
          Text(
            '${t(v.kind)} · ${d.effective != null ? t('{date} 시행', {'date': d.effective}) : t('시행일 미기재')}',
            style: micro,
          ),
      ],
    );
    void pickDir(int i) {
      final prev = d != null && p.col < d.stops.length
          ? d.stops[p.col]
          : widget.stop;
      final kk = matchStop(v.directions[i], prev);
      setState(
        () => _pick = p.copyWith(dir: i, col: kk >= 0 ? kk : 0, sel: null),
      );
    }

    final dirTabs = v.directions.length > 1
        ? Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              label: t('방향'),
              container: true,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < v.directions.length; i++)
                    chip(v.directions[i].title, i == p.dir, () => pickDir(i)),
                ],
              ),
            ),
          )
        : null;
    final frame = BoxDecoration(
      color: k.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: k.line),
    );
    if (d == null) {
      return Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.all(12),
        decoration: frame,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            head,
            const SizedBox(height: 6),
            Text(
              t('어느 쪽으로 가는 버스인지 골라 주세요'),
              style: OreumType.caption.copyWith(color: k.fgMuted),
            ),
            ?dirTabs,
          ],
        ),
      );
    }
    final col = p.col
        .clamp(0, d.stops.isEmpty ? 0 : d.stops.length - 1)
        .toInt();
    final num = p.num;
    final leaving = departuresAt(d, num, col, date: v.today.date);
    final arriving = leaving.isEmpty
        ? departuresAt(d, num, col, arrivals: true, date: v.today.date)
        : const <TtDeparture>[];
    final arrivals = leaving.isEmpty && arriving.isNotEmpty;
    final all = arrivals ? arriving : leaving;
    final next = arrivals
        ? const <TtDeparture>[]
        : nextDepartures(d, num, col, today, 3);
    final nextSet = {for (final x in next) x.trip};
    final nums = v.nums.where((n) => tripsFor(d, n).isNotEmpty).toList();
    final official = officialFor(d.info, num);
    TtRule? rule;
    for (final r in d.rules ?? const <TtRule>[]) {
      if (r.stop == col) {
        rule = r;
        break;
      }
    }
    final hours = <(String, List<TtDeparture>)>[];
    for (final x in all) {
      final h = ((x.min ~/ 60) % 24).toString().padLeft(2, '0');
      if (hours.isNotEmpty && hours.last.$1 == h) {
        hours.last.$2.add(x);
      } else {
        hours.add((h, [x]));
      }
    }
    String marks(TtDeparture x) =>
        (x.flags ?? const []).map((f) => _mark[f] ?? '').join() +
        (x.to != null && !arrivals ? '‡' : '');
    final used = {for (final x in all) ...?x.flags};
    final trip = p.sel != null && p.sel! < d.trips.length
        ? d.trips[p.sel!]
        : null;
    final stopName = col < d.stops.length ? d.stops[col] : '';
    final label = widget.at != null
        ? t('{date} {time} 이후 다음 차', {
            'date': today.date,
            'time': hhmm(today.nowMin),
          })
        : t('오늘({day}) {now} 이후 다음 차', {
            'day': t(today.dayType),
            'now': hhmm(today.nowMin),
          });
    String nextText(TtDeparture x) =>
        '${x.approx ? '≈' : ''}${hhmm(x.min)}${num == null && nums.length > 1 && x.no != null ? '(${x.no})' : ''}${x.to != null ? ' ${t('({place}까지)', {'place': x.to})}' : ''}';
    _scrollToNext('${p.dir}|$col|${num ?? ''}');
    var nextKeyUsed = false;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(12),
      decoration: frame,
      child: DefaultTextStyle.merge(
        style: OreumType.caption.copyWith(color: k.fg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            head,
            ?dirTabs,
            if (nums.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Semantics(
                  label: t('노선 번호'),
                  container: true,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final n in <String?>[null, ...nums])
                        chip(
                          n == null ? t('전체') : t('{no}번', {'no': n}),
                          num == n,
                          () => setState(
                            () => _pick = p.copyWith(num: n, sel: null),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  t('정류장'),
                  style: OreumType.caption.copyWith(color: k.fgSubtle),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OreumSelect<int>(
                    value: col,
                    options: [
                      for (var i = 0; i < d.stops.length; i++)
                        SelectOption(i, withTranslation(t.call, d.stops[i])),
                    ],
                    onChanged: (c) =>
                        setState(() => _pick = p.copyWith(col: c, sel: null)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (arrivals)
              Text(
                t('{stop}에서는 떠나는 차편이 없어 도착 시각을 보여 줘요', {
                  'stop': withTranslation(t.call, stopName),
                }),
                style: OreumType.caption.copyWith(color: k.fgMuted),
              )
            else
              Semantics(
                liveRegion: true,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '$label: '),
                      TextSpan(
                        text: next.isNotEmpty
                            ? next.map(nextText).join(' · ')
                            : t('더 없어요'),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: k.success,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (rule != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '※ ${rule.text} — ${t('그 요일에는 서지 않는 차편도 어림 시각으로 넣었어요')}',
                  style: OreumType.micro.copyWith(color: k.warning),
                ),
              ),
            if (official.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('${t('공식 안내')}: $official', style: micro),
              ),
            const SizedBox(height: 8),
            Semantics(
              container: true,
              label: arrivals
                  ? t('{stop} 도착 시각', {
                      'stop': withTranslation(t.call, stopName),
                    })
                  : t('{stop} 지나는 시각', {
                      'stop': withTranslation(t.call, stopName),
                    }),
              child: Container(
                constraints: const BoxConstraints(maxHeight: 288),
                decoration: BoxDecoration(
                  color: k.fillWeak,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  controller: _grid,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (hours.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            t('이 정류장에 서는 차편이 없어요'),
                            style: TextStyle(color: k.fgMuted),
                          ),
                        ),
                      for (final (h, items) in hours)
                        Padding(
                          key: ValueKey('tt-hour-$h-${items.first.trip}'),
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 24,
                                child: Text(
                                  h,
                                  style: OreumType.caption
                                      .weight(FontWeight.w600)
                                      .copyWith(
                                        color: k.fgSubtle,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Wrap(
                                  spacing: 10,
                                  runSpacing: 2,
                                  children: [
                                    for (final x in items)
                                      () {
                                        final off = !runsToday(
                                          d,
                                          d.trips[x.trip],
                                          today.date,
                                          today.dayType,
                                        );
                                        final past = isPast(
                                          x.min,
                                          today.nowMin,
                                        );
                                        final isNext = nextSet.contains(x.trip);
                                        final color = isNext
                                            ? k.success
                                            : off || past
                                            ? k.fgSubtle
                                            : k.fg;
                                        final key = isNext && !nextKeyUsed
                                            ? _nextKey
                                            : null;
                                        if (key != null) nextKeyUsed = true;
                                        final text =
                                            '${x.approx ? '≈' : ''}${(x.min % 60).toString().padLeft(2, '0')}${marks(x)}';
                                        return Pressable(
                                          key: key,
                                          onTap: () => setState(
                                            () => _pick = p.copyWith(
                                              sel: p.sel == x.trip
                                                  ? null
                                                  : x.trip,
                                            ),
                                          ),
                                          toggled: p.sel == x.trip,
                                          semanticLabel: text,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          builder: (_, _) => Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: p.sel == x.trip
                                                  ? k.primaryWeak
                                                  : null,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text.rich(
                                              TextSpan(
                                                children: [
                                                  TextSpan(text: text),
                                                  if (num == null &&
                                                      nums.length > 1 &&
                                                      x.no != null)
                                                    TextSpan(
                                                      text: ' ${x.no}',
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w400,
                                                        color: k.fgSubtle,
                                                        decoration:
                                                            TextDecoration.none,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              style: OreumType.caption.copyWith(
                                                color: color,
                                                fontWeight: isNext
                                                    ? FontWeight.w700
                                                    : FontWeight.w400,
                                                decoration: off && !isNext
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      }(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (trip != null)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: k.fill,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: DefaultTextStyle.merge(
                  style: OreumType.micro,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${trip.no != null ? '${t('{no}번', {'no': trip.no})} · ' : ''}${withTranslation(t.call, d.title)}',
                        style: OreumType.micro
                            .weight(FontWeight.w600)
                            .copyWith(color: k.fg),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tripPathText(d, trip, today.date, t.call),
                        style: OreumType.micro.copyWith(color: k.fgMuted),
                      ),
                      if (trip.note != null)
                        Text('${t('비고')}: ${trip.note}', style: micro),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              [
                t('시각을 누르면 그 차편의 정류장별 시각이 나와요'),
                if (all.any((x) => x.approx)) t('≈ 앞뒤 정류장 시각으로 어림'),
                if (!arrivals && all.any((x) => x.to != null))
                  '‡ ${t('중간에서 끝나는 차편')}',
                if (used.contains('weekday')) '* ${t('토·공휴일 운행 안 함')}',
                if (used.contains('winter')) '❄ ${t('동절기 운행 안 함')}',
                if (used.contains('term')) '† ${t('방학 중 운행 안 함')}',
              ].join(' · '),
              style: micro,
            ),
            const SizedBox(height: 2),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${t('엑셀에 있는 주요 정류장만 시각이 있어요')} · ${t('출처')} ',
                  style: micro,
                ),
                SheetLink(
                  label: t('제주 버스정보시스템 시간표'),
                  url: v.url,
                  external: false,
                  underline: true,
                  minHeight: 20,
                  style: OreumType.micro.weight(FontWeight.w400),
                ),
                Text(
                  ' (${t('{date} 받음', {'date': v.generated})})',
                  style: micro,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The opened trip: '제주터미널 23:20 → 제주시청 23:30 → … · X에서 끝나요'.
String tripPathText(TtDirection d, TtTrip trip, String date, Translate t) {
  final parts = <String>[
    if (trip.start != null)
      '${withTranslation(t, trip.start!.$2)} ${hhmm(trip.start!.$1)} ${t('출발')}',
    for (var k = 0; k < d.stops.length; k++)
      if (timeAt(trip, k, d, date) case final x?)
        '${withTranslation(t, d.stops[k])} ${x.approx ? '≈' : ''}${hhmm(x.min)}',
  ];
  final end = endOf(d, trip);
  return parts.join(' → ') +
      (end != null
          ? ' · ${t('{place}에서 끝나요', {'place': withTranslation(t, end)})}'
          : '');
}
