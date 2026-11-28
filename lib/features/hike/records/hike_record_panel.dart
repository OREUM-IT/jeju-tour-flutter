/// 🎫 한라산 탐방예약 · 입산 QR · 공식 등정인증서 (client/features/hike/
/// HikeRecordPanel.tsx) and the 내 여행 section (SavedPage.tsx
/// HikeRecordsSection).
///
/// Reservations, QR and certificates are made on visithalla by the member
/// (no public API); the app opens the pages in the external browser and keeps
/// the result as the member's record.
/// - before: 선착순 예약 link + 「예약 완료로 표시」 (number and party optional);
/// - on the KST hike date: 「입산 QR 열기」 + the 「오늘만 신청 가능」 guide —
///   shown even when signed out or when the list failed;
/// - a received certificate (PDF / photo, ≤ 4 MB) is kept with the hike date.
/// 「예약 완료로 표시」 is hidden until this member's list arrived, so a stored
/// number is never overwritten with an empty one.
library;

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/intents.dart';
import '../../../auth/auth_providers.dart';
import '../../../i18n/i18n.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/buttons.dart';
import '../../../ui/containers.dart';
import '../../../ui/feedback.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/inputs.dart';
import '../widgets.dart';
import 'cert_opener.dart';
import 'cert_picker.dart';
import 'records_store.dart';

final _resvRe = RegExp(r'^[A-Za-z0-9_-]{4,40}$');

String _kb(int? n) => n == null || n == 0
    ? ''
    : '${grouped((n / 1024).round().clamp(1, 1 << 40))}KB';

/// A shown message — Korean key + vars, translated at draw time.
typedef _Msg = ({String key, Map<String, Object?>? vars});

/// HikeApiError's Korean key; anything else (FileSystemException,
/// PlatformException …) the generic key, so t() can translate it.
String _errText(Object e) => e is HikeApiError ? e.message : '요청을 처리하지 못했습니다.';

/// Network-back events (the web's `online`); tests replace it.
Stream<void> Function() hikeOnlineEvents = () => Connectivity()
    .onConnectivityChanged
    .where((r) => r.any((x) => x != ConnectivityResult.none))
    .map((_) {});

/// useHikeRecords — subscribes a screen to the records store: first load,
/// reload on resume / network back when failed, another member's or older
/// than 2 minutes.
mixin HikeRecordsWatch<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  AppLifecycleListener? _life;
  StreamSubscription<void>? _online;
  String? _seenUser;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: _again, onShow: _again);
    try {
      _online = hikeOnlineEvents().listen((_) => _again(), onError: (_) {});
    } catch (_) {
      // No connectivity plugin (tests, unsupported platform).
    }
  }

  void _again() {
    if (mounted) ref.read(hikeRecordsProvider).revisit();
  }

  /// Call from build: a sign-in while the screen is open loads the list.
  HikeRecordsView watchRecords() {
    final userId = ref.watch(
      authControllerProvider.select((a) => a.state.userId),
    );
    final store = ref.watch(hikeRecordsProvider);
    // Like the web effect: once per member change, not on every build.
    if (userId != _seenUser) {
      _seenUser = userId;
      if (userId != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) ref.read(hikeRecordsProvider).ensureLoaded();
        });
      }
    }
    return store.view(userId);
  }

  @override
  void dispose() {
    _life?.dispose();
    _online?.cancel();
    super.dispose();
  }
}

TextStyle _cap(OreumTokens k) => OreumType.caption.copyWith(color: k.fgMuted);
TextStyle _micro(OreumTokens k) => OreumType.micro.copyWith(color: k.fgMuted);

/// 한 번의 한라산 탐방(날짜 · 정상 예약 탐방로).
/// [showReserve]: the 선착순 예약 link when there is no record yet (plan card
/// yes, 내 여행 list no). A record left for the same date on the other trail
/// is shown when the plan's trail changed.
class HikeRecordPanel extends ConsumerStatefulWidget {
  const HikeRecordPanel({
    super.key,
    required this.trail,
    required this.date,
    this.showReserve = true,
  });
  final String trail;
  final String date;
  final bool showReserve;

  @override
  ConsumerState<HikeRecordPanel> createState() => _HikeRecordPanelState();
}

