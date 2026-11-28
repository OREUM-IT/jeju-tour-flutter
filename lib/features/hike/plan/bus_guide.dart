/// 🚌 버스 언제 와요? (client/features/transit/Transit.tsx BusGuide ·
/// LiveArrivals, routeFacts.ts) — only the leg the member opens is looked up
/// (POST /api/transit/gpt), live arrivals on request (POST
/// /api/transit/arrivals).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../data/providers.dart';
import '../../../i18n/i18n.dart';
import '../../../models/json.dart';
import '../../../models/plan.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/feedback.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/pressable.dart';
import '../../place/entry.dart' show BusTimetableEntry;
import '../widgets.dart';

String _err(Object e) => e is ApiException ? e.message : '$e';

// ── routeFacts.ts ──────────────────────────────────────────────────────

/// 노선현황 한 줄 (BusRouteFacts).
String routeFactsText(JsonMap f, Translate t) {
  final night = f['kind'] == '심야';
  final parts = <String>[];
  if (night) parts.add(t('심야버스'));
  if (asText(f['first']) != null && asText(f['last']) != null) {
    parts.add(t('운행 {first}~{last}', {'first': f['first'], 'last': f['last']}));
  }
  final minInt = f['minInt'], maxInt = f['maxInt'];
  if (minInt != null) {
    parts.add(
      maxInt == null
          ? t('평일 배차 {a}분 이상', {'a': minInt})
          : maxInt != minInt
          ? t('평일 배차 {a}~{b}분', {'a': minInt, 'b': maxInt})
          : t('평일 배차 {a}분', {'a': minInt}),
    );
  }
  final trips = f['trips'];
  if (trips != null && trips != 0) {
    parts.add(
      night ? t('하루 {n}회', {'n': trips}) : t('평일 하루 {n}회', {'n': trips}),
    );
  }
  if (asText(f['note']) != null) parts.add(t(asString(f['note'])));
  return parts.join(' · ');
}

String _ttGap(JsonMap d, Translate t) {
  if (asBool(d['gapOfficial']) && d['minGap'] != null) {
    return d['maxGap'] != null && d['maxGap'] != d['minGap']
        ? t('배차 {a}~{b}분', {'a': d['minGap'], 'b': d['maxGap']})
        : t('배차 {a}분', {'a': d['minGap']});
  }
  return t('하루 {n}회', {'n': d['trips']});
}

/// '첫차 05:50 · 막차 22:00 · 배차 10~20분' (TtFacts).
String ttText(JsonMap f, Translate t) {
  final dir = asMapOrNull(f['dir']);
  if (dir != null) {
    if (asBool(dir['noneToday'])) return t('이 날은 운행하지 않아요');
    final fl =
        asText(f['stop']) != null &&
            asText(f['stopFirst']) != null &&
            asText(f['stopLast']) != null
        ? t('이 정류장 첫차 {first} · 막차 {last}', {
            'first': f['stopFirst'],
            'last': f['stopLast'],
          })
        : t('첫차 {first} · 막차 {last}', {
            'first': asText(dir['first']) ?? '?',
            'last': asText(dir['last']) ?? '?',
          });
    return [fl, _ttGap(dir, t)].join(' · ');
  }
  final dirs = asMaps(f['dirs']);
  final gs = dirs
      .where((x) => asBool(x['gapOfficial']) && x['minGap'] is num)
      .toList();
  if (gs.isEmpty || gs.length != dirs.length) return '';
  final a = gs
      .map((x) => (x['minGap'] as num).toDouble())
      .reduce((p, q) => p < q ? p : q);
  final b = gs
      .map((x) => ((x['maxGap'] ?? x['minGap']) as num).toDouble())
      .reduce((p, q) => p > q ? p : q);
  return a == b ? t('배차 {a}분', {'a': a}) : t('배차 {a}~{b}분', {'a': a, 'b': b});
}

