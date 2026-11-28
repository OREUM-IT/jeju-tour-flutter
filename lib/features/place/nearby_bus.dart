/// 🚏 가까운 버스 정류장 · 실시간 도착 (NearbyBus.tsx) — opened on demand:
/// GET /api/bus/nearby (700 m, then 1,500 m when empty, 3 stops), a stop's
/// GET /api/bus/arrivals/:id when it is tapped, and the 급행·일반간선
/// 시간표 (BusTimetable) per route.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/bilingual.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/pressable.dart';
import 'bus_timetable.dart';

const busRadius = 700, busWide = 1500;

/// routeFacts.ts routeFactsText.
String routeFactsText(JsonMap f, Translate t) {
  final night = f['kind'] == '심야';
  final parts = <String>[];
  if (night) parts.add(t('심야버스'));
  final first = asText(f['first']), last = asText(f['last']);
  if (first != null && last != null) {
    parts.add(t('운행 {first}~{last}', {'first': first, 'last': last}));
  }
  final minInt = asIntOrNull(f['minInt']), maxInt = asIntOrNull(f['maxInt']);
  if (minInt != null) {
    parts.add(
      maxInt == null
          ? t('평일 배차 {a}분 이상', {'a': minInt})
          : maxInt != minInt
          ? t('평일 배차 {a}~{b}분', {'a': minInt, 'b': maxInt})
          : t('평일 배차 {a}분', {'a': minInt}),
    );
  }
  final trips = asIntOrNull(f['trips']);
  if (trips != null && trips != 0) {
    parts.add(
      night ? t('하루 {n}회', {'n': trips}) : t('평일 하루 {n}회', {'n': trips}),
    );
  }
  final note = asText(f['note']);
  if (note != null) parts.add(t(note));
  return parts.join(' · ');
}

String _ttGap(JsonMap d, Translate t) {
  final minGap = asIntOrNull(d['minGap']), maxGap = asIntOrNull(d['maxGap']);
  if (asBool(d['gapOfficial']) && minGap != null) {
    return maxGap != null && maxGap != minGap
        ? t('배차 {a}~{b}분', {'a': minGap, 'b': maxGap})
        : t('배차 {a}분', {'a': minGap});
  }
  return t('하루 {n}회', {'n': asInt(d['trips'])});
}

/// routeFacts.ts ttText.
String ttText(JsonMap f, Translate t) {
  final dir = asMapOrNull(f['dir']);
  if (dir != null) {
    if (asBool(dir['noneToday'])) return t('이 날은 운행하지 않아요');
    final stop = asText(f['stop']);
    final sf = asText(f['stopFirst']), sl = asText(f['stopLast']);
    final fl = stop != null && sf != null && sl != null
        ? t('이 정류장 첫차 {first} · 막차 {last}', {'first': sf, 'last': sl})
        : t('첫차 {first} · 막차 {last}', {
            'first': asText(dir['first']) ?? '?',
            'last': asText(dir['last']) ?? '?',
          });
    return [fl, _ttGap(dir, t)].join(' · ');
  }
  final dirs = asMaps(f['dirs']);
  final gs = dirs
      .where(
        (x) => asBool(x['gapOfficial']) && asIntOrNull(x['minGap']) != null,
      )
      .toList();
  if (gs.isEmpty || gs.length != dirs.length) return '';
  final a = gs.map((x) => asInt(x['minGap'])).reduce((x, y) => x < y ? x : y);
  final b = gs
      .map((x) => asIntOrNull(x['maxGap']) ?? asInt(x['minGap']))
      .reduce((x, y) => x > y ? x : y);
  return a == b ? t('배차 {a}분', {'a': a}) : t('배차 {a}~{b}분', {'a': a, 'b': b});
}

/// routeFacts.ts ttNextText.
String ttNextText(JsonMap f, Translate t) {
  final stop = asText(f['stop']);
  final next = asMaps(f['next']);
  if (stop == null || next.isEmpty) return '';
  final times = next
      .map(
        (x) =>
            '${asBool(x['approx']) ? '≈' : ''}${asString(x['time'])}${asText(x['to']) != null ? ' ${t('({place}까지)', {'place': withTranslation(t, asString(x['to']))})}' : ''}',
      )
      .join(' · ');
  return t('시간표상 다음 차({stop}) {times}', {
    'stop': withTranslation(t, stop),
    'times': times,
  });
}

class StopArrivals extends ConsumerStatefulWidget {
  const StopArrivals({super.key, required this.stop});
  final JsonMap stop;
  @override
  ConsumerState<StopArrivals> createState() => _StopArrivalsState();
}

class _StopArrivalsState extends ConsumerState<StopArrivals> {
  bool _loading = true;
  JsonMap? _data;
  String? _error;
  String? _openTt;
  int _gen = 0;

  String get _id => asString(widget.stop['id']);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(StopArrivals old) {
    super.didUpdateWidget(old);
    if (asString(old.stop['id']) != _id) {
      _openTt = null;
      _load();
    }
  }

