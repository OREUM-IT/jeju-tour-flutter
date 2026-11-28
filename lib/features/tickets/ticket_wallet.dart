/// 내 티켓 보관함 (client/features/tickets/TicketWallet.tsx) — filters (trip,
/// kind, search), scopes (사용할 티켓 · 전체 · 지난 티켓 · 휴지통), the editor,
/// trash → restore / purge, the file viewer and the booking guide.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../auth/auth_providers.dart';
import '../../core/kst.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/modal.dart';
import '../../ui/pressable.dart';
import '../place/links.dart';
import '../account/form_kit.dart';
import '../account/member_call.dart';
import 'booking_banners.dart';
import 'ticket_editor.dart';
import 'ticket_flight.dart';
import 'ticket_model.dart';
import 'tickets_api.dart';

final ticketsApiProvider = Provider<TicketsApi>(
  (ref) => TicketsApi(
    ref.watch(apiClientProvider),
    ref.read(authControllerProvider),
  ),
);

/// Jeju today (tests override).
final ticketTodayProvider = Provider<String Function()>((ref) => Kst.today);

class TicketWallet extends ConsumerStatefulWidget {
  const TicketWallet({
    super.key,
    required this.trips,
    this.initialTrip = 'all',
  });
  final List<TicketTrip> trips;
  final String initialTrip;

  @override
  ConsumerState<TicketWallet> createState() => _TicketWalletState();
}

class _TicketWalletState extends ConsumerState<TicketWallet> {
  late String _trip = widget.initialTrip;
  String _scope = 'upcoming', _kind = 'all';
  final _query = TextEditingController();
  List<TravelTicket>? _tickets;
  bool _loading = true;
  String? _loadError;
  String _busy = '', _message = '', _error = '';
  String _draftId = '';
  int _seq = 0;

  TicketsApi get _api => ref.read(ticketsApiProvider);