/// '시간표상 다음 차(제주시청) 16:31 · 16:46 (성산일출봉까지)'.
String ttNextText(JsonMap f, Translate t) {
  final next = asMaps(f['next']);
  final stop = asText(f['stop']);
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

/// 펼침 칩 (버스 언제 와요?) — primary-weak micro semibold.
class _Toggle extends StatelessWidget {
  const _Toggle({required this.label, required this.open, required this.onTap});
  final String label;
  final bool open;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onTap,
      toggled: open,
      borderRadius: BorderRadius.circular(8),
      semanticLabel: label,
      builder: (context, s) => Container(
        constraints: const BoxConstraints(minHeight: 28),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: k.primaryWeak,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: OreumType.micro
                  .weight(FontWeight.w600)
                  .copyWith(color: k.primaryStrong),
            ),
            const SizedBox(width: 2),
            OreumIcon(
              open ? 'chevron-up' : 'chevron-down',
              size: 14,
              color: k.primaryStrong,
            ),
          ],
        ),
      ),
    );
  }
}

BoxDecoration _panel(OreumTokens k) => BoxDecoration(
  color: k.fillWeak,
  borderRadius: BorderRadius.circular(12),
  border: Border.all(color: k.line),
);

BoxDecoration _item(OreumTokens k) => BoxDecoration(
  color: k.surface,
  borderRadius: BorderRadius.circular(12),
  border: Border.all(color: k.line),
);

/// 버스 여행 구간 — which bus, where, and when the next one comes.
class BusGuide extends ConsumerStatefulWidget {
  const BusGuide({
    super.key,
    required this.from,
    required this.to,
    required this.date,
    required this.departMin,
  });
  final PlanPlace from;
  final PlanPlace to;
  final String date;
  final int departMin;

  @override
  ConsumerState<BusGuide> createState() => _BusGuideState();
}