  void _load() {
    final gen = ++_gen;
    setState(() {
      _loading = true;
      _error = null;
    });
    ref
        .read(apiClientProvider)
        .get('/bus/arrivals/${Uri.encodeComponent(_id)}')
        .then((d) {
          if (gen == _gen && mounted) {
            setState(() {
              _loading = false;
              _data = asMap(d);
            });
          }
        })
        .catchError((Object e) {
          if (gen == _gen && mounted) {
            setState(() {
              _loading = false;
              _error = '$e';
            });
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final d = _data;
    final micro = OreumType.micro.copyWith(color: k.fgSubtle);
    final arrivals = d == null ? const <JsonMap>[] : asMaps(d['arrivals']);
    final passing = d == null ? const <String>[] : asStrings(d['passing']);
    JsonMap? firstWith(String key) {
      for (final a in arrivals) {
        if (a[key] is Map) return asMap(a[key]);
      }
      return null;
    }

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: k.line),
      ),
      child: DefaultTextStyle.merge(
        style: OreumType.caption.copyWith(color: k.fg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_loading && d == null)
              Row(
                children: [
                  const Spinner(size: 12),
                  const SizedBox(width: 6),
                  Text(t('조회 중…'), style: TextStyle(color: k.fgSubtle)),
                ],
              ),
            if (_error != null)
              Text(
                '${t('도착 정보를 불러오지 못했어요')} · ${t(_error!)}',
                style: TextStyle(color: k.danger),
              ),
            if (d != null && arrivals.isEmpty)
              Text(t('지금 도착 예정인 버스가 없어요'), style: TextStyle(color: k.fgMuted)),
            if (d != null)
              for (var i = 0; i < arrivals.length; i++)
                _row(context, arrivals, i),
            if (passing.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${t('이 정류장을 지나는 노선')}: '),
                      TextSpan(
                        text:
                            '${passing.take(30).join(' · ')}${passing.length > 30 ? ' +${passing.length - 30}' : ''}',
                        style: TextStyle(color: k.fgMuted),
                      ),
                    ],
                  ),
                  style: micro,
                ),
              ),
            if (d != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      t('제주 버스정보시스템 · {at} 기준', {
                        'at': asString(d['checkedAt']),
                      }),
                      style: micro,
                    ),
                    if (firstWith('facts') case final f?)
                      Text(
                        t('배차·운행 횟수: 제주도 버스노선현황({date})', {
                          'date': asString(f['asOf']),
                        }),
                        style: micro,
                      ),
                    if (firstWith('tt') case final tt?)
                      Text(
                        t('급행·일반간선: 제주 버스정보시스템 시간표({date} 받음)', {
                          'date': asString(tt['generated']),
                        }),
                        style: micro,
                      ),
                    Pressable(
                      onTap: _loading ? null : _load,
                      borderRadius: BorderRadius.circular(6),
                      builder: (_, _) => Text(
                        _loading ? t('조회 중…') : t('새로고침'),
                        style: OreumType.micro
                            .weight(FontWeight.w600)
                            .copyWith(color: k.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, List<JsonMap> arrivals, int i) {
    final k = context.tokens;
    final t = context.translator;
    final a = arrivals[i];
    final num = asString(a['num']), sub = asString(a['sub']);
    final key = '$num|$sub';
    final firstOfRoute =
        arrivals.indexWhere((b) => '${b['num']}|${b['sub']}' == key) == i;
    final tt = firstOfRoute ? asMapOrNull(a['tt']) : null;
    final ttLine = tt == null
        ? ''
        : [
            ttText(tt, t.call),
            ttNextText(tt, t.call),
          ].where((s) => s.isNotEmpty).join(' · ');
    final minutes = asIntOrNull(a['minutes']);
    final stopsAway = asIntOrNull(a['stopsAway']);
    final facts = asMapOrNull(a['facts']);
    final factsText = facts == null ? '' : routeFactsText(facts, t.call);
    final curr = asText(a['currStation']);
    final micro = OreumType.micro.copyWith(color: k.fgSubtle);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: i == 0 ? null : Border(top: BorderSide(color: k.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(
                t('{no}번', {'no': num}),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (sub.isNotEmpty)
                Text(sub, style: TextStyle(color: k.fgSubtle)),
              if (minutes != null)
                Text(
                  minutes <= 1 ? t('곧 도착') : t('{n}분 후', {'n': minutes}),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: k.success,
                  ),
                ),
              if (stopsAway != null)
                Text(
                  '· ${t('{n}정거장 전', {'n': stopsAway})}',
                  style: TextStyle(color: k.fgSubtle),
                ),
              if (asBool(a['low']))
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: k.primaryWeak,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    t('저상'),
                    style: OreumType.micro
                        .weight(FontWeight.w600)
                        .copyWith(color: k.primaryStrong),
                  ),
                ),
            ],
          ),
          if (curr != null || factsText.isNotEmpty)
            Text(
              [
                if (curr != null) t('지금 {stop} 부근', {'stop': curr}),
                if (factsText.isNotEmpty) factsText,
              ].join(' · '),
              style: micro,
            ),
          if (tt != null)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (ttLine.isNotEmpty) Text('$ttLine ', style: micro),
                Pressable(
                  onTap: () =>
                      setState(() => _openTt = _openTt == key ? null : key),
                  toggled: _openTt == key,
                  borderRadius: BorderRadius.circular(4),
                  builder: (_, _) => Text(
                    _openTt == key ? t('시간표 접기') : t('시간표'),
                    style: OreumType.micro
                        .weight(FontWeight.w600)
                        .copyWith(color: k.textPrimary),
                  ),
                ),
              ],
            ),
          if (tt != null && _openTt == key)
            BusTimetable(
              no: num,
              stop: asString(widget.stop['name']),
              dest: sub,
            ),
        ],
      ),
    );
  }
}