  /// The member a piece of work starts for (memberHeaders' expectedUser).
  String? get _member => ref.read(authControllerProvider).userId;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _seq++;
    _query.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final req = ++_seq;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final list = await _api.list();
      if (req == _seq && mounted) setState(() => _tickets = list);
    } catch (e) {
      if (req == _seq && mounted) setState(() => _loadError = errorKey(e));
    } finally {
      if (req == _seq && mounted) setState(() => _loading = false);
    }
  }

  TicketTrip? get _selectedTrip {
    for (final p in widget.trips) {
      if (p.value == _trip) return p;
    }
    return null;
  }

  void _add([TicketInput? prefill]) {
    _draftId = const Uuid().v4();
    setState(() {
      _message = '';
      _error = '';
    });
    final trip = _selectedTrip;
    var initial = prefill ?? TicketInput.empty;
    if (trip != null) {
      initial = initial.copyWith(
        tripKind: trip.kind,
        tripId: trip.id,
        date: trip.date,
      );
    }
    _openEditor(initial);
  }

  void _openEditor(Object initial) {
    final owner = _member;
    showTicketEditor(
      context,
      initial: initial,
      trips: widget.trips,
      onSave: (data, file) => _save(initial, data, file, owner),
    );
  }

  Future<void> _save(
    Object initial,
    TicketInput data,
    Object? file,
    String? owner,
  ) async {
    final existing = initial is TravelTicket ? initial : null;
    final id = existing?.id ?? _draftId;
    await _api.save(
      id,
      data,
      revision: existing?.revision ?? 0,
      file: file,
      owner: owner,
    );
    if (!mounted) return;
    final today = ref.read(ticketTodayProvider)();
    setState(() {
      _scope = ticketDone(data, today) ? 'past' : 'upcoming';
      _kind = 'all';
      _query.clear();
      _trip = data.tripKind != null
          ? '${data.tripKind}:${data.tripId}'
          : 'none';
      _message = '티켓을 내 계정에 저장했어요.';
    });
    _reload();
  }

  Future<void> _archive(TravelTicket p, bool deleted) async {
    final owner = _member;
    setState(() {
      _busy = p.id;
      _error = '';
    });
    try {
      await _api.archive(p, deleted, owner: owner);
      if (!mounted) return;
      setState(
        () => _message = deleted ? '휴지통으로 이동했어요. 언제든 복원할 수 있어요.' : '티켓을 복원했어요.',
      );
      _reload();
    } catch (e) {
      if (mounted) setState(() => _error = errorKey(e));
    } finally {
      if (mounted) setState(() => _busy = '');
    }
  }

  Future<void> _purge(TravelTicket p) async {
    // Purge is offered only in the trash (the server rejects the rest).
    if (!p.deleted) return;
    final owner = _member;
    final ok = await confirmAction(
      context,
      context.t('「{name}」와 첨부 파일을 영구 삭제할까요? 되돌릴 수 없어요.', {'name': p.title}),
      confirmLabel: '영구 삭제',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = p.id;
      _error = '';
    });
    try {
      await _api.purge(p, owner: owner);
      if (!mounted) return;
      setState(() => _message = '티켓과 첨부 파일을 삭제했어요.');
      _reload();
    } catch (e) {
      if (mounted) setState(() => _error = errorKey(e));
    } finally {
      if (mounted) setState(() => _busy = '');
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final today = ref.watch(ticketTodayProvider)();
    final tickets = _tickets ?? const <TravelTicket>[];
    final extra = <String, TicketTrip>{};
    for (final p in tickets) {
      final kind = p.input.tripKind, id = p.input.tripId;
      if (kind == null || id == null) continue;
      final v = '$kind:$id';
      if (widget.trips.any((x) => x.value == v)) continue;
      extra.putIfAbsent(
        v,
        () => TicketTrip(
          value: v,
          kind: kind,
          id: id,
          name: p.tripName.isNotEmpty ? p.tripName : t('이전 여행'),
        ),
      );
    }
    final filterTrips = [...widget.trips, ...extra.values];
    final show = filterTickets(
      tickets,
      today: today,
      trip: _trip,
      scope: _scope,
      kind: _kind,
      query: _query.text,
    );
    final w = MediaQuery.sizeOf(context).width;
    final filters = [
      FieldBlock(
        small: true,
        weight: FontWeight.w400,
        label: t('여행별 보기'),
        child: OreumSelect<String>(
          value:
              filterTrips.any((p) => p.value == _trip) ||
                  _trip == 'all' ||
                  _trip == 'none'
              ? _trip
              : 'all',
          options: [
            SelectOption('all', t('전체 여행')),
            SelectOption('none', t('여행 연결 안 함')),
            for (final p in filterTrips) SelectOption(p.value, p.name),
          ],
          onChanged: (v) => setState(() => _trip = v),
        ),
      ),
      FieldBlock(
        small: true,
        weight: FontWeight.w400,
        label: t('티켓 종류'),
        child: OreumSelect<String>(
          value: _kind,
          options: [
            SelectOption('all', t('모든 티켓')),
            for (final e in ticketKinds.entries)
              SelectOption(e.key, t(e.value)),
          ],
          onChanged: (v) => setState(() => _kind = v),
        ),
      ),
      FieldBlock(
        small: true,
        weight: FontWeight.w400,
        label: t('티켓 검색'),
        child: OreumField(
          controller: _query,
          hint: t('이름·예약번호·장소'),
          onChanged: (_) => setState(() {}),
        ),
      ),
    ];
    final err = _error.isNotEmpty ? _error : _loadError;
    Widget body;
    if (_loading && _tickets == null) {
      body = StatusLine(
        t('티켓을 불러오는 중…'),
        center: true,
        padding: const EdgeInsets.symmetric(vertical: 32),
      );
    } else if (_loadError != null && _tickets == null) {
      body = const SizedBox.shrink();
    } else if (show.isEmpty) {
      body = EmptyState(
        icon: 'ticket',
        title: t('표시할 티켓이 없어요'),
        desc: t(
          _scope == 'trash'
              ? '휴지통으로 보낸 티켓을 여기서 복원할 수 있어요.'
              : '티켓을 추가하거나 다른 여행·종류·보관 상태를 선택해 보세요.',
        ),
      );
    } else {
      final cards = [
        for (final p in show)
          _TicketCard(
            key: ValueKey('ticket-${p.id}'),
            ticket: p,
            today: today,
            busy: _busy.isNotEmpty,
            onEdit: () => _openEditor(p),
            onArchive: (d) => _archive(p, d),
            onPurge: () => _purge(p),
            onOpenFile: () => showTicketFile(context, p),
          ),
      ];
      body = w >= Breakpoints.lg
          ? TwoColumns(gap: 16, children: cards)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(height: 16),
                  cards[i],
                ],
              ],
            );
    }
    final trip = _selectedTrip;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Section(
          title: t('내 티켓 보관함'),
          meta: t('{n}개', {'n': tickets.where((p) => !p.deleted).length}),
          action: OreumButton(
            key: const ValueKey('ticket-add'),
            icon: 'plus',
            onPressed: () => _add(),
            child: Text(t('티켓 추가')),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('항공권부터 전시·공연, 관광패스와 탐방 예약까지. 예약 정보와 이미지·PDF를 여행별로 모아 보세요.'),
                style: OreumType.caption.copyWith(color: k.fgMuted),
              ),
              const SizedBox(height: 16),
              if (w >= Breakpoints.sm)
                TwoColumns(columns: 3, children: filters)
              else
                for (var i = 0; i < filters.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  filters[i],
                ],
              const SizedBox(height: 16),
              Semantics(
                container: true,
                label: t('티켓 보관 상태'),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final s in const [
                      ('upcoming', '사용할 티켓'),
                      ('all', '전체'),
                      ('past', '지난 티켓'),
                      ('trash', '휴지통'),
                    ])
                      ScopeChip(
                        key: ValueKey('scope-${s.$1}'),
                        label: t(s.$2),
                        on: _scope == s.$1,
                        onPressed: () => setState(() => _scope = s.$1),
                      ),
                    OreumButton(
                      size: ButtonSize.sm,
                      variant: ButtonVariant.ghost,
                      onPressed: _reload,
                      child: Text(t('새로고침')),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_message.isNotEmpty) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    t(_message),
                    style: OreumType.caption.copyWith(color: k.success),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (err != null) ...[
                Semantics(
                  liveRegion: true,
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    children: [
                      Text(
                        t(err),
                        style: OreumType.caption.copyWith(color: k.danger),
                      ),
                      UnderlineButton(
                        label: t('다시 시도'),
                        color: k.danger,
                        minHeight: 32,
                        onPressed: _reload,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              body,
            ],
          ),
        ),
        const SizedBox(height: 32),
        BookingBanners(
          places: trip?.places ?? [for (final p in widget.trips) ...p.places],
          onAdd: _add,
        ),
      ],
    );
  }
}