class _BusGuideState extends ConsumerState<BusGuide> {
  bool _open = false;
  bool _loading = false;
  JsonMap? _data;
  String? _error;
  int? _openTt;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await ref.read(apiClientProvider).post('/transit/gpt', {
        'from': {
          'name': widget.from.name,
          'lat': widget.from.lat,
          'lon': widget.from.lon,
        },
        'to': {
          'name': widget.to.name,
          'lat': widget.to.lat,
          'lon': widget.to.lon,
        },
        'departTime': minToHMs(widget.departMin),
        'date': widget.date,
      });
      if (mounted) {
        setState(() {
          _loading = false;
          _data = asMap(d);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _err(e);
        });
      }
    }
  }

  void _toggle() {
    setState(() => _open = !_open);
    if (_data == null && !_loading) _load();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final d = _data;
    final cap = OreumType.caption.copyWith(color: k.fgMuted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Toggle(label: t('🚌 버스 언제 와요?'), open: _open, onTap: _toggle),
        if (_open)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.all(12),
            decoration: _panel(k),
            child: DefaultTextStyle.merge(
              style: cap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_loading)
                    Row(
                      children: [
                        const Spinner(size: 12),
                        const SizedBox(width: 6),
                        Flexible(child: Text(t('노선·시간표를 조회하는 중… (10~30초)'))),
                      ],
                    ),
                  if (_error != null)
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Text(
                          t(_error!),
                          style: OreumType.caption.copyWith(color: k.danger),
                        ),
                        HikeLink(
                          t('다시 시도'),
                          color: k.textPrimary,
                          onTap: _load,
                        ),
                      ],
                    ),
                  if (d != null) ..._result(context, d),
                ],
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _result(BuildContext context, JsonMap d) {
    final k = context.tokens;
    final t = context.translator.fn;
    final subtle = OreumType.caption.copyWith(color: k.fgSubtle);
    final strongOk = OreumType.caption
        .weight(FontWeight.w700)
        .copyWith(color: k.success);
    if (asBool(d['walkOnly'])) {
      return [
        Text(
          '${t('🚶 가까운 거리라 걷는 것이 빠릅니다')}${d['walkMin'] != null ? ' (${t('도보 약 {n}분', {'n': d['walkMin']})})' : ''}.',
        ),
      ];
    }
    if (!asBool(d['found'])) {
      return [
        Text(
          '${t('이 구간의 버스 노선을 찾지 못했습니다')} — ${asText(d['taxiAdvice']) != null ? translatePublicText(t, asString(d['taxiAdvice'])) : t('택시 이용을 권합니다')}.',
        ),
      ];
    }
    final routes = asMaps(d['routes']);
    final sources = asStrings(d['sources']);
    return [
      Text(
        '${t('{time} 이후 출발 · {day} 기준', {'time': minToHMs(widget.departMin), 'day': asText(d['dayType']) != null ? t(asString(d['dayType'])) : ''})}${asBool(d['cached']) ? ' · ${t('저장된 결과')}' : ''}',
        style: subtle,
      ),
      for (var i = 0; i < routes.length; i++)
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: _item(k),
          child: _routeBody(context, routes[i], i, strongOk, subtle),
        ),
      if (asText(d['taxiAdvice']) != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            '🚕 ${translatePublicText(t, asString(d['taxiAdvice']))}',
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Wrap(
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              t(
                '시간표·배차간격으로 계산한 예상 시각입니다 (실시간 위치 아님 — 정확한 도착은 실시간 도착 보기 또는 제주 버스정보시스템 확인)',
              ),
              style: OreumType.micro.copyWith(color: k.fgSubtle),
            ),
            if (sources.isNotEmpty) ...[
              Text(
                ' · ${t('출처')}',
                style: OreumType.micro.copyWith(color: k.fgSubtle),
              ),
              for (var s = 0; s < sources.length; s++)
                HikeLink(
                  '[${s + 1}]',
                  color: k.textPrimary,
                  style: OreumType.micro,
                  onTap: () => hikeOpenUrl(sources[s]),
                ),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _routeBody(
    BuildContext context,
    JsonMap r,
    int i,
    TextStyle strongOk,
    TextStyle subtle,
  ) {
    final k = context.tokens;
    final t = context.translator.fn;
    final tt = asMapOrNull(r['timetable']);
    final ttDir = asMapOrNull(tt?['dir']);
    final official = asMapOrNull(r['official']);
    final next = asStrings(r['nextDepartures']);
    final pos = asMapOrNull(r['boardStopPos']);
    final busNo = asString(r['busNo']);
    final bold = OreumType.caption
        .weight(FontWeight.w700)
        .copyWith(color: k.fg);
    final lines = <Widget>[
      Text.rich(
        TextSpan(
          children: [
            TextSpan(text: t('{no}번', {'no': busNo}), style: bold),
            TextSpan(
              text:
                  '${asText(r['type']) != null ? ' (${translatePublicText(t, asString(r['type']))})' : ''}'
                  '${r['rideMin'] != null ? ' · ${t('탑승 약 {n}분', {'n': r['rideMin']})}' : ''}'
                  '${r['headwayMin'] != null ? ' · ${t('배차 {n}분', {'n': r['headwayMin']})}' : ''}',
            ),
          ],
        ),
      ),
      Text(
        '📍 ${asText(r['boardStop']) != null ? withTranslation(t, asString(r['boardStop'])) : t('탈 정류장 미확인')}'
        '${r['walkToStopMin'] != null ? ' (${t('도보 {n}분', {'n': r['walkToStopMin']})})' : ''} ${t('탑승')} → '
        '${asText(r['alightStop']) != null ? withTranslation(t, asString(r['alightStop'])) : t('내릴 정류장 미확인')} ${t('하차')}'
        '${asText(r['transfer']) != null ? ' · ${t('환승: {x}', {'x': translatePublicText(t, asString(r['transfer']))})}' : ''}',
      ),
    ];
    if (tt != null && asText(tt['stop']) != null) {
      lines.add(
        asMaps(tt['next']).isNotEmpty
            ? Text('⏰ ${ttNextText(tt, t)}', style: strongOk)
            : Text(
                '⏰ ${asBool(ttDir?['noneToday']) ? t('이 날은 운행하지 않아요') : t('시간표상 {stop}에서 이 시각 뒤로 탈 차가 없어요', {'stop': withTranslation(t, asString(tt['stop']))})}',
                style: OreumType.caption
                    .weight(FontWeight.w700)
                    .copyWith(color: k.danger),
              ),
      );
    } else if (next.isNotEmpty) {
      lines.add(
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${t('⏰ 다음 버스 예상:')} '),
              TextSpan(text: next.join(' · '), style: strongOk),
              if (asText(r['basis']) != null)
                TextSpan(
                  text: ' (${translatePublicText(t, asString(r['basis']))})',
                  style: subtle,
                ),
            ],
          ),
        ),
      );
    }
    if ((tt == null || asText(tt['stop']) == null) &&
        next.isEmpty &&
        r['avgWaitMin'] != null &&
        r['avgWaitMin'] != 0) {
      lines.add(
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${t('⏰ 정류장에서 평균 약')} '),
              TextSpan(
                text: t('{n}분', {'n': r['avgWaitMin']}),
                style: strongOk,
              ),
              TextSpan(
                text:
                    ' ${t('대기 ({n}분 간격, 정확한 시각은 실시간 도착 확인)', {'n': r['headwayMin'] ?? ''})}',
              ),
            ],
          ),
        ),
      );
    }
    if (tt != null) {
      final text = ttText(tt, t);
      lines.add(
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            Text(
              '${t('제주 버스정보시스템 시간표')}${text.isNotEmpty ? ' · $text' : ''}',
              style: subtle,
            ),
            HikeLink(
              _openTt == i ? t('시간표 접기') : t('시간표'),
              color: k.textPrimary,
              onTap: () => setState(() => _openTt = _openTt == i ? null : i),
            ),
          ],
        ),
      );
      if (_openTt == i) {
        lines.add(
          // Transit.tsx:225 — the stop name, the direction (alight stop or
          // the timetable's terminus) and the time this leg reaches the
          // stop.
          BusTimetableEntry(
            stopId: asStringOrNull(r['boardStop']),
            routeNo: asStringOrNull(tt['num']) ?? busNo,
            dest: asText(r['alightStop']) ?? asText(asMap(tt['dir'])['to']),
            at: (
              date: widget.date,
              min: widget.departMin + math.max(0, asInt(r['walkToStopMin'])),
            ),
          ),
        );
      }
    }
    final firstBus = asText(r['firstBus']), lastBus = asText(r['lastBus']);
    if ((firstBus != null || lastBus != null) &&
        ttDir == null &&
        !(asText(official?['first']) != null &&
            asText(official?['last']) != null)) {
      lines.add(
        Text(
          t('첫차 {first} · 막차 {last}', {
            'first': firstBus ?? '?',
            'last': lastBus ?? '?',
          }),
          style: subtle,
        ),
      );
    }
    if (official != null && routeFactsText(official, t).isNotEmpty) {
      lines.add(
        Text(
          '${t('제주도 버스노선현황')} · ${routeFactsText(official, t)} (${t('{date} 기준', {'date': official['asOf']})})',
          style: subtle,
        ),
      );
    }
    if (pos != null) {
      lines.add(
        LiveArrivals(
          stopName: asStringOrNull(r['boardStop']),
          lat: asDouble(pos['lat']),
          lon: asDouble(pos['lon']),
          busNos: [busNo.replaceAll(RegExp(r'\(.*$'), '')],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var j = 0; j < lines.length; j++) ...[
          if (j > 0) const SizedBox(height: 2),
          lines[j],
        ],
      ],
    );
  }
}

