/// 티켓 추가 · 수정 (client/features/tickets/TicketEditor.tsx) — a modal that
/// asks before throwing away unsaved input.
library;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/kst.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/modal.dart';
import '../../ui/pressable.dart';
import '../account/form_kit.dart';
import 'ticket_flight.dart';
import 'ticket_model.dart';
import 'tickets_api.dart';

/// A picked file: name, size and a lazy byte read.
typedef PickedTicketFile = ({
  String name,
  int size,
  Future<Uint8List> Function() read,
});

/// Opens the platform file picker (JPG/PNG/WebP/PDF). Tests override it.
final ticketFilePickerProvider = Provider<Future<PickedTicketFile?> Function()>(
  (ref) => () async {
    final f = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
    );
    if (f == null) return null;
    final size = await f.length() ?? (await f.readAsBytes()).length;
    return (name: f.name, size: size, read: f.readAsBytes);
  },
);

/// Saves the ticket: (parsed input, file) where file is [keepFile], null
/// (remove) or a [TicketAttachment]. Throws on failure (message shown).
typedef TicketSave = Future<void> Function(TicketInput data, Object? file);

/// Shows the editor for [initial] (a new [TicketInput] or a [TravelTicket]).
Future<void> showTicketEditor(
  BuildContext context, {
  required Object initial,
  required List<TicketTrip> trips,
  required TicketSave onSave,
}) => showOreumModal<void>(
  context,
  title: context.t(initial is TravelTicket ? '티켓 수정' : '티켓 추가'),
  size: ModalSize.lg,
  barrierDismissible: false,
  builder: (_) => TicketEditor(initial: initial, trips: trips, onSave: onSave),
);

class TicketEditor extends ConsumerStatefulWidget {
  const TicketEditor({
    super.key,
    required this.initial,
    required this.trips,
    required this.onSave,
  });

  /// [TicketInput] (new) or [TravelTicket] (edit).
  final Object initial;
  final List<TicketTrip> trips;
  final TicketSave onSave;

  @override
  ConsumerState<TicketEditor> createState() => _TicketEditorState();
}

class _TicketEditorState extends ConsumerState<TicketEditor> {
  late TicketInput _value = widget.initial is TravelTicket
      ? (widget.initial as TravelTicket).input
      : widget.initial as TicketInput;
  late final TicketFileInfo? _oldFile = widget.initial is TravelTicket
      ? (widget.initial as TravelTicket).file
      : null;

  /// [keepFile] · null (remove) · [TicketAttachment].
  Object? _file = keepFile;
  bool _fileBusy = false, _busy = false, _dirty = false, _closing = false;
  bool _details = false;
  String _error = '';
  final _c = <String, TextEditingController>{};

  TextEditingController _ctl(String key, String value) =>
      _c.putIfAbsent(key, () => TextEditingController(text: value));

  @override
  void initState() {
    super.initState();
    _details =
        _value.reference.isNotEmpty ||
        _value.seat.isNotEmpty ||
        _value.note.isNotEmpty;
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _patch(TicketInput next) => setState(() {
    _value = next;
    _dirty = true;
  });

  /// close() — confirm when something was typed.
  Future<void> _close() async {
    if (_busy || _fileBusy) return;
    if (_dirty &&
        !await confirmAction(context, context.t('입력 중인 내용을 저장하지 않고 닫을까요?'))) {
      return;
    }
    if (!mounted) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  Future<void> _pick() async {
    setState(() => _error = '');
    final picked = await ref.read(ticketFilePickerProvider)();
    if (picked == null || !mounted) return;
    if (picked.size > maxTicketFile) {
      setState(() => _error = 'JPG·PNG·WebP 또는 PDF 파일을 2MB 이하로 선택해 주세요.');
      return;
    }
    setState(() => _fileBusy = true);
    try {
      final bytes = await picked.read();
      final att = readTicketFile(picked.name, bytes);
      if (!mounted) return;
      setState(() {
        _file = att;
        _dirty = true;
      });
    } on TicketError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = '파일을 읽지 못했습니다. 다시 선택해 주세요.');
    } finally {
      if (mounted) setState(() => _fileBusy = false);
    }
  }