class _HikeRecordPanelState extends ConsumerState<HikeRecordPanel>
    with HikeRecordsWatch {
  bool _editing = false;
  String _err = '';

  Future<void> _delete(HikeRecord rec) async {
    final t = context.translator.fn;
    final ok = await hikeConfirm(
      context,
      t(
        rec.hasCert
            ? '이 탐방 기록과 올린 등정인증서를 지울까요? 탐방예약시스템의 예약·인증서는 그대로예요.'
            : '이 탐방 기록을 지울까요? 탐방예약시스템의 예약은 그대로예요.',
      ),
    );
    if (!ok || !mounted) return;
    setState(() => _err = '');
    try {
      await ref.read(hikeRecordsProvider).delete(rec.id, hasCert: rec.hasCert);
    } catch (e) {
      if (mounted) setState(() => _err = _errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final v = watchRecords();
    final records = v.records;
    HikeRecord? rec;
    for (final r in records) {
      if (r.id == recordId(widget.date, widget.trail)) rec = r;
    }
    if (rec == null) {
      for (final r in records) {
        if (r.hikeDate == widget.date) {
          rec = r;
          break;
        }
      }
    }
    final shownTrail = rec?.trail ?? widget.trail;
    final today = hikeToday();
    final isToday = widget.date == today;
    final past = widget.date.compareTo(today) < 0;
    final canCreate = v.signedIn && v.ready && rec == null;
    final date = widget.date.length >= 10
        ? widget.date.substring(5).replaceFirst('-', '/')
        : widget.date;
    final r = rec;

    final children = <Widget>[
      Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '🎫 ${t('탐방예약 · {trail} {date}', {'trail': t(shownTrail), 'date': date})}',
            style: OreumType.caption
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
          ),
          if (r != null) _Pill(t('예약 완료'), fg: k.success, bg: k.successWeak),
          if (r != null && r.trail != widget.trail)
            Text(
              t('일정의 탐방로({trail})와 달라요', {'trail': t(widget.trail)}),
              style: _micro(k),
            ),
          if (r == null &&
              widget.showReserve &&
              !past &&
              (!v.signedIn || v.ready || v.error.isNotEmpty))
            HikeLinkButton(
              t('{trail} 예약하기', {'trail': t(widget.trail)}),
              url: reserveUrl(widget.trail),
            ),
        ],
      ),
      if (!v.signedIn)
        HikeLinkedText(
          (_, link) => TextSpan(
            style: _cap(k),
            children: [
              TextSpan(
                text:
                    '${t('로그인하면 예약번호를 저장하고, 탐방 당일 입산 QR과 공식 등정인증서 신청을 바로 열 수 있어요.')} ',
              ),
              link(
                t('로그인'),
                () => ref.read(appIntentsProvider).openAccount(),
                color: k.primaryStrong,
              ),
            ],
          ),
        ),
      if (v.signedIn && v.loading && r == null)
        Semantics(
          liveRegion: true,
          child: Row(
            children: [
              const Spinner(),
              const SizedBox(width: 8),
              Flexible(child: Text(t('기록을 불러오는 중…'), style: _cap(k))),
            ],
          ),
        ),
      if (v.signedIn && !v.loading && v.error.isNotEmpty && r == null)
        _LoadError(error: v.error),
      if (canCreate)
        past
            ? HikeLinkedText(
                (_, link) => TextSpan(
                  style: _cap(k),
                  children: [
                    TextSpan(
                      text:
                          '${t('지난 탐방이에요. 다녀왔다면 기록해 두고 받은 등정인증서를 올릴 수 있어요.')} ',
                    ),
                    link(
                      t('기록하기'),
                      () => setState(() => _editing = true),
                      color: k.primaryStrong,
                    ),
                  ],
                ),
              )
            : Text(
                t('탐방예약시스템에서 예약을 마쳤다면 표시해 두세요. 당일에 입산 QR과 등정인증서 안내가 여기에 떠요.'),
                style: _cap(k),
              ),
      if (canCreate && (!past || _editing))
        _ReservationForm(
          trail: widget.trail,
          date: widget.date,
          onDone: () => setState(() => _editing = false),
        ),
      if (r != null)
        Wrap(
          spacing: 12,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${r.reservationNo.isNotEmpty ? t('예약번호 {no}', {'no': r.reservationNo}) : t('예약번호 미입력')}'
              '${r.party != null && r.party! > 0 ? ' · ${t('{n}명', {'n': r.party})}' : ''}',
              style: _cap(k),
            ),
            HikeLink(
              t(_editing ? '닫기' : '수정'),
              onTap: () => setState(() => _editing = !_editing),
            ),
            HikeLink(t('기록 삭제'), color: k.fgMuted, onTap: () => _delete(r)),
            if (!isToday && !past)
              HikeLink(
                t('예약조회·취소'),
                external: true,
                onTap: () => hikeOpenUrl(qrUrl),
              ),
          ],
        ),
      if (_err.isNotEmpty)
        Text(t(_err), style: OreumType.micro.copyWith(color: k.danger)),
      if (r != null && _editing)
        _ReservationForm(
          trail: r.trail,
          date: widget.date,
          rec: r,
          onDone: () => setState(() => _editing = false),
        ),
      if (isToday)
        KeyedSubtree(
          key: const ValueKey('qr-link'),
          child: HikeLinkButton(
            t('입산 QR 열기 (탐방예약시스템 예약조회)'),
            url: qrUrl,
            dark: true,
            big: true,
            icon: const OreumIcon('calendar', size: 20, color: Colors.white),
          ),
        ),
      if (isToday && !(r?.hasCert ?? false)) _CertGuide(rec: r),
      if (r != null && (isToday || past))
        _CertRecord(key: ValueKey('cert-${r.id}'), rec: r),
    ];

    return Container(
      key: const ValueKey('hike-record'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: k.fillWeak,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {required this.fg, required this.bg});
  final String text;
  final Color fg, bg;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: OreumType.micro.weight(FontWeight.w600).copyWith(color: fg),
    ),
  );
}

