/// 🚌 교통 (CourseTransport.tsx · AirOrigins.tsx · LiveTransport.tsx ·
/// AirlineStatistics.tsx).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/kst.dart';
import '../../data/providers.dart';
import '../../data/static/origins.dart';
import '../../i18n/i18n.dart';
import '../../models/course_draft.dart';
import '../../models/transport.dart';
import '../../theme/tokens.dart';
import '../../ui/buttons.dart';
import '../../ui/common.dart' show openLink;
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/selection.dart';
import '../place/entry.dart' show UdoFerryCardEntry;
import 'engine/airline_statistics.dart';
import 'engine/jeju.dart';
import 'engine/live_transport.dart';
import 'engine/stable_sort.dart';
import 'engine/transport_selection.dart';
import 'widgets.dart';

typedef DraftPatch = void Function(CourseDraft Function(CourseDraft d) fn);

List<String> _times(int fromMin, int toMin) => [
  for (var m = fromMin; m <= toMin; m += 30) Kst.hhmm(m),
];
final _depTimes = _times(5 * 60, 20 * 60 + 30);
final _retTimes = _times(10 * 60, 23 * 60 + 30);

/// AIR_LINES.
const airLines = [
  (v: FlightLine.domestic, label: '국내선', origins: domesticAirOrigins),
  (v: FlightLine.international, label: '국제선', origins: internationalAirOrigins),
];

String airTimeZoneNote(
  Origin o,
  String Function(String, [Map<String, Object?>?]) t,
) {
  final behind = behindKst(o);
  return behind != 0
      ? t('현지 시각은 한국보다 {n}시간 느려요', {'n': behind ~/ 60})
      : t('한국과 시차 없음');
}

String airportName(String code, String fallback, BuildContext context) {
  if (code == 'CJU') return context.t('제주');
  for (final o in airOrigins) {
    if (o.key == code) return context.t(o.label);
  }
  return fallback;
}

Widget _grid(List<Widget> xs, {int cols = 2}) => LayoutBuilder(
  builder: (context, box) {
    final rows = <Widget>[];
    for (var i = 0; i < xs.length; i += cols) {
      rows.add(
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < i + cols; j++) ...[
                  if (j > i) const SizedBox(width: 8),
                  Expanded(child: j < xs.length ? xs[j] : const SizedBox()),
                ],
              ],
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  },
);

class CourseTransport extends ConsumerWidget {
  const CourseTransport({
    super.key,
    required this.draft,
    required this.patch,
    required this.today,
  });
  final CourseDraft draft;
  final DraftPatch patch;
  final String today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.tokens;
    final d = draft;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final mode = d.wide == WideMode.air ? 'air' : 'ship';
    final o = originOf(d.origin, mode);
    final intl = mode == 'air' && o.isInternational;
    final origins = mode == 'air'
        ? (intl ? internationalAirOrigins : domesticAirOrigins)
        : shipOrigins;
    SelectOption<String> optionOf(Origin x, [String? group]) => SelectOption(
      x.key,
      '${t(x.label)}${x.note != null ? ' (${t(x.note!)})' : ' (${durLabel(x.dur)})'}',
      group: group,
    );
    final originOpts = origins.map(optionOf).toList();
    final endOpts = [
      SelectOption('', t('출발지와 동일')),
      ...(mode == 'air'
          ? [
              for (final l in airLines)
                for (final x in l.origins) optionOf(x, t(l.label)),
            ]
          : originOpts),
    ];
    final end = originOf(d.originEnd ?? d.origin, mode);
    final intlTrip = intl || (mode == 'air' && end.isInternational);
    final resident = d.wide == WideMode.own && d.resident == true;
    final book = mode == 'air' ? Booking.air : Booking.ship;
    List<SelectOption<String>> withTime(List<String> xs, String v) {
      final all = xs.contains(v) ? xs : ([...xs, v]..sort());
      return [for (final x in all) SelectOption(x, x)];
    }