  Future<void> _submit() async {
    if (_busy || _fileBusy) return;
    setState(() {
      _error = '';
      _busy = true;
    });
    try {
      await widget.onSave(parseTicket(_value), _file);
      if (mounted) {
        _closing = true;
        Navigator.of(context).pop();
      }
    } on TicketError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = '저장하지 못했습니다.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _text(
    String key,
    String label,
    String value,
    int max,
    TicketInput Function(String v) set, {
    String? hint,
    TextInputType? type,
    int maxLines = 1,
  }) => FieldBlock(
    small: true,
    weight: FontWeight.w500,
    label: context.t(label),
    child: OreumField(
      controller: _ctl(key, value),
      enabled: !_busy && !_fileBusy,
      maxLength: max,
      hint: hint,
      keyboardType: type,
      minLines: maxLines > 1 ? 4 : null,
      maxLines: maxLines,
      onChanged: (v) => _patch(set(v)),
    ),
  );

  Widget _dateField(
    String key,
    String label,
    String value,
    TicketInput Function(String v) set, {
    bool time = false,
  }) {
    final c = _ctl(key, value);
    if (c.text != value) c.text = value;
    final k = context.tokens;
    return FieldBlock(
      small: true,
      weight: FontWeight.w500,
      label: context.t(label),
      child: Stack(
        alignment: Alignment.centerRight,
        children: [
          OreumField(
            controller: c,
            enabled: !_busy && !_fileBusy,
            maxLength: time ? 5 : 10,
            hint: time ? '--:--' : 'YYYY-MM-DD',
            keyboardType: TextInputType.datetime,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9:-]')),
            ],
            onChanged: (v) => _patch(set(v)),
          ),
          Pressable(
            onTap: _busy
                ? null
                : () async {
                    if (time) {
                      final m = Kst.minutesOf(value) ?? 9 * 60;
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
                      );
                      if (picked != null) {
                        _patch(set(Kst.hhmm(picked.hour * 60 + picked.minute)));
                      }
                    } else {
                      final now =
                          Kst.parseDate(value) ?? Kst.parseDate(Kst.today())!;
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: now,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        _patch(
                          set(
                            Kst.isoDate(
                              DateTime.utc(
                                picked.year,
                                picked.month,
                                picked.day,
                              ),
                            ),
                          ),
                        );
                      }
                    }
                  },
            borderRadius: BorderRadius.circular(20),
            semanticLabel: context.t(label),
            builder: (_, s) => Padding(
              padding: const EdgeInsets.all(10),
              child: OreumIcon(
                time ? 'clock' : 'calendar',
                size: 18,
                color: k.fgSubtle,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final v = _value;
    final today = Kst.today();
    final selected = v.tripKind != null && v.tripId != null
        ? '${v.tripKind}:${v.tripId}'
        : '';
    final orphan =
        selected.isNotEmpty && !widget.trips.any((p) => p.value == selected);
    final initialTripName = widget.initial is TravelTicket
        ? (widget.initial as TravelTicket).tripName
        : '';
    final disabled = _busy || _fileBusy;
    final peopleCtl = _ctl('people', '${v.people}');
    final fileName = _file is TicketAttachment
        ? (_file as TicketAttachment).name
        : identical(_file, keepFile)
        ? _oldFile?.name
        : null;
    final fields = <Widget>[
      Text(
        t('예매한 티켓이나 예약 확인서를 보관하세요. 등록한 상태는 직접 관리하며 예매처와 자동 동기화되지 않아요.'),
        style: OreumType.caption.copyWith(color: k.fgMuted),
      ),
      FieldBlock(
        small: true,
        label: '${t('티켓 이름')} *',
        child: OreumField(
          key: const ValueKey('ticket-title'),
          semanticLabel: t('티켓 이름'),
          controller: _ctl('title', v.title),
          enabled: !disabled,
          maxLength: 100,
          hint: t('예: 김포 → 제주 항공권, 제주난타'),
          onChanged: (s) => _patch(_value.copyWith(title: s)),
        ),
      ),
      TwoColumns(
        children: [
          FieldBlock(
            small: true,
            weight: FontWeight.w400,
            label: t('티켓 종류'),
            child: OreumSelect<String>(
              value: v.kind,
              options: [
                for (final e in ticketKinds.entries)
                  SelectOption(e.key, t(e.value)),
              ],
              onChanged: disabled
                  ? null
                  : (s) => _patch(_value.copyWith(kind: s)),
            ),
          ),
          FieldBlock(
            small: true,
            weight: FontWeight.w400,
            label: t('예매 상태'),
            child: OreumSelect<String>(
              value: v.status,
              options: [
                for (final e in ticketStatuses.entries)
                  SelectOption(e.key, t(e.value)),
              ],
              onChanged: disabled
                  ? null
                  : (s) => _patch(_value.copyWith(status: s)),
            ),
          ),
        ],
      ),
      FieldBlock(
        small: true,
        weight: FontWeight.w400,
        label: t('연결할 여행'),
        child: OreumSelect<String>(
          value: selected,
          options: [
            SelectOption('', t('여행 연결 안 함')),
            if (orphan)
              SelectOption(
                selected,
                '${initialTripName.isNotEmpty ? initialTripName : t('이전 여행')} · ${t('삭제된 일정')}',
              ),
            for (final p in widget.trips) SelectOption(p.value, p.name),
          ],
          onChanged: disabled
              ? null
              : (s) {
                  TicketTrip? trip;
                  for (final p in widget.trips) {
                    if (p.value == s) trip = p;
                  }
                  _patch(
                    _value.copyWith(
                      tripKind: trip?.kind,
                      tripId: trip?.id,
                      date: _value.date.isEmpty && (trip?.date ?? '').isNotEmpty
                          ? trip!.date
                          : null,
                    ),
                  );
                },
        ),
      ),
      TwoColumns(
        children: [
          _dateField('date', '이용일', v.date, (s) => _value.copyWith(date: s)),
          _dateField(
            'time',
            '이용 시각',
            v.time,
            (s) => _value.copyWith(time: s),
            time: true,
          ),
        ],
      ),
      TwoColumns(
        children: [
          _dateField(
            'endDate',
            '유효 종료일 (선택)',
            v.endDate,
            (s) => _value.copyWith(endDate: s),
          ),
          FieldBlock(
            small: true,
            weight: FontWeight.w400,
            label: t('인원'),
            child: OreumField(
              controller: peopleCtl,
              enabled: !disabled,
              maxLength: 2,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (s) =>
                  _patch(_value.copyWith(people: int.tryParse(s) ?? 0)),
            ),
          ),
        ],
      ),
      Text(
        t('이용일은 제주 현지 날짜 기준이에요. 날짜가 없는 티켓도 보관할 수 있어요.'),
        style: OreumType.micro.copyWith(color: k.fgSubtle),
      ),
      if (v.kind == 'flight')
        TicketFlightLink(
          value: v,
          today: today,
          onChanged: (next) {
            _patch(next);
            // Filled fields show in their inputs.
            for (final e in {
              'title': next.title,
              'location': next.location,
              'seat': next.seat,
              'time': next.time,
            }.entries) {
              final c = _c[e.key];
              if (c != null && c.text != e.value) c.text = e.value;
            }
          },
        ),
      Container(
        decoration: BoxDecoration(
          color: k.fillWeak,
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Pressable(
              onTap: () => setState(() => _details = !_details),
              borderRadius: BorderRadius.circular(8),
              builder: (_, s) => ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  children: [
                    OreumIcon(
                      _details ? 'chevron-down' : 'chevron-right',
                      size: 16,
                      color: k.fgMuted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        t('예약번호·좌석·예매처·메모'),
                        style: OreumType.label
                            .weight(FontWeight.w600)
                            .copyWith(color: k.fg),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_details)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _text(
                      'reference',
                      '예약번호',
                      v.reference,
                      120,
                      (s) => _value.copyWith(reference: s),
                    ),
                    const SizedBox(height: 12),
                    _text(
                      'seat',
                      '좌석·항공편·선박명',
                      v.seat,
                      100,
                      (s) => _value.copyWith(seat: s),
                    ),
                    const SizedBox(height: 12),
                    _text(
                      'location',
                      '이용 장소·출발항',
                      v.location,
                      200,
                      (s) => _value.copyWith(location: s),
                    ),
                    const SizedBox(height: 12),
                    _text(
                      'provider',
                      '예매처',
                      v.provider,
                      100,
                      (s) => _value.copyWith(provider: s),
                    ),
                    const SizedBox(height: 12),
                    _text(
                      'url',
                      '예매 확인 링크',
                      v.url,
                      2000,
                      (s) => _value.copyWith(url: s),
                      type: TextInputType.url,
                    ),
                    const SizedBox(height: 12),
                    _text(
                      'note',
                      '메모',
                      v.note,
                      2000,
                      (s) => _value.copyWith(note: s),
                      hint: t('탑승 마감, 준비물, 패스 사용 시작 시각 등'),
                      maxLines: 8,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: k.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('티켓 이미지·PDF'),
              style: OreumType.caption
                  .weight(FontWeight.w600)
                  .copyWith(color: k.fg),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OreumButton(
                key: const ValueKey('ticket-file'),
                variant: ButtonVariant.secondary,
                size: ButtonSize.sm,
                icon: 'plus',
                onPressed: disabled ? null : _pick,
                child: Text(t('티켓 이미지·PDF')),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t('파일 1개 · 최대 2MB · 내 계정에서만 열 수 있어요. 선명한 원본 QR·바코드를 첨부하세요.'),
              style: OreumType.micro.copyWith(color: k.fgMuted),
            ),
            if (fileName != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      fileName,
                      style: OreumType.caption.copyWith(color: k.fg),
                    ),
                  ),
                  OreumButton(
                    size: ButtonSize.sm,
                    variant: ButtonVariant.ghost,
                    onPressed: () => setState(() {
                      _file = null;
                      _dirty = true;
                    }),
                    child: Text(t('첨부 제거')),
                  ),
                ],
              ),
            ],
            if (_file == null && _oldFile != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  t('저장하면 기존 첨부 파일이 제거됩니다.'),
                  style: OreumType.caption.copyWith(color: k.fgMuted),
                ),
              ),
          ],
        ),
      ),
      if (_error.isNotEmpty)
        Semantics(
          liveRegion: true,
          child: Text(
            t(_error),
            style: OreumType.caption.copyWith(color: k.danger),
          ),
        ),
      Container(
        padding: const EdgeInsets.only(top: 12),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: k.line)),
        ),
        child: Row(
          children: [
            OreumButton(
              variant: ButtonVariant.outline,
              onPressed: disabled ? null : _close,
              child: Text(t('취소')),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OreumButton(
                key: const ValueKey('ticket-save'),
                block: true,
                onPressed: disabled ? null : _submit,
                child: Text(
                  t(
                    _busy
                        ? '저장 중…'
                        : _fileBusy
                        ? '파일을 읽는 중…'
                        : '티켓 저장',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ];
    return PopScope(
      canPop: _closing || (!_dirty && !_busy && !_fileBusy),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < fields.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            fields[i],
          ],
        ],
      ),
    );
  }
}
