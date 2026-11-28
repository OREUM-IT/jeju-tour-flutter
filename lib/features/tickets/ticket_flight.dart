/// ✈ 운항 정보 연결 (editor) and the wallet's flight status
/// (client/features/tickets/TicketFlight.tsx).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/kst.dart';
import '../../data/providers.dart';
import '../../data/static/origins.dart';
import '../../i18n/i18n.dart';
import '../../models/transport.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/inputs.dart';
import '../../ui/selection.dart';
import '../account/form_kit.dart';
import 'ticket_model.dart';

/// airportName — 제주 / the origin label / the server's name.
String airportName(String code, String fallback, Translate t) {
  if (code == 'CJU') return t('제주');
  for (final o in airOrigins) {
    if (o.key == code) return t(o.label);
  }
  return fallback;
}

String flightRoute(FlightInfo x, Translate t) =>
    '${airportName(x.fromCode, x.from, t)} → ${airportName(x.toCode, x.to, t)}';

String jejuTime(FlightInfo x, Translate t) => t(
  x.direction == TransportDirection.inbound ? '제주 도착 {hm}' : '제주 출발 {hm}',
  {'hm': x.scheduled},
);

String _checkedTime(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return '';
  final w = d.toUtc().add(Kst.offset);
  return Kst.hhmm(w.hour * 60 + w.minute);
}

/// Looks flights up (the wallet and the editor share it; tests override it).
typedef FlightLookup =
    Future<TransportResult<FlightInfo>> Function(
      FlightLookupKind kind,
      String date, {
      required String direction,
      required String airport,
      String? no,
    });

final flightLookupProvider = Provider<FlightLookup>((ref) {
  final api = ref.watch(apiClientProvider);
  return (kind, date, {required direction, required airport, no}) async {
    final p = flightLookupPath(
      kind,
      date,
      direction: direction,
      airport: airport,
      no: no,
    );
    return TransportResult.flights(await api.get(p.path, query: p.query));
  };
});

/// 티켓 편집기 — find the ticket's flight on its date and link it.
class TicketFlightLink extends ConsumerStatefulWidget {
  const TicketFlightLink({
    super.key,
    required this.value,
    required this.onChanged,
    required this.today,
  });
  final TicketInput value;
  final ValueChanged<TicketInput> onChanged;
  final String today;

  @override
  ConsumerState<TicketFlightLink> createState() => _TicketFlightLinkState();
}

class _TicketFlightLinkState extends ConsumerState<TicketFlightLink> {
  late String _direction = widget.value.flight?.direction ?? 'in';
  late String _airport = widget.value.flight?.airport ?? 'GMP';
  late final _no = TextEditingController(
    text: widget.value.flight?.no ?? flightNumberOf(widget.value.seat),
  );
  TransportResult<FlightInfo>? _result;
  bool _loading = false, _failed = false;
  int _limit = 8, _seq = 0;

  @override
  void dispose() {
    _seq++;
    _no.dispose();
    super.dispose();
  }

  void _reset() => setState(() {
    _seq++;
    _result = null;
    _failed = false;
    _loading = false;
  });