/// 승차 정류장 실시간 도착 (제주 버스정보시스템) — on request; 새로고침.
class LiveArrivals extends ConsumerStatefulWidget {
  const LiveArrivals({
    super.key,
    required this.stopName,
    required this.lat,
    required this.lon,
    required this.busNos,
    this.localId,
  });
  final String? stopName;
  final double lat;
  final double lon;
  final List<String> busNos;
  final String? localId;

  @override
  ConsumerState<LiveArrivals> createState() => _LiveArrivalsState();
}

class _LiveArrivalsState extends ConsumerState<LiveArrivals> {
  bool _loading = false;
  JsonMap? _data;
  String? _error;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await ref.read(apiClientProvider).post('/transit/arrivals', {
        'lat': widget.lat,
        'lon': widget.lon,
        'name': widget.stopName,
        'localId': widget.localId,
        'busNos': widget.busNos.toSet().toList(),
      });
      if (mounted) {
        setState(() {
          _loading = false;
          _data = asMap(d);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _err(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final d = _data;
    final stop = asMapOrNull(d?['stop']);
    final arrivals = asMaps(d?['arrivals']);
    final others = asMaps(d?['others']);
    String mins(Object? m) => asInt(m) <= 1 ? t('곧') : t('{n}분', {'n': m});
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Pressable(
            onTap: _loading ? null : _load,
            borderRadius: BorderRadius.circular(8),
            builder: (context, s) => Container(
              constraints: const BoxConstraints(minHeight: 28),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: k.successWeak,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _loading
                    ? t('조회 중…')
                    : d != null
                    ? t('⏱ 새로고침')
                    : t('⏱ {stop} 실시간 도착 보기', {
                        'stop': withTranslation(t, widget.stopName ?? ''),
                      }),
                style: OreumType.micro
                    .weight(FontWeight.w600)
                    .copyWith(color: k.success),
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                t(_error!),
                style: OreumType.caption.copyWith(color: k.danger),
              ),
            ),
          if (d != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: k.successWeak.withValues(alpha: .5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: !asBool(d['found']) || stop == null
                  ? Text(
                      asText(d['message']) != null
                          ? t(asString(d['message']))
                          : '',
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${t('{stop} 정류장 · {at} 기준', {'stop': withTranslation(t, asString(stop['name'])), 'at': d['checkedAt'] ?? ''})}'
                          '${asBool(stop['matchedByName']) ? '' : ' · ${t('가장 가까운 정류장({m}m)', {'m': stop['distanceM'] ?? ''})}'}',
                          style: OreumType.caption.copyWith(color: k.fgSubtle),
                        ),
                        if (arrivals.isEmpty) ...[
                          if (asText(d['note']) != null)
                            Text(t(asString(d['note']))),
                          if (others.isNotEmpty)
                            Text(
                              '${t('이 정류장에 곧 오는 다른 노선: {list}', {
                                'list': others.map((a) => '${t('{no}번', {'no': a['busNo']})} ${mins(a['minutes'])}').join(' · '),
                              })} ${t('(목적지 경유 여부는 길찾기의 다른 경로에서 확인)')}',
                              style: OreumType.caption.copyWith(
                                color: k.fgSubtle,
                              ),
                            ),
                        ] else
                          for (final a in arrivals.take(6))
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: t('{no}번', {'no': a['busNo']}),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: k.fg,
                                    ),
                                  ),
                                  const TextSpan(text: ' · '),
                                  TextSpan(
                                    text: asInt(a['minutes']) <= 1
                                        ? t('곧 도착')
                                        : t('{n}분 후', {'n': a['minutes']}),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: k.success,
                                    ),
                                  ),
                                  TextSpan(
                                    text:
                                        ' · ${t('{n}정거장 전', {'n': a['stopsAway']})}${asText(a['vehicleType']) != null ? ' · ${a['vehicleType']}' : ''}',
                                  ),
                                ],
                              ),
                            ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}