class NearbyBus extends ConsumerStatefulWidget {
  const NearbyBus({super.key, required this.lat, required this.lon});
  final double lat, lon;
  @override
  ConsumerState<NearbyBus> createState() => _NearbyBusState();
}

class _NearbyBusState extends ConsumerState<NearbyBus> {
  bool _open = false;
  List<JsonMap>? _stops;
  bool _wide = false;
  String? _err;
  String? _sel;

  @override
  void didUpdateWidget(NearbyBus old) {
    super.didUpdateWidget(old);
    if (old.lat != widget.lat || old.lon != widget.lon) {
      _open = false;
      _stops = null;
      _wide = false;
      _err = null;
      _sel = null;
    }
  }

  Future<List<JsonMap>> _near(int r) async => asMaps(
    asMap(
      await ref
          .read(apiClientProvider)
          .get(
            '/bus/nearby',
            query: {'lat': widget.lat, 'lon': widget.lon, 'r': r, 'limit': 3},
          ),
    )['stops'],
  );

  void _toggle() {
    final next = !_open;
    setState(() => _open = next);
    if (!next || _stops != null) return;
    () async {
      try {
        var list = await _near(busRadius);
        var wide = false;
        if (list.isEmpty) {
          list = await _near(busWide);
          wide = list.isNotEmpty;
        }
        if (!mounted) return;
        setState(() {
          _stops = list;
          _wide = wide;
          if (list.length == 1) _sel = asString(list.first['id']);
        });
      } catch (e) {
        if (mounted) setState(() => _err = '$e');
      }
    }();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final stops = _stops;
    final micro = OreumType.micro.copyWith(color: k.fgSubtle);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Pressable(
            onTap: _toggle,
            toggled: _open,
            borderRadius: BorderRadius.circular(12),
            builder: (_, s) => Container(
              constraints: const BoxConstraints(minHeight: 32),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: s.hovered ? k.line : k.fill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OreumIcon('bus', size: 16, color: k.fg),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      t('🚏 가까운 버스 정류장 · 실시간 도착'),
                      style: OreumType.caption
                          .weight(FontWeight.w600)
                          .copyWith(color: k.fg),
                    ),
                  ),
                  const SizedBox(width: 4),
                  OreumIcon(
                    _open ? 'chevron-up' : 'chevron-down',
                    size: 14,
                    color: k.fg,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_open)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: k.fillWeak,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: k.line),
            ),
            child: DefaultTextStyle.merge(
              style: OreumType.caption.copyWith(color: k.fg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (stops == null && _err == null)
                    Row(
                      children: [
                        const Spinner(size: 12),
                        const SizedBox(width: 6),
                        Text(
                          t('정류장을 찾는 중…'),
                          style: TextStyle(color: k.fgSubtle),
                        ),
                      ],
                    ),
                  if (_err != null)
                    Text(t(_err!), style: TextStyle(color: k.danger)),
                  if (stops != null && stops.isEmpty)
                    Text(
                      t('{m}m 안에 버스 정류장이 없어요', {'m': busWide}),
                      style: TextStyle(color: k.fgMuted),
                    ),
                  if (_wide)
                    Text(
                      t('{m}m 안에는 정류장이 없어 {w}m 안에서 찾았어요', {
                        'm': busRadius,
                        'w': busWide,
                      }),
                      style: micro,
                    ),
                  for (final s in stops ?? const <JsonMap>[]) ...[
                    Pressable(
                      onTap: () => setState(() {
                        final id = asString(s['id']);
                        _sel = _sel == id ? null : id;
                      }),
                      toggled: _sel == asString(s['id']),
                      borderRadius: BorderRadius.circular(12),
                      builder: (_, st) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: st.hovered ? k.fill : null,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            OreumIcon('map-pin', size: 14, color: k.fgSubtle),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Bilingual(
                                asString(s['name']),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${asInt(s['distanceM'])}m · ${t('도보 {n}분', {'n': asInt(s['walkMin'])})}',
                              style: TextStyle(color: k.fgSubtle),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _sel == asString(s['id']) ? t('접기') : t('실시간 도착'),
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: k.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_sel == asString(s['id'])) StopArrivals(stop: s),
                  ],
                  if (stops != null && stops.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        t(
                          '직선거리 기준 · 정류장 위치는 국토교통부 자료(2026-11-09), 도착 예정은 제주 버스정보시스템 실시간 정보입니다',
                        ),
                        style: micro,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