    Widget heading(String n, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            n,
            style: body(
              context,
              color: k.textPrimary,
              w: FontWeight.w700,
            ).copyWith(fontSize: 17),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: sectionTitle(context))),
        ],
      ),
    );
    final details = [
      if (o.airlines != null) t(o.airlines!),
      if (o.freq != null) t(o.freq!),
      if (o.first != null)
        '${t('첫 {a}', {'a': t(o.first!)})}${o.last != null ? ' / ${t('막 {b}', {'b': t(o.last!)})}' : ''}',
    ].join(' · ');
    const wide = [
      (v: WideMode.air, label: '항공'),
      (v: WideMode.ship, label: '배'),
      (v: WideMode.own, label: '자가용'),
    ];
    const local = [
      (v: LocalMode.driving, label: '렌트카', desc: '공항·항 인수 35분 반영'),
      (v: LocalMode.transit, label: '대중교통', desc: '버스·택시 — 정류장 대기 포함'),
    ];
    final airLine = intl ? FlightLine.international : FlightLine.domestic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading('01', t('광역 교통')),
        Semantics(
          label: t('광역 교통'),
          child: _grid(cols: 3, [
            for (final w in wide)
              OptionButton(
                on: d.wide == w.v,
                label: t(w.label),
                onPressed: () => patch(
                  (x) => x.copyWith(
                    wide: w.v,
                    origin: w.v == WideMode.air
                        ? (airOrigins.any((o) => o.key == x.origin)
                              ? x.origin
                              : 'GMP')
                        : (shipOrigins.any((o) => o.key == x.origin)
                              ? x.origin
                              : 'wando'),
                    originEnd: null,
                    local: w.v == WideMode.own
                        ? LocalMode.own
                        : x.local == LocalMode.own
                        ? LocalMode.driving
                        : x.local,
                  ),
                ),
              ),
          ]),
        ),
        if (d.wide == WideMode.air)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(
              label: t('항공 노선 구분'),
              child: _grid([
                for (final l in airLines)
                  OptionButton(
                    on: airLine == l.v,
                    label: t(l.label),
                    sub: t('{n}개 공항', {'n': l.origins.length}),
                    onPressed: () {
                      if (airLine != l.v) {
                        patch(
                          (x) => x.copyWith(
                            origin: l.origins.first.key,
                            originEnd: null,
                          ),
                        );
                      }
                    },
                  ),
              ]),
            ),
          ),
        if (!resident)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              '${t(o.label)} → ${t(mode == 'air' ? '제주국제공항' : '제주항')} · '
              '${t('약 {d}', {'d': durLabel(o.dur + (d.wide == WideMode.own ? 30 : 0))})}'
              '${intl ? ' · ${airTimeZoneNote(o, t)}' : ''}',
              style: label(context, color: k.fgMuted),
            ),
          ),
        if (d.wide == WideMode.own)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: PanelCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    t('제주는 섬이라 자가용만으로는 갈 수 없어요. 제주도민인가요?'),
                    style: label(context, w: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    label: t('제주도민 여부'),
                    child: _grid([
                      OptionButton(
                        on: d.resident == true,
                        label: t('예, 제주도민 — 섬 안 이동만'),
                        onPressed: () =>
                            patch((x) => x.copyWith(resident: true)),
                      ),
                      OptionButton(
                        on: d.resident == false,
                        label: t('아니요 — 카페리로 차를 싣고'),
                        onPressed: () =>
                            patch((x) => x.copyWith(resident: false)),
                      ),
                    ]),
                  ),
                  if (d.resident == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        t('고르기 전에는 카페리(차량 선적 30분 포함)로 계산해요.'),
                        style: caption(context, color: k.fgSubtle),
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (!resident)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: PanelCard(
              title: t('출발 · 귀가'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, box) {
                      final two = box.maxWidth >= 420;
                      final fields = [
                        OreumSelect<String>(
                          label: t('출발지'),
                          value: d.origin,
                          options: originOpts,
                          onChanged: (v) => patch((x) => x.copyWith(origin: v)),
                        ),
                        OreumSelect<String>(
                          label: t(
                            mode == 'air'
                                ? (intl ? AirUiCopy.depTime : '출발 시각 (항공편 출발)')
                                : '출발 시각 (출항)',
                          ),
                          value: d.depTime,
                          options: withTime(_depTimes, d.depTime),
                          onChanged: (v) => patch(
                            (x) =>
                                x.copyWith(depTime: v, inboundTransport: null),
                          ),
                        ),
                        OreumSelect<String>(
                          label: t('귀가지'),
                          value: d.originEnd ?? '',
                          options: endOpts,
                          onChanged: (v) => patch(
                            (x) => x.copyWith(originEnd: v.isEmpty ? null : v),
                          ),
                        ),
                        OreumSelect<String>(
                          label: t('여행지 출발 시각 (마지막 날)'),
                          value: d.retTime,
                          options: withTime(_retTimes, d.retTime),
                          onChanged: (v) => patch(
                            (x) =>
                                x.copyWith(retTime: v, outboundTransport: null),
                          ),
                        ),
                      ];
                      if (!two) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < fields.length; i++) ...[
                              if (i > 0) const SizedBox(height: 12),
                              fields[i],
                            ],
                          ],
                        );
                      }
                      return Column(
                        children: [
                          for (var i = 0; i < 4; i += 2)
                            Padding(
                              padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(flex: 135, child: fields[i]),
                                  const SizedBox(width: 8),
                                  Expanded(flex: 100, child: fields[i + 1]),
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${details.isNotEmpty ? '$details. ' : ''}'
                    '${t(mode == 'air' ? (intlTrip ? AirUiCopy.intlNote : '마지막 날은 여행지 출발 시각에서 렌터카 반납·탑승 수속 여유를 뺀 시각까지 일정을 마쳐요.') : '마지막 날은 여행지 출발 시각에서 반납·승선 여유를 뺀 시각까지 일정을 마쳐요.')}',
                    style: caption(context, color: k.fgSubtle),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: LinkChip(t(book.label), book.href),
                  ),
                ],
              ),
            ),
          ),
        if (!resident) LiveTransport(draft: d, patch: patch, today: today),
        if (d.wide == WideMode.air && hasAirlineStatistics(d.origin))
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Disclosure(
              boxed: false,
              icon: 'data',
              title: t('선택 공항의 과거 운항 통계'),
              child: AirlineStatisticsView(
                airportCode: d.origin,
                airportLabel: o.label,
              ),
            ),
          ),
        const SizedBox(height: 32),
        Disclosure(
          title: t('우도 배편 · 성산항 출발'),
          icon: 'info',
          child: UdoFerryCardEntry(
            key: ValueKey(d.startDate ?? 'today'),
            date: d.startDate ?? today,
          ),
        ),
        if (d.wide != WideMode.own) ...[
          const SizedBox(height: 32),
          heading('02', t('현지 이동')),
          Semantics(
            label: t('현지 이동'),
            child: _grid([
              for (final l in local)
                OptionButton(
                  on: d.local == l.v,
                  label: t(l.label),
                  sub: t(l.desc),
                  onPressed: () => patch((x) => x.copyWith(local: l.v)),
                ),
            ]),
          ),
          const SizedBox(height: 16),
          Disclosure(
            title: t('이동 요령'),
            icon: 'info',
            child: Text(
              t(
                '현지 구간은 카카오 길찾기(오늘 일정은 현재 교통, 이후 여행일은 출발 시각 교통 예측)를 우선 사용하고, 연결되지 않으면 OSM 도로 경로로 계산해요. 아직 받지 못한 구간은 직선거리로 추정해요. 대중교통은 실제 버스 노선과 달라 참고용이에요.',
              ),
              style: caption(context),
            ),
          ),
        ],
      ],
    );
  }
}