class _TicketCard extends StatefulWidget {
  const _TicketCard({
    super.key,
    required this.ticket,
    required this.today,
    required this.busy,
    required this.onEdit,
    required this.onArchive,
    required this.onPurge,
    required this.onOpenFile,
  });
  final TravelTicket ticket;
  final String today;
  final bool busy;
  final VoidCallback onEdit;
  final ValueChanged<bool> onArchive;
  final VoidCallback onPurge;
  final VoidCallback onOpenFile;

  @override
  State<_TicketCard> createState() => _TicketCardState();
}

class _TicketCardState extends State<_TicketCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final p = widget.ticket;
    final i = p.input;
    final timing = ticketTiming(i, widget.today);
    final details = [
      ('예약번호', i.reference),
      ('좌석·항공편·선박명', i.seat),
      ('예매처', i.provider),
      ('메모', i.note),
    ].where((e) => e.$2.isNotEmpty).toList();
    final showFlight =
        i.kind == 'flight' &&
        i.flight != null &&
        !p.deleted &&
        i.status != 'used' &&
        i.status != 'cancelled' &&
        timing != TicketTiming.past;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OreumBadge(t(ticketKinds[i.kind] ?? i.kind)),
              OreumBadge(
                t(ticketStatuses[i.status] ?? i.status),
                tone: i.status == 'booked' ? BadgeTone.green : BadgeTone.slate,
              ),
              if (timing == TicketTiming.today &&
                  !p.deleted &&
                  i.status == 'booked')
                OreumBadge(t('오늘 사용'), tone: BadgeTone.amber),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            i.title,
            style: OreumType.bodyLg
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
          ),
          const SizedBox(height: 4),
          Text(
            '${i.date.isNotEmpty ? i.date : t('이용일 미정')}${i.time.isNotEmpty ? ' · ${i.time}' : ''}${i.endDate.isNotEmpty && i.endDate != i.date ? ' ~ ${i.endDate}' : ''}',
            style: OreumType.label
                .weight(FontWeight.w600)
                .copyWith(color: k.fg),
          ),
          const SizedBox(height: 4),
          Text(
            '${t('{n}명', {'n': i.people})}${i.location.isNotEmpty ? ' · ${i.location}' : ''}',
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
          if (showFlight) TicketFlightStatus(ticket: p, today: widget.today),
          if (p.tripName.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              p.tripName,
              style: OreumType.caption.copyWith(color: k.textPrimary),
            ),
          ],
          if (details.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: k.line)),
              ),
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Pressable(
                    onTap: () => setState(() => _open = !_open),
                    borderRadius: BorderRadius.circular(8),
                    builder: (_, s) => ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Row(
                        children: [
                          OreumIcon(
                            _open ? 'chevron-down' : 'chevron-right',
                            size: 16,
                            color: k.fgMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            t('예약정보·메모 보기'),
                            style: OreumType.caption
                                .weight(FontWeight.w600)
                                .copyWith(color: k.fg),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_open)
                    for (final d in details) ...[
                      Text(
                        t(d.$1),
                        style: OreumType.caption.copyWith(color: k.fgSubtle),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          d.$2,
                          style: OreumType.caption.copyWith(color: k.fg),
                        ),
                      ),
                    ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: p.deleted
                ? [
                    OreumButton(
                      key: ValueKey('restore-${p.id}'),
                      variant: ButtonVariant.soft,
                      onPressed: widget.busy
                          ? null
                          : () => widget.onArchive(false),
                      child: Text(t('복원')),
                    ),
                    OreumButton(
                      key: ValueKey('purge-${p.id}'),
                      variant: ButtonVariant.ghost,
                      onPressed: widget.busy ? null : widget.onPurge,
                      child: Text(t('영구 삭제')),
                    ),
                  ]
                : [
                    if (p.file != null)
                      OreumButton(
                        icon: 'ticket',
                        onPressed: widget.onOpenFile,
                        child: Text(t('티켓 열기')),
                      ),
                    if (i.url.isNotEmpty)
                      Pressable(
                        onTap: () => openExternal(i.url),
                        borderRadius: BorderRadius.circular(12),
                        semanticLabel: '${t('예매처 확인')} ${t('새 창')}',
                        builder: (_, s) => Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: k.fill,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                t('예매처 확인'),
                                style: OreumType.caption
                                    .weight(FontWeight.w600)
                                    .copyWith(color: k.textPrimary),
                              ),
                              const SizedBox(width: 4),
                              OreumIcon(
                                'external-link',
                                size: 16,
                                color: k.textPrimary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    OreumButton(
                      variant: ButtonVariant.outline,
                      onPressed: widget.onEdit,
                      child: Text(t('수정')),
                    ),
                    OreumIconButton(
                      key: ValueKey('trash-${p.id}'),
                      icon: 'trash',
                      label: t('{name} 휴지통으로 이동', {'name': i.title}),
                      onPressed: widget.busy
                          ? null
                          : () => widget.onArchive(true),
                    ),
                  ],
          ),
        ],
      ),
    );
  }
}