  Future<void> _search(FlightLookupKind kind) async {
    if (kind == FlightLookupKind.none) return;
    final req = ++_seq;
    setState(() {
      _loading = true;
      _failed = false;
      _result = null;
      _limit = 8;
    });
    try {
      final no = flightNumberOf(_no.text);
      final r = await ref.read(flightLookupProvider)(
        kind,
        widget.value.date,
        direction: _direction,
        airport: _airport,
        no: no.isEmpty ? null : no,
      );
      if (_seq == req && mounted) setState(() => _result = r);
    } catch (_) {
      if (_seq == req && mounted) setState(() => _failed = true);
    } finally {
      if (_seq == req && mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final kind = flightLookupKind(widget.value.date, widget.today);
    final linked = widget.value.flight;
    final r = _result;
    final airports = [
      for (final o in domesticAirOrigins)
        SelectOption(o.key, t(o.label), group: t('국내선')),
      for (final o in internationalAirOrigins)
        SelectOption(o.key, t(o.label), group: t('국제선')),
    ];
    final airport = FieldBlock(
      small: true,
      weight: FontWeight.w500,
      label: t('상대 공항'),
      child: OreumSelect<String>(
        value: _airport,
        options: airports,
        onChanged: (v) {
          _airport = v;
          _reset();
        },
      ),
    );
    final no = FieldBlock(
      small: true,
      weight: FontWeight.w500,
      label: t('편명 (선택)'),
      child: OreumField(
        controller: _no,
        maxLength: 10,
        hint: t('예: 7C101'),
        textCapitalization: TextCapitalization.characters,
        onChanged: (s) {
          final up = s.toUpperCase();
          if (up != s) {
            _no.value = _no.value.copyWith(text: up);
          }
          _reset();
        },
        onSubmitted: (_) => _search(kind),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t('운항 정보 연결'),
            style: OreumType.label
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
          ),
          const SizedBox(height: 4),
          Text(
            t(
              '공항공사 운항 자료에서 이 항공권의 편을 찾아 연결해요. 연결하면 보관함에서 지연·결항과 정기 스케줄을 확인할 수 있어요.',
            ),
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
          if (linked != null) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: k.primaryWeak,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: t('연결됨'),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(
                            text:
                                ' · ${linked.no} · ${linked.direction == 'in' ? '${airportName(linked.airport, linked.airport, t)} → ${t('제주')}' : '${t('제주')} → ${airportName(linked.airport, linked.airport, t)}'}',
                          ),
                        ],
                      ),
                      style: OreumType.caption.copyWith(color: k.primaryStrong),
                    ),
                    OreumButton(
                      size: ButtonSize.sm,
                      variant: ButtonVariant.ghost,
                      onPressed: () =>
                          widget.onChanged(widget.value.copyWith(flight: null)),
                      child: Text(t('연결 해제')),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          // role="radiogroup" aria-label={t('항공편 방향')} (TicketFlight.tsx).
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: t('항공편 방향'),
            child: Row(
              children: [
                for (final d in const [
                  ('in', '제주행', '제주 도착 시각'),
                  ('out', '제주발', '제주 출발 시각'),
                ]) ...[
                  if (d.$1 == 'out') const SizedBox(width: 8),
                  Expanded(
                    child: Semantics(
                      inMutuallyExclusiveGroup: true,
                      checked: _direction == d.$1,
                      child: OptionButton(
                        on: _direction == d.$1,
                        label: t(d.$2),
                        sub: t(d.$3),
                        onPressed: () {
                          _direction = d.$1;
                          _reset();
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, c) => c.maxWidth >= 428
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 14, child: airport),
                      const SizedBox(width: 12),
                      Expanded(flex: 10, child: no),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [airport, const SizedBox(height: 12), no],
                  ),
          ),
          const SizedBox(height: 12),
          Text(
            kind == FlightLookupKind.none
                ? t(
                    widget.value.date.isNotEmpty
                        ? '오늘 기준 3일 전부터 1년 뒤까지의 이용일만 찾을 수 있어요.'
                        : '이용일을 먼저 고르면 그날 운항편을 찾을 수 있어요.',
                  )
                : t(
                    kind == FlightLookupKind.live
                        ? '실시간 운항 자료 — 지연·결항까지 확인해요.'
                        : '정기 운항 스케줄 — 그 요일에 운항하는 예정 편이에요.',
                  ),
            style: kind == FlightLookupKind.none
                ? OreumType.caption.copyWith(color: k.fgMuted)
                : OreumType.micro.copyWith(color: k.fgSubtle),
          ),
          const SizedBox(height: 8),
          OreumButton(
            block: true,
            variant: ButtonVariant.secondary,
            onPressed: kind == FlightLookupKind.none || _loading
                ? null
                : () => _search(kind),
            child: Text(t(_loading ? '찾는 중…' : '운항편 찾기')),
          ),
          if (_failed) ...[
            const SizedBox(height: 8),
            Text(
              t('운항 정보를 불러오지 못했어요. 잠시 후 다시 찾아 주세요.'),
              style: OreumType.caption.copyWith(color: k.danger),
            ),
          ],
          if (r != null) ...[
            const SizedBox(height: 12),
            if (r.message != null)
              Text(
                t(r.message!),
                style: OreumType.caption.copyWith(color: k.fgMuted),
              ),
            if (r.items.isEmpty && r.status != TransportStatus.unavailable)
              Text(
                t('찾는 편이 없어요. 공항 · 방향 · 편명과 이용일을 확인해 주세요.'),
                style: OreumType.caption.copyWith(color: k.fgMuted),
              ),
            for (final x in r.items.take(_limit)) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: k.fillWeak,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: x.flight,
                                style: OreumType.label.weight(FontWeight.w700),
                              ),
                              TextSpan(
                                text: ' · ${flightRoute(x, t)}',
                                style: TextStyle(color: k.fgMuted),
                              ),
                            ],
                          ),
                          style: OreumType.caption.copyWith(color: k.fg),
                        ),
                        Text(
                          '${jejuTime(x, t)}${x.estimated != null && x.estimated != x.scheduled ? ' · ${t('변경')} ${x.estimated}' : ''} · ${t(x.status)}',
                          style: OreumType.caption.copyWith(color: k.fg),
                        ),
                      ],
                    ),
                    OreumButton(
                      size: ButtonSize.sm,
                      variant: linked?.no == x.flight
                          ? ButtonVariant.soft
                          : ButtonVariant.outline,
                      onPressed: () {
                        widget.onChanged(
                          ticketFillFromFlight(
                            widget.value,
                            x,
                            flightRoute(x, t),
                            _airport,
                          ),
                        );
                        _reset();
                      },
                      child: Text(
                        t(linked?.no == x.flight ? '다시 연결' : '이 편 연결'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (r.items.length > _limit) ...[
              const SizedBox(height: 8),
              OreumButton(
                block: true,
                variant: ButtonVariant.ghost,
                onPressed: () => setState(() => _limit += 20),
                child: Text('${t('운항편 더 보기')} (${r.items.length - _limit})'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// 보관함 — the linked flight's status (live from D−6, else the schedule).
class TicketFlightStatus extends ConsumerStatefulWidget {
  const TicketFlightStatus({
    super.key,
    required this.ticket,
    required this.today,
  });
  final TravelTicket ticket;
  final String today;

  @override
  ConsumerState<TicketFlightStatus> createState() => _TicketFlightStatusState();
}

class _TicketFlightStatusState extends ConsumerState<TicketFlightStatus> {
  TransportResult<FlightInfo>? _result;
  bool _loading = false, _failed = false;
  int _seq = 0;

  FlightLookupKind get _kind =>
      flightLookupKind(widget.ticket.date, widget.today);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(TicketFlightStatus old) {
    super.didUpdateWidget(old);
    if (old.ticket.date != widget.ticket.date ||
        old.ticket.input.flight != widget.ticket.input.flight) {
      _load();
    }
  }

  @override
  void dispose() {
    _seq++;
    super.dispose();
  }

  Future<void> _load() async {
    final f = widget.ticket.input.flight;
    final kind = _kind;
    if (kind == FlightLookupKind.none || f == null) return;
    final req = ++_seq;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final r = await ref.read(flightLookupProvider)(
        kind,
        widget.ticket.date,
        direction: f.direction,
        airport: f.airport,
        no: f.no,
      );
      if (_seq == req && mounted) setState(() => _result = r);
    } catch (_) {
      if (_seq == req && mounted) setState(() => _failed = true);
    } finally {
      if (_seq == req && mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final f = widget.ticket.input.flight!;
    final kind = _kind;
    if (kind == FlightLookupKind.none) {
      return widget.ticket.date.isNotEmpty
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                t('이용일을 정하면 운항 상태를 확인할 수 있어요.'),
                style: OreumType.caption.copyWith(color: k.fgMuted),
              ),
            );
    }
    final r = _result;
    final view = _failed
        ? (tone: FlightTone.unavailable, item: null)
        : r == null
        ? null
        : flightStatusView(r, kind, f.no);
    final x = view?.item;
    final live = kind == FlightLookupKind.live;
    final summary = view == null
        ? ''
        : switch (view.tone) {
            FlightTone.blocked => t('{status} — 항공사 안내를 확인하세요.', {
              'status': t(x!.status),
            }),
            FlightTone.changed => t('시각이 바뀌었어요: {from} → {to}', {
              'from': x!.scheduled,
              'to': x.estimated,
            }),
            FlightTone.ok => t('예정 시각에 변경이 없어요.'),
            FlightTone.planned => t('정기 스케줄에 있는 편이에요. 지연·결항은 여행 6일 전부터 확인돼요.'),
            FlightTone.missing => t(
              live
                  ? '이 날 운항 목록에서 {no} 편을 찾지 못했어요. 편명 · 날짜를 확인하거나 항공사에 문의하세요.'
                  : '정기 스케줄에서 이 날 {no} 편을 찾지 못했어요. 운항 요일이나 시즌이 바뀌었을 수 있어요.',
              {'no': f.no},
            ),
            FlightTone.unavailable => t('운항 정보를 불러오지 못했어요.'),
          };
    final (bg, fg) = switch (view?.tone) {
      FlightTone.changed || FlightTone.missing => (k.warningWeak, k.fg),
      FlightTone.blocked => (k.dangerWeak, k.danger),
      FlightTone.unavailable => (k.fillWeak, k.fgMuted),
      _ => (k.fillWeak, k.fg),
    };
    final head = t(live ? '운항 상태' : '정기 스케줄');
    return Semantics(
      liveRegion: true,
      label: '$head ${f.no}',
      container: true,
      child: Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: DefaultTextStyle.merge(
          style: OreumType.caption.copyWith(color: fg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    '$head · ${f.no}',
                    style: OreumType.label
                        .weight(FontWeight.w700)
                        .copyWith(color: fg),
                  ),
                  OreumButton(
                    size: ButtonSize.sm,
                    variant: ButtonVariant.ghost,
                    onPressed: _loading ? null : _load,
                    child: Text(t('다시 확인')),
                  ),
                ],
              ),
              if (view == null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: StatusLine(
                    t('운항 정보를 확인하는 중…'),
                    style: OreumType.caption.copyWith(color: k.fgMuted),
                  ),
                )
              else ...[
                if (x != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${flightRoute(x, t)} · ${jejuTime(x, t)}${live ? ' · ${t(x.status)}' : ''}',
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    summary,
                    style: view.tone == FlightTone.blocked
                        ? const TextStyle(fontWeight: FontWeight.w600)
                        : null,
                  ),
                ),
                if (r?.message != null && view.tone != FlightTone.unavailable)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      t(r!.message!),
                      style: TextStyle(color: k.fgMuted),
                    ),
                  ),
                if (r?.checkedAt != null && view.tone != FlightTone.unavailable)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${t(r!.source)} · ${_checkedTime(r.checkedAt!)} KST',
                      style: OreumType.micro.copyWith(color: k.fgSubtle),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