String _checkedTime(String iso) {
  final s = Kst.stamp(iso);
  if (s.length < 16) return s;
  final m = int.parse(s.substring(5, 7)), d = int.parse(s.substring(8, 10));
  return '$m. $d. ${s.substring(11, 16)}';
}

/// 항공편 · 배편 운항 확인 — queried only on 「운항정보 조회」.
class LiveTransport extends ConsumerStatefulWidget {
  const LiveTransport({
    super.key,
    required this.draft,
    required this.patch,
    required this.today,
  });
  final CourseDraft draft;
  final DraftPatch patch;
  final String today;
  @override
  ConsumerState<LiveTransport> createState() => _LiveTransportState();
}

class _LiveTransportState extends ConsumerState<LiveTransport> {
  TransportDirection _direction = TransportDirection.inbound;
  final _flight = TextEditingController();
  late final _ship = TextEditingController(
    text: defaultShip[widget.draft.origin] ?? '',
  );
  FerryKind _kind = FerryKind.schedule;
  AirLookup? _airPick;
  TransportResult<Object>? _result;
  bool _loading = false, _error = false;
  int _limit = 10;
  String _loadedKey = '';
  int _seq = 0;

  @override
  void dispose() {
    _seq++;
    _flight.dispose();
    _ship.dispose();
    super.dispose();
  }