/// TicketFile — the stored original: images inline, PDFs through the
/// platform (share sheet / download).
Future<void> showTicketFile(BuildContext context, TravelTicket ticket) =>
    showOreumModal<void>(
      context,
      title: ticket.title,
      size: ModalSize.lg,
      builder: (_) => _TicketFileView(ticket: ticket),
    );

class _TicketFileView extends ConsumerStatefulWidget {
  const _TicketFileView({required this.ticket});
  final TravelTicket ticket;

  @override
  ConsumerState<_TicketFileView> createState() => _TicketFileViewState();
}

class _TicketFileViewState extends ConsumerState<_TicketFileView> {
  late final Future<({Uint8List bytes, String mime})> _file = () async {
    try {
      final r = await ref.read(ticketsApiProvider).file(widget.ticket.id);
      return (
        bytes: r.bytes,
        mime: r.contentType ?? widget.ticket.file?.mime ?? '',
      );
    } catch (_) {
      throw StateError('파일을 불러오지 못했습니다. 다시 로그인하거나 잠시 후 시도해 주세요.');
    }
  }();

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final info = widget.ticket.file;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          info?.name ?? '',
          style: OreumType.caption.copyWith(color: k.fgMuted),
        ),
        const SizedBox(height: 16),
        FutureBuilder(
          future: _file,
          builder: (context, snap) {
            if (snap.hasError) {
              return Text(
                t(errorKey(snap.error!)),
                style: OreumType.label.copyWith(color: k.danger),
              );
            }
            final f = snap.data;
            if (f == null) return StatusLine(t('티켓을 여는 중…'));
            final image =
                (info?.isImage ?? false) || f.mime.startsWith('image/');
            final bytes = f.bytes;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (image)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * .6,
                    ),
                    child: Image.memory(
                      bytes,
                      fit: BoxFit.contain,
                      semanticLabel: t('보관한 티켓 원본'),
                    ),
                  )
                else
                  Text(
                    t('PDF를 내려받아 기기의 문서 뷰어에서 열어 주세요.'),
                    style: OreumType.caption.copyWith(color: k.fgMuted),
                  ),
                const SizedBox(height: 16),
                OreumButton(
                  block: true,
                  size: ButtonSize.lg,
                  icon: 'download',
                  onPressed: () => SharePlus.instance.share(
                    ShareParams(
                      files: [
                        XFile.fromData(
                          bytes,
                          mimeType: f.mime,
                          name: info?.name ?? 'ticket',
                        ),
                      ],
                      fileNameOverrides: [info?.name ?? 'ticket'],
                    ),
                  ),
                  child: Text(t('원본 내려받기')),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Text(
          t('탑승권이나 입장권의 유효 여부는 발급처 안내를 확인하세요.'),
          style: OreumType.caption.copyWith(color: k.fgMuted),
        ),
      ],
    );
  }
}