class _LoadError extends ConsumerWidget {
  const _LoadError({required this.error});
  final String error;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.tokens;
    return Semantics(
      liveRegion: true,
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '${context.t('탐방 기록을 불러오지 못했어요.')} ${context.t(error)}',
            style: OreumType.caption.copyWith(color: k.danger),
          ),
          OreumButton(
            size: ButtonSize.sm,
            variant: ButtonVariant.outline,
            onPressed: () => ref.read(hikeRecordsProvider).reload(),
            child: Text(context.t('다시 시도')),
          ),
        ],
      ),
    );
  }
}

/// 예약번호 · 인원 입력 — create (no [rec]): 「예약 완료로 표시」.
class _ReservationForm extends ConsumerStatefulWidget {
  const _ReservationForm({
    required this.trail,
    required this.date,
    required this.onDone,
    this.rec,
  });
  final String trail;
  final String date;
  final HikeRecord? rec;
  final VoidCallback onDone;

  @override
  ConsumerState<_ReservationForm> createState() => _ReservationFormState();
}

class _ReservationFormState extends ConsumerState<_ReservationForm> {
  late final _no = TextEditingController(text: widget.rec?.reservationNo ?? '');
  late String _party = widget.rec?.party != null && widget.rec!.party! > 0
      ? '${widget.rec!.party}'
      : '';
  bool _busy = false;
  String _err = '';

  bool get _bad =>
      _no.text.trim().isNotEmpty && !_resvRe.hasMatch(_no.text.trim());

  @override
  void dispose() {
    _no.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_bad || _busy) return;
    setState(() {
      _busy = true;
      _err = '';
    });
    try {
      await ref
          .read(hikeRecordsProvider)
          .save(
            widget.date,
            widget.trail,
            _no.text,
            _party.isEmpty ? null : int.parse(_party),
            create: widget.rec == null,
          );
      if (mounted) widget.onDone();
    } catch (e) {
      if (mounted) setState(() => _err = _errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final no = OreumInput(
      label: t('예약번호 (선택)'),
      controller: _no,
      hint: 'R_2610…',
      maxLength: 40,
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _save(),
    );
    final party = OreumSelect<String>(
      label: t('인원 (선택)'),
      value: _party,
      options: [
        const SelectOption('', '-'),
        for (var i = 1; i <= 10; i++) SelectOption('$i', t('{n}명', {'n': i})),
      ],
      onChanged: (v) => setState(() => _party = v),
    );
    final button = OreumButton(
      onPressed: _busy || _bad ? null : _save,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_busy) ...[
            const Spinner(color: Colors.white),
            const SizedBox(width: 6),
          ],
          Text(t(widget.rec != null ? '저장' : '예약 완료로 표시')),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // sm:grid-cols-[1fr_7rem_auto] — by the panel's own width.
          if (context.screen.sm && box.maxWidth >= 460)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: no),
                const SizedBox(width: 8),
                SizedBox(width: 120, child: party),
                const SizedBox(width: 8),
                button,
              ],
            )
          else ...[
            no,
            const SizedBox(height: 8),
            party,
            const SizedBox(height: 8),
            button,
          ],
          if (_bad)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                t('예약번호는 영문·숫자·_ 로 4~40자예요. 예약조회 화면의 번호를 그대로 적어 주세요.'),
                style: OreumType.micro.copyWith(color: k.danger),
              ),
            ),
          if (_err.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                t(_err),
                style: OreumType.micro.copyWith(color: k.danger),
              ),
            ),
        ],
      ),
    );
  }
}