  LookupContext get _ctx =>
      LookupContext(widget.draft, _direction, widget.today);

  String get _context {
    final c = _ctx;
    return '${c.mode}|${_direction.wire}|${c.date}|${c.origin}|${_kind.name}|'
        '${c.airKind(_airPick).name}|${_flight.text}|${_ship.text}';
  }

  Future<void> _lookup() async {
    final request = ++_seq, key = _context;
    final c = _ctx;
    setState(() {
      _loading = true;
      _error = false;
      _result = null;
      _loadedKey = key;
      _limit = 10;
    });
    final path = c.path(
      airPick: _airPick,
      flight: _flight.text,
      ship: _ship.text,
      kind: _kind,
    );
    try {
      final data = await ref.read(apiClientProvider).get(path);
      if (!mounted || _seq != request || _context != key) return;
      setState(
        () => _result = c.mode == 'air'
            ? TransportResult.flights(data)
            : TransportResult.ferries(data),
      );
    } catch (_) {
      if (mounted && _seq == request && _context == key) {
        setState(() => _error = true);
      }
    } finally {
      if (mounted && _seq == request) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final c = _ctx;
    final air = c.mode == 'air';
    final airKind = c.airKind(_airPick);
    final data = _loadedKey == _context ? _result : null;
    final selected = appliedTransport(widget.draft, _direction, widget.today);
    final inbound = _direction == TransportDirection.inbound;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: PanelCard(
        title: t(air ? '항공편 운항 확인' : '배편 운항 확인'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t(
                air
                    ? '여행일의 제주 출도착 시각을 조회하고 일정에 반영해요.'
                    : '제주·가파도·마라도 등 제공되는 항로의 시간표와 운항예보를 확인해요.',
              ),
              style: caption(context),
            ),
            const SizedBox(height: 12),
            Semantics(
              label: t('교통편 조회 방향'),
              child: _grid([
                OptionButton(
                  on: inbound,
                  label: t('가는 날'),
                  onPressed: () =>
                      setState(() => _direction = TransportDirection.inbound),
                ),
                OptionButton(
                  on: !inbound,
                  label: t('오는 날'),
                  onPressed: () =>
                      setState(() => _direction = TransportDirection.outbound),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            Text(
              '${c.date} · ${t(air ? (inbound ? '제주 도착' : '제주 출발') : '출항일')}',
              style: caption(context, color: k.fg, w: FontWeight.w600),
            ),
            if (air) ...[
              const SizedBox(height: 12),
              Semantics(
                label: t(AirUiCopy.lookupKind),
                child: _grid([
                  for (final e in airLookups.entries)
                    OptionButton(
                      on: airKind == e.key,
                      label: t(e.value),
                      onPressed: () => setState(() => _airPick = e.key),
                    ),
                ]),
              ),
              if (airKind == AirLookup.plan)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(t(AirUiCopy.planNote), style: caption(context)),
                ),
            ] else ...[
              const SizedBox(height: 12),
              Semantics(
                label: t('배편 정보 종류'),
                child: _grid([
                  OptionButton(
                    on: _kind == FerryKind.schedule,
                    label: t('운항 스케줄'),
                    onPressed: () => setState(() => _kind = FerryKind.schedule),
                  ),
                  OptionButton(
                    on: _kind == FerryKind.forecast,
                    label: t('운항예보'),
                    onPressed: () => setState(() => _kind = FerryKind.forecast),
                  ),
                ]),
              ),
            ],
            if (air || _kind == FerryKind.schedule) ...[
              const SizedBox(height: 12),
              OreumInput(
                label: t(air ? '항공편명 (선택)' : '선박명'),
                controller: air ? _flight : _ship,
                hint: t(air ? '예: KE1201' : '예: 블루레이2호'),
                maxLength: air ? 10 : 40,
                onChanged: (v) {
                  if (air && v != v.toUpperCase()) {
                    _flight.value = _flight.value.copyWith(
                      text: v.toUpperCase(),
                    );
                  }
                  setState(() {});
                },
              ),
              if (!air)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in ships.take(6))
                        MiniChip(
                          label: s,
                          onPressed: () => setState(() => _ship.text = s),
                        ),
                    ],
                  ),
                ),
            ],
            if (!air && _kind == FerryKind.forecast)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  t('운항예보는 확정 운항이 아닙니다. 오늘·내일 예보만 제공하며 발표 전에는 결과가 없을 수 있어요.'),
                  style: caption(context),
                ),
              ),
            const SizedBox(height: 12),
            OreumButton(
              block: true,
              onPressed:
                  _loading ||
                      (!air &&
                          _kind == FerryKind.schedule &&
                          _ship.text.trim().isEmpty)
                  ? null
                  : _lookup,
              child: Text(t(_loading ? '운항정보 확인 중…' : '운항정보 조회')),
            ),
            if (selected != null)
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: k.primaryWeak,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${selected.name} · ${selected.time} · ${t('일정에 반영됨')}',
                        style: caption(context, color: k.primaryStrong),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${t(selected.planned ? AirUiCopy.planApplied : '조회 당시 시각입니다. 출발 전 다시 확인해 주세요.')} (${_checkedTime(selected.checkedAt)} KST)',
                        style: caption(context, color: k.primaryStrong),
                      ),
                      TextLink(
                        t('반영 해제'),
                        small: true,
                        color: k.primaryStrong,
                        onPressed: () => widget.patch(
                          (x) => inbound
                              ? x.copyWith(inboundTransport: null)
                              : x.copyWith(outboundTransport: null),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_error && _loadedKey == _context)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: InlineNotice(
                  t('운항정보를 불러오지 못했어요. 입력값을 확인한 뒤 다시 조회해 주세요.'),
                  kind: NoticeKind.error,
                ),
              ),
            if (data != null) ..._results(context, c, data),
            const SizedBox(height: 12),
            Text(
              t(
                air
                    ? '제주 도착 시각을 반영하면 출발지 시각은 소요시간으로 추정해요. 귀가편은 지연돼도 예정 시각을 기준으로 수속 여유를 확보해요.'
                    : '도착 시각은 예상 소요시간으로 계산해요. 제주항과 선택한 출발지를 연결하는 편만 일정에 반영할 수 있어요. 성산–우도는 아래 우도 배편에서 공식 게시 시간표를 확인하세요.',
              ),
              style: caption(context, color: k.fgSubtle),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: ExternalLink(
                t('공식 운항 안내'),
                air
                    ? 'https://www.airport.co.kr/jeju/index.do'
                    : 'https://komsa.or.kr/kor/sub03_0202.do',
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _results(
    BuildContext context,
    LookupContext c,
    TransportResult<Object> data,
  ) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final air = c.mode == 'air';
    final inbound = _direction == TransportDirection.inbound;
    return [
      const SizedBox(height: 12),
      if (data.message != null)
        Text(
          t(data.message!),
          style: caption(context, color: data.stale ? k.danger : k.fgMuted),
        ),
      if (data.status == TransportStatus.empty)
        Text(
          t('해당 조건의 제공 자료가 없습니다. 운항하지 않는다는 뜻은 아니며 항공사·선사에서 확인해 주세요.'),
          style: caption(context),
        ),
      if (data.partial)
        Text(
          t('제공 결과 중 일부만 표시합니다. 공식 안내에서 전체 운항편을 확인해 주세요.'),
          style: caption(context, color: k.danger),
        ),
      for (final x in data.items.take(_limit))
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: k.fillWeak,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Text(
                    x is FlightInfo ? x.flight : (x as FerryInfo).vessel,
                    style: label(context, w: FontWeight.w700),
                  ),
                  Text(
                    t(x is FlightInfo ? x.status : (x as FerryInfo).status),
                    style: caption(
                      context,
                      color:
                          (x is FlightInfo
                              ? x.blocked
                              : (x as FerryInfo).blocked)
                          ? k.danger
                          : k.fgMuted,
                      w:
                          (x is FlightInfo
                              ? x.blocked
                              : (x as FerryInfo).blocked)
                          ? FontWeight.w700
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (x is FlightInfo) ...[
                Text(
                  '${airportName(x.fromCode, x.from, context)} → ${airportName(x.toCode, x.to, context)}',
                  style: caption(context, color: k.fg),
                ),
                Text(
                  '${t('예정')} ${x.scheduled}'
                  '${x.estimated != null && x.estimated != x.scheduled ? ' · ${t('변경')} ${x.estimated}' : ''}',
                  style: caption(context, color: k.fg),
                ),
              ] else if (x is FerryInfo) ...[
                Text(
                  !air && _kind == FerryKind.forecast
                      ? '${t('출항지')} ${x.from} · ${t('기항지')} ${x.to}'
                      : '${x.from} → ${x.to}',
                  style: caption(context, color: k.fg),
                ),
                Text(
                  '${t('출항')} ${x.time ?? t('시각 미제공')} · ${x.route}',
                  style: caption(context, color: k.fg),
                ),
                if (x.reason.isNotEmpty)
                  Text(x.reason, style: caption(context, color: k.danger)),
              ],
              if (c.canApply(data, x, kind: _kind))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OreumButton(
                    variant: ButtonVariant.outline,
                    block: true,
                    onPressed: () {
                      final next = c.apply(data, x);
                      if (next != null) widget.patch((_) => next);
                    },
                    child: Text(
                      t(air && inbound ? '제주 도착 시각 반영' : '출발 예정 시각 반영'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      if (data.items.length > _limit)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: OreumButton(
            variant: ButtonVariant.secondary,
            block: true,
            onPressed: () => setState(() => _limit += 20),
            child: Text('${t('운항편 더 보기')} (${data.items.length - _limit})'),
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (data.sourceUrl.isNotEmpty)
              ExternalLink(t(data.source), data.sourceUrl)
            else
              Text(t(data.source), style: micro(context)),
            if (data.checkedAt != null)
              Text(
                ' · ${_checkedTime(data.checkedAt!)} KST',
                style: micro(context),
              ),
            if (data.cached)
              Text(' · ${t('저장된 조회 결과')}', style: micro(context)),
          ],
        ),
      ),
    ];
  }
}

/// ✈ 제주 항공 노선 통계 (2011–2019) — airline-data.json, loaded once.
class AirlineStatisticsView extends ConsumerStatefulWidget {
  const AirlineStatisticsView({super.key, this.airportCode, this.airportLabel});
  final String? airportCode;
  final String? airportLabel;
  @override
  ConsumerState<AirlineStatisticsView> createState() => _AirlineStatsState();
}

class _AirlineStatsState extends ConsumerState<AirlineStatisticsView> {
  late final Future<AirlineData> _data = ref
      .read(staticJsonRepositoryProvider)
      .read('airline-data.json')
      .then(AirlineData.fromJson);
  int? _year;
  String _carrier = '';
  String _category = '국내선';
  String _direction = 'in';
  String _route = '';

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final embedded = widget.airportCode != null;
    Widget frame(List<Widget> children) {
      final col = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
      return embedded
          ? Container(
              padding: const EdgeInsets.all(16),
              decoration: panelBox(context),
              child: col,
            )
          : col;
    }

    final title = Text(
      t('제주 항공 노선 통계'),
      style: embedded
          ? label(context, w: FontWeight.w700)
          : sectionTitle(context),
    );
    return FutureBuilder<AirlineData>(
      future: _data,
      builder: (context, snap) {
        final data = snap.data;
        if (data == null) {
          return frame([
            title,
            const SizedBox(height: 8),
            if (snap.hasError)
              Text(
                '${t('항공 통계를 불러오지 못했어요')}: ${t(snap.error is ApiException ? (snap.error as ApiException).message : '요청 실패')}',
                style: caption(context, color: k.danger),
              )
            else
              Row(
                children: [
                  const Spinner(),
                  const SizedBox(width: 6),
                  Text(t('항공 통계를 불러오는 중…'), style: caption(context)),
                ],
              ),
          ]);
        }
        final year = _year ?? data.years.last;
        final fixed = widget.airportCode == null
            ? null
            : airportStatistics(widget.airportCode!);
        final category = fixed?.category ?? _category;
        final airport = widget.airportCode != null
            ? (fixed?.city ?? '')
            : _route;
        final filter = FlightFilter(
          year: year,
          carrier: _carrier,
          category: category,
          direction: _direction,
          airport: airport,
        );
        final selected = filterFlights(data.rows, filter);
        final airports = {
          for (final r in data.rows.where((r) => r.category == category))
            r.origin == '제주' ? r.destination : r.origin,
        }.toList()..sort();
        String fmt(double? v) => v == null ? '—' : groupThousands(v.round());
        String value(List<FlightRow> rs, Metric m) {
          final s = totalMetric(rs, m);
          return '${fmt(s.value)}${s.value != null && s.missing > 0 ? '*' : ''}';
        }

        // 방향별 노선 — origin → destination groups, most flights first.
        final grouped = <String, List<FlightRow>>{};
        for (final r in selected) {
          (grouped['${r.origin} → ${r.destination}'] ??= []).add(r);
        }
        final routes = grouped.values.toList()
          ..sortStable(
            (a, b) => (totalMetric(b, Metric.flights).value ?? -1).compareTo(
              totalMetric(a, Metric.flights).value ?? -1,
            ),
          );
        final metricHeads = [
          for (final m in Metric.values) t(metricLabels[m]!),
        ];

        final selects = <Widget>[
          OreumSelect<int>(
            label: t('통계 연도'),
            value: year,
            options: [
              for (final y in data.years.reversed) SelectOption(y, '$y'),
            ],
            onChanged: (v) => setState(() => _year = v),
          ),
          OreumSelect<String>(
            label: t('항공사'),
            value: _carrier,
            options: [
              SelectOption('', t('6개 항공사 합계')),
              for (final c in data.carriers) SelectOption(c, t(c)),
            ],
            onChanged: (v) => setState(() => _carrier = v),
          ),
          OreumSelect<String>(
            label: t('운항 방향'),
            value: _direction,
            options: [
              SelectOption('in', t('제주 도착')),
              SelectOption('out', t('제주 출발')),
              SelectOption('both', t('양방향 합계')),
            ],
            onChanged: (v) => setState(() => _direction = v),
          ),
          if (!embedded) ...[
            OreumSelect<String>(
              label: t('노선 구분'),
              value: category,
              options: [
                SelectOption('국내선', t('국내선')),
                SelectOption('국제선', t('국제선')),
              ],
              onChanged: (v) => setState(() {
                _category = v;
                _route = '';
              }),
            ),
            OreumSelect<String>(
              label: t('상대 공항'),
              value: _route,
              options: [
                SelectOption('', t('전체 노선')),
                for (final a in airports) SelectOption(a, t(a)),
              ],
              onChanged: (v) => setState(() => _route = v),
            ),
          ],
        ];
        final inner = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _grid(selects),
            const SizedBox(height: 16),
            for (final m in Metric.values)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: k.line)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        t(metricLabels[m]!),
                        style: label(context, color: k.fgMuted),
                      ),
                    ),
                    Text(
                      value(selected, m),
                      style: body(
                        context,
                        w: FontWeight.w700,
                      ).copyWith(fontSize: 17),
                    ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: k.line)),
              ),
              child: Text(
                t(
                  '—: 원본 값 없음 · *: 값이 있는 항목만 합산. 결측은 0으로 계산하지 않습니다. 소계 행은 중복 합산하지 않습니다.',
                ),
                style: micro(context),
              ),
            ),
            if (selected.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  t('선택한 조건의 통계가 없습니다. 현재 미운항을 뜻하지 않습니다.'),
                  style: caption(context),
                ),
              ),
          ],
        );
        return frame([
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              title,
              Text('2011–2019 · ${t('과거 연간 통계')}', style: UiText.meta(k)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            t(
              '제주데이터허브 · KOSIS 기반 6개 항공사 자료입니다. 현재 운항 여부·시간표·예약 가능 여부를 나타내지 않습니다.',
            ),
            style: embedded
                ? caption(context)
                : label(context, color: k.fgMuted),
          ),
          if (embedded)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                '${t(widget.airportLabel ?? airport)} ↔ ${t('제주')}',
                style: label(context, color: k.textPrimary, w: FontWeight.w600),
              ),
            ),
          const SizedBox(height: 12),
          embedded
              ? inner
              : Container(
                  padding: const EdgeInsets.all(16),
                  decoration: panelBox(context),
                  child: inner,
                ),
          if (!embedded && selected.isNotEmpty) ...[
            const SizedBox(height: 16),
            StatsTable(
              title:
                  '$year · ${t(_carrier.isEmpty ? '6개 항공사 합계' : _carrier)} · ${t('방향별 노선')}',
              head: [t('노선'), ...metricHeads],
              maxHeight: 320,
              rows: [
                for (final g in routes)
                  [
                    '${t(g.first.origin)} → ${t(g.first.destination)}',
                    for (final m in Metric.values) value(g, m),
                  ],
              ],
            ),
          ],
          const SizedBox(height: 8),
          Disclosure(
            boxed: false,
            title: t('연도별 추이 및 원본 출처'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StatsTable(
                  title: t('현재 필터 기준 · 연간 합계'),
                  smallCaption: true,
                  head: [t('통계 연도'), ...metricHeads],
                  rows: [
                    for (final y in data.years)
                      [
                        '$y',
                        for (final m in Metric.values)
                          value(
                            filterFlights(data.rows, filter.withYear(y)),
                            m,
                          ),
                      ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${t('통합 자료와 항공사별 자료를 대조했으며, 통합 자료를 한 번만 집계합니다.')} · ${t('원본 수집일')} ${data.retrievedAt.length >= 10 ? data.retrievedAt.substring(0, 10) : data.retrievedAt}',
                  style: micro(context),
                ),
                Wrap(
                  spacing: 12,
                  children: [
                    for (final s in data.sources)
                      ExternalLink(t('${s['name']}'), '${s['page']}'),
                  ],
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextLink(
              t('현재 항공편·예약 확인'),
              external: true,
              onPressed: () => openLink(context, Booking.air.href),
            ),
          ),
        ]);
      },
    );
  }
}

/// Helper used by OreumIcon-less callers.
Widget newTabIcon(BuildContext context) =>
    OreumIcon('external-link', size: 14, color: context.tokens.fgSubtle);

/// A boxed statistics table (AirlineStatistics `<table>`): caption, a
/// header row, row headers in the first column; scrolls sideways (and
/// down past [maxHeight]).
class StatsTable extends StatelessWidget {
  const StatsTable({
    super.key,
    required this.title,
    required this.head,
    required this.rows,
    this.maxHeight,
    this.smallCaption = false,
  });
  final String title;
  final List<String> head;
  final List<List<String>> rows;
  final double? maxHeight;
  final bool smallCaption;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    Widget cell(String s, {bool th = false, bool row = false}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Text(
        s,
        softWrap: false,
        style: th
            ? caption(context, color: k.fgSubtle, w: FontWeight.w600)
            : row
            ? caption(context, color: k.fg, w: FontWeight.w500)
            : caption(context, color: k.fgMuted),
      ),
    );
    Widget table = Table(
      defaultColumnWidth: const IntrinsicColumnWidth(),
      children: [
        TableRow(
          decoration: BoxDecoration(color: k.fillWeak),
          children: [for (final h in head) cell(h, th: true)],
        ),
        for (final r in rows)
          TableRow(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: k.line)),
            ),
            children: [for (final (i, c) in r.indexed) cell(c, row: i == 0)],
          ),
      ],
    );
    table = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: table,
    );
    if (maxHeight != null) {
      table = ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight!),
        child: SingleChildScrollView(child: table),
      );
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: k.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Text(
              title,
              style: smallCaption
                  ? micro(context)
                  : caption(context, color: k.fgMuted, w: FontWeight.w600),
            ),
          ),
          table,
        ],
      ),
    );
  }
}