/// 탐방 당일 — 공식 등정인증서 신청 안내 (탐방예약시스템 공지 2026-11-02).
class _CertGuide extends StatefulWidget {
  const _CertGuide({this.rec});
  final HikeRecord? rec;
  @override
  State<_CertGuide> createState() => _CertGuideState();
}

class _CertGuideState extends State<_CertGuide> {
  bool _copied = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copy(String no) async {
    try {
      await Clipboard.setData(ClipboardData(text: no));
      if (!mounted) return;
      setState(() => _copied = true);
      _timer?.cancel();
      _timer = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) setState(() => _copied = false);
      });
    } catch (_) {
      // 복사 불가.
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final no = widget.rec?.reservationNo ?? '';
    Widget li(String s) => Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('• ', style: _cap(k)),
          Expanded(child: Text(t(s), style: _cap(k))),
        ],
      ),
    );
    return Container(
      key: const ValueKey('cert-guide'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: k.warningWeak,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: k.warning.withValues(alpha: .3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '🏅 ${t('공식 등정인증서 — 오늘만 신청할 수 있어요')}',
            style: OreumType.caption
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
          ),
          const SizedBox(height: 4),
          li('정상(백록담)에서 오늘 찍은 본인 사진과 예약번호로 신청해요. 올린 사진은 바꿀 수 없어요.'),
          li('인증이 끝나면 발급 수수료를 결제해요.'),
          li(
            '탐방로 입구 무인단말기 출력과 휴대폰 PDF 다운로드 중 하나만 받을 수 있어요. 사진이 들어간 인증서는 다운로드로만 받아요.',
          ),
          li('동반자는 신청 화면의 동반객 목록에서 각자 사진을 올려 따로 신청해요.'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (no.isNotEmpty)
                OreumButton(
                  size: ButtonSize.sm,
                  variant: ButtonVariant.outline,
                  onPressed: () => _copy(no),
                  child: Text(t(_copied ? '복사했어요' : '예약번호 복사')),
                ),
              HikeLinkButton(t('인증서 신청하기'), url: certUrl),
              HikeLinkButton(t('인증서 다운로드 (예약조회)'), url: qrUrl, primary: false),
            ],
          ),
          const SizedBox(height: 8),
          HikeLinkedText(
            (_, link) => TextSpan(
              style: _micro(k),
              children: [
                TextSpan(text: '${t('신청·다운로드는 한라산탐방예약시스템에서 해요.')} '),
                link(
                  t('발급 안내 공지'),
                  () => hikeOpenUrl(certNoticeUrl),
                  color: k.primaryStrong,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 인증서 번호 입력칸.
class _CertNoInput extends StatelessWidget {
  const _CertNoInput({required this.controller, this.focusNode});
  final TextEditingController controller;
  final FocusNode? focusNode;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 160,
    child: OreumInput(
      label: context.t('인증서 번호 (선택)'),
      controller: controller,
      focusNode: focusNode,
      hint: 'No.',
      maxLength: 30,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp('[0-9A-Za-z-]')),
        LengthLimitingTextInputFormatter(30),
      ],
    ),
  );
}

/// 받은 공식 등정인증서 기록.
class _CertRecord extends ConsumerStatefulWidget {
  const _CertRecord({super.key, required this.rec});
  final HikeRecord rec;
  @override
  ConsumerState<_CertRecord> createState() => _CertRecordState();
}

class _CertRecordState extends ConsumerState<_CertRecord> {
  final _certNo = TextEditingController();
  final _noFocus = FocusNode();
  bool _editNo = false;
  bool _busy = false;
  _Msg? _msg;
  _Msg? _note;
  String _err = '';

  HikeRecord get rec => widget.rec;

  @override
  void initState() {
    super.initState();
    _certNo.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _certNo.dispose();
    _noFocus.dispose();
    super.dispose();
  }

  Future<void> _run(Future<_Msg?> Function() job) async {
    setState(() {
      _busy = true;
      _err = '';
      _msg = null;
      _note = null;
    });
    try {
      final m = await job();
      if (mounted && m != null) setState(() => _msg = m);
    } catch (e) {
      if (mounted) setState(() => _err = _errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick() async {
    if (_busy) return;
    final f = await pickCertificateFile();
    if (f == null || !mounted) return;
    await _run(() async {
      // Blocked on the device before reading or sending the file.
      if (f.size > certMaxBytes) throw const HikeApiError(certTooLarge);
      final bytes = await f.read();
      final up = await ref
          .read(hikeRecordsProvider)
          .upload(rec.id, bytes, _certNo.text);
      final r = up.record, hints = up.hints;
      if (hints.dateMatched == false) {
        _note = (
          key: '파일에서 탐방일({date}) 날짜를 찾지 못했어요. 이 탐방에서 받은 인증서인지 확인해 주세요.',
          vars: {'date': rec.hikeDate},
        );
      }
      if (r.certNo.isNotEmpty) {
        _certNo.clear();
        return (key: '인증서를 기록했어요 · No. {no}', vars: {'no': r.certNo});
      }
      if (hints.certNo != null) {
        _certNo.text = hints.certNo!;
        _noFocus.requestFocus();
        return (
          key:
              '인증서를 기록했어요. PDF에서 읽은 번호(No. {no})를 아래 칸에 넣어 두었어요 — 맞으면 「번호 저장」을 눌러 주세요.',
          vars: {'no': hints.certNo},
        );
      }
      _certNo.clear();
      return (
        key: '인증서를 기록했어요. 인증서 번호를 읽지 못했어요 — 아래에 적어 두면 함께 남아요.',
        vars: null,
      );
    });
  }

  void _saveNo() {
    if (_certNo.text.isEmpty && !_editNo) return;
    _run(() async {
      final r = await ref
          .read(hikeRecordsProvider)
          .setCertificateNo(rec.id, _certNo.text);
      _certNo.clear();
      _editNo = false;
      return (
        key: r.certNo.isNotEmpty ? '인증서 번호를 저장했어요.' : '인증서 번호를 지웠어요.',
        vars: null,
      );
    });
  }

  Future<void> _remove() async {
    final ok = await hikeConfirm(
      context,
      context.t('인증서 기록을 지울까요? 탐방예약시스템의 인증서는 그대로예요.'),
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await ref.read(hikeRecordsProvider).removeCertificate(rec.id);
      _editNo = false;
      _certNo.clear();
      return (key: '인증서 기록을 지웠어요.', vars: null);
    });
  }

  /// The viewer (a new tab on the web) is opened synchronously in the tap,
  /// before the fetch, and closed again if the fetch fails.
  Future<void> _open() async {
    final viewer = openCertificateViewer();
    try {
      final f = await ref.read(hikeRecordsProvider).fetchCertificate(rec.id);
      await viewer.show(f.bytes, f.mime, 'hike-cert-${rec.id}');
    } catch (e) {
      viewer.close();
      if (mounted) setState(() => _err = _errText(e));
    }
  }

  Widget _busyLabel(String label, {Color? color}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (_busy) ...[Spinner(color: color), const SizedBox(width: 6)],
      Text(label),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final box = rec.hasCert
        ? Container(
            key: const ValueKey('cert-record'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: k.successWeak,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '🏅 ${t('공식 등정인증서')}',
                  style: OreumType.caption
                      .weight(FontWeight.w700)
                      .copyWith(color: k.fg),
                ),
                Text(
                  '${rec.certNo.isNotEmpty ? 'No. ${rec.certNo} · ' : ''}${rec.certDate ?? ''} · ${_kb(rec.certSize)}',
                  style: _cap(k),
                ),
                if (rec.certNo.isNotEmpty && !_editNo)
                  HikeLink(
                    t('번호 고치기'),
                    onTap: () => setState(() {
                      _certNo.text = rec.certNo;
                      _editNo = true;
                      _msg = null;
                      _note = null;
                      _noFocus.requestFocus();
                    }),
                  ),
                OreumButton(
                  size: ButtonSize.sm,
                  variant: ButtonVariant.outline,
                  onPressed: _open,
                  child: Text(t('보기')),
                ),
                OreumButton(
                  size: ButtonSize.sm,
                  variant: ButtonVariant.outline,
                  onPressed: _busy ? null : _remove,
                  child: Text(t('지우기')),
                ),
                if (rec.certNo.isEmpty || _editNo)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      _CertNoInput(controller: _certNo, focusNode: _noFocus),
                      OreumButton(
                        size: ButtonSize.sm,
                        onPressed: _busy || (_certNo.text.isEmpty && !_editNo)
                            ? null
                            : _saveNo,
                        child: _busyLabel(t('번호 저장'), color: Colors.white),
                      ),
                      if (_editNo)
                        OreumButton(
                          size: ButtonSize.sm,
                          variant: ButtonVariant.ghost,
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                  _editNo = false;
                                  _certNo.clear();
                                }),
                          child: Text(t('취소')),
                        ),
                    ],
                  ),
              ],
            ),
          )
        : Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: k.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: k.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('받은 등정인증서 기록하기'),
                  style: OreumType.caption
                      .weight(FontWeight.w600)
                      .copyWith(color: k.fg),
                ),
                const SizedBox(height: 2),
                Text(
                  t(
                    '탐방예약시스템에서 받은 PDF(또는 인증서 사진)를 올리면 내 기록과 챌린지에 남아요. 4MB 이하 · 본인만 볼 수 있어요.',
                  ),
                  style: _micro(k),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    _CertNoInput(controller: _certNo, focusNode: _noFocus),
                    OreumButton(
                      icon: _busy ? null : 'plus',
                      onPressed: _busy ? null : _pick,
                      child: _busyLabel(t('인증서 파일 올리기'), color: Colors.white),
                    ),
                  ],
                ),
              ],
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        box,
        Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_msg != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '✓ ${t(_msg!.key, _msg!.vars)}',
                    style: OreumType.micro.copyWith(color: k.fg),
                  ),
                ),
              if (_note != null)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: k.warningWeak,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    t(_note!.key, _note!.vars),
                    style: OreumType.micro.copyWith(color: k.warning),
                  ),
                ),
            ],
          ),
        ),
        if (_err.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              t(_err),
              style: OreumType.micro.copyWith(color: k.danger),
            ),
          ),
      ],
    );
  }
}

/// 내 여행 › 한라산 탐방 기록 (SavedPage.tsx HikeRecordsSection).
class HikeRecordsSection extends ConsumerStatefulWidget {
  const HikeRecordsSection({super.key});
  @override
  ConsumerState<HikeRecordsSection> createState() => _HikeRecordsSectionState();
}

class _HikeRecordsSectionState extends ConsumerState<HikeRecordsSection>
    with HikeRecordsWatch {
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final v = watchRecords();
    return Section(
      title: t('한라산 탐방 기록'),
      meta: v.ready ? t('{n}개', {'n': v.records.length}) : null,
      desc: t(
        '탐방예약시스템에서 한 예약과 받은 공식 등정인증서를 남겨요. 탐방 당일에는 입산 QR과 인증서 신청을 여기서 바로 열 수 있어요.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (v.loading)
            Row(
              children: [
                const Spinner(),
                const SizedBox(width: 8),
                Text(
                  t('기록을 불러오는 중…'),
                  style: OreumType.caption.copyWith(color: k.fgSubtle),
                ),
              ],
            ),
          if (!v.loading && v.error.isNotEmpty) _LoadError(error: v.error),
          if (v.ready && v.records.isEmpty)
            EmptyState(
              title: t('아직 탐방 기록이 없어요'),
              desc: t('등반 플래너 일정의 한라산 카드에서 「예약 완료로 표시」를 누르면 여기에 모여요.'),
              action: HikeLink(
                t('탐방예약 현황 보기'),
                external: true,
                onTap: () => hikeOpenUrl(statusUrl),
              ),
            ),
          for (final r in v.records) ...[
            const SizedBox(height: 12),
            HikeRecordPanel(
              key: ValueKey(r.id),
              trail: r.trail,
              date: r.hikeDate,
              showReserve: false,
            ),
          ],
        ],
      ),
    );
  }
}
