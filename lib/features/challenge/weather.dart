/// ⛈️ 기상 악화 증빙 (challenge/Weather.tsx) — 진행 중 도전에 붙이는 모달
/// (WeatherEvidenceModal) · 출발 인증 없이 내는 안전 하산 인증 화면
/// (WeatherClaimPage) · 증빙 링크 (WeatherClaimLink).
///
/// Both posts go out without the member token, by this device's owner cookie
/// alone (client/lib/record-access.ts postAsBrowser): a login that expired on
/// the trail, or an auth server that is down, must not block the evidence.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/modal.dart';
import '../../ui/pressable.dart';
import '../../ui/wx_credit_widget.dart';
import 'api.dart';
import 'ch_ui.dart';
import 'checkin.dart';
import 'models.dart';
import 'nickname.dart';
import 'peaks.dart';
import 'record_access.dart';

WeatherEntry? lastWeather(ChSession? s) {
  final w = s?.weather;
  return w == null || w.isEmpty ? null : w.last;
}

/// 날씨 출처 for a weather entry.
Widget entryCredit(
  BuildContext context,
  WeatherEntry w, {
  WxCreditVariant variant = WxCreditVariant.caption,
  bool brief = false,
}) => WxCredit(
  spec: specFromEntry(w.raw),
  variant: variant,
  brief: brief,
  note: w.observed?.simulated == true ? context.t('관측값은 시험용 가상값') : null,
);

/// Opens the 날씨 증빙 modal for [session].
Future<void> showWeatherEvidence(
  BuildContext context, {
  required ChSession session,
  required List<String> reasons,
  required VoidCallback onDone,
}) => showOreumModal<void>(
  context,
  title: context.t('날씨 증빙'),
  size: ModalSize.lg,
  builder: (_) => WeatherEvidenceBody(
    session: session,
    reasons: reasons,
    demo: session.demo,
    onDone: onDone,
  ),
);

class WeatherEvidenceBody extends ConsumerStatefulWidget {
  const WeatherEvidenceBody({
    super.key,
    required this.session,
    required this.reasons,
    required this.demo,
    required this.onDone,
  });
  final ChSession session;
  final List<String> reasons;
  final bool demo;
  final VoidCallback onDone;
  @override
  ConsumerState<WeatherEvidenceBody> createState() => _WeatherEvidenceState();
}

class _WeatherEvidenceState extends ConsumerState<WeatherEvidenceBody> {
  final ck = CheckinController();
  final note = TextEditingController();
  String reason = '강풍';
  bool abort = false, demoStorm = true, busy = false, agreed = false;
  String? err;
  ChSession? res;

  @override
  void dispose() {
    ck.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (ck.photo == null) {
      setState(() => err = '증빙 사진(통제 안내문·현장 기상 상황)을 첨부하세요.');
      return;
    }
    if (!agreed) {
      setState(() => err = '전송 동의를 확인해 주세요.');
      return;
    }
    setState(() {
      busy = true;
      err = null;
    });
    try {
      final p = ck.pos;
      // 도전을 시작한 이 기기로 낸다 (postAsBrowser — 로그인 토큰 없이).
      final s = await ref
          .read(apiClientProvider)
          .post('/challenge/sessions/${widget.session.id}/weather', {
            'reason': reason,
            'note': note.text,
            'abort': abort,
            'photo': ck.photo!.dataUrl,
            'lat': p?.lat,
            'lon': p?.lon,
            'accuracy': p?.accuracy,
            'altitude': p?.altitude,
            if (widget.demo && demoStorm) 'demoWeather': 'storm',
          }, auth: ApiAuth.none);
      final session = ChSession.of(s);
      if (!mounted) return;
      setState(() => res = session);
      widget.onDone();
    } on ApiException catch (e) {
      if (mounted) setState(() => err = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final tr = context.translator;
    final course = widget.session.course;
    final sm = MediaQuery.sizeOf(context).width >= 640;
    final reasonSel = OreumSelect<String>(
      label: context.t('사유'),
      value: reason,
      options: [for (final r in widget.reasons) SelectOption(r, context.t(r))],
      onChanged: (v) => setState(() => reason = v),
    );
    final noteField = OreumInput(
      label: context.t('상황 메모 (선택)'),
      controller: note,
      hint: context.t('예: 삼각봉 대피소에서 입산 통제 안내'),
      inputFormatters: const [Utf16LengthFormatter(300)],
    );
    final last = lastWeather(res);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.t(
            '위치와 현장 사진을 남기면 기상으로 판정합니다. 확인되면 제한 시간을 넘어도 인정되거나, 중단을 고르면 안전 하산으로 남습니다.',
          ),
          style: OreumType.label.copyWith(color: k.fgMuted),
        ),
        const SizedBox(height: 16),
        GridCols(
          cols: sm ? 2 : 1,
          stretch: false,
          children: [reasonSel, noteField],
        ),
        const SizedBox(height: 16),
        CheckinBox(
          ck: ck,
          point: course?.end,
          demo: widget.demo,
          title: context.t('현재 위치 (없으면 도착점 기준)'),
          photoTitle: context.t('증빙 사진'),
          photoHint: context.t('통제 안내문이나 현장 날씨가 보이게 찍어 주세요.'),
        ),
        const SizedBox(height: 16),
        ChCheck(
          value: abort,
          onChanged: (v) => setState(() => abort = v),
          label: context.t('여기서 중단하고 하산으로 남깁니다'),
          sub: context.t('끄면 산행을 이어가고, 날씨가 확인되면 제한을 넘어도 인정됩니다'),
        ),
        if (widget.demo)
          ChCheck(
            value: demoStorm,
            onChanged: (v) => setState(() => demoStorm = v),
            label: context.t('시험: 악천후로 가정'),
          ),
        ConsentCheck(
          value: agreed,
          onChanged: (v) => setState(() => agreed = v),
        ),
        if (err != null) ...[
          const SizedBox(height: 12),
          ChError(context.t(err!)),
        ],
        if (last != null && res != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: last.status == 'confirmed' ? k.successWeak : k.warningWeak,
              borderRadius: BorderRadius.circular(12),
            ),
            child: DefaultTextStyle.merge(
              style: OreumType.caption.copyWith(
                color: last.status == 'confirmed' ? k.success : k.warning,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: context.t(
                            last.status == 'confirmed' ? '날씨 확인' : '검토로 넘김',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        TextSpan(
                          text:
                              ' · ${last.autoReasons.map((r) => translatePublicText(tr.fn, r)).join(', ')}',
                        ),
                      ],
                    ),
                  ),
                  if (last.observed != null)
                    Text(
                      _obsLine(context, last.observed!, withSource: true),
                      style: TextStyle(color: k.fgMuted, fontFeatures: tabular),
                    ),
                  entryCredit(context, last),
                  Text(
                    '${context.t(res!.statusLabel)}${res!.badge != null ? ' · ${context.t(res!.badge!.label)}' : ''}',
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Flexible(
              fit: sm ? FlexFit.loose : FlexFit.tight,
              child: OreumButton(
                size: ButtonSize.lg,
                variant: ButtonVariant.secondary,
                block: !sm,
                onPressed: () => Navigator.of(context).maybePop(),
                child: Text(context.t(res != null ? '닫기' : '취소')),
              ),
            ),
            if (res == null) ...[
              const SizedBox(width: 8),
              Flexible(
                fit: sm ? FlexFit.loose : FlexFit.tight,
                child: OreumButton(
                  size: ButtonSize.lg,
                  block: !sm,
                  onPressed: busy ? null : submit,
                  child: busy
                      ? busyLabel(context, context.t('조회 중…'))
                      : Text(context.t('증빙 제출')),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

String _obsLine(BuildContext context, WeatherObs o, {bool withSource = false}) {
  final tag = o.simulated
      ? ' (${context.t('시험')})'
      : withSource && o.source != null
      ? ' (${o.source})'
      : '';
  return '${context.t('관측 {time}', {'time': o.time ?? ''})}$tag · ${o.temp ?? ''}℃ · '
      '${context.t('강수 {mm}mm', {'mm': o.precip})} · ${context.t('바람 {n}m/s', {'n': o.wind})}';
}

/// 날씨 때문에 내려왔다면 「날씨 증빙」으로 남기세요 →
class WeatherClaimLink extends StatelessWidget {
  const WeatherClaimLink({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      builder: (_, s) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: s.pressed
              ? k.fill
              : s.hovered
              ? k.fillWeak
              : k.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: k.line),
        ),
        child: Row(
          children: [
            IconCircle(child: OreumIcon('rain', size: 18, color: k.fgMuted)),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${context.t('날씨 때문에 내려왔다면')} '),
                    TextSpan(
                      text: context.t('날씨 증빙'),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: k.textPrimary,
                      ),
                    ),
                    TextSpan(text: context.t('으로 남기세요')),
                  ],
                ),
                style: OreumType.label.copyWith(color: k.fgMuted),
              ),
            ),
            OreumIcon('chevron-right', size: 20, color: k.fgSubtle),
          ],
        ),
      ),
    );
  }
}

/// 안전 하산 인증 — 출발 인증 없이 제출 (진행 중인 도전이 있으면 그 도전에
/// 붙어 중단 처리).
class WeatherClaimPage extends ConsumerStatefulWidget {
  const WeatherClaimPage({
    super.key,
    required this.nickname,
    required this.meta,
    required this.access,
    this.onChanged,
  });
  final String nickname;
  final ChallengeMeta? meta;

  /// Which sessions this viewer started (CertHub's useRecordAccess).
  final RecordAccessStore access;
  final VoidCallback? onChanged;
  @override
  ConsumerState<WeatherClaimPage> createState() => _WeatherClaimPageState();
}

class _WeatherClaimPageState extends ConsumerState<WeatherClaimPage> {
  late final Fetch<List<ChSession>> sessions;
  final ck = CheckinController();
  final note = TextEditingController();
  String courseId = 't-seongpanak', reason = '강풍';
  bool demo = false, demoStorm = true, busy = false, agreed = false;
  String? err;
  ChSession? res;

  @override
  void initState() {
    super.initState();
    final api = ref.read(apiClientProvider);
    sessions = Fetch(
      () async => ChSession.list(
        await api.get('/challenge/sessions', auth: ApiAuth.none),
      ),
    );
  }

  @override
  void dispose() {
    sessions.dispose();
    ck.dispose();
    note.dispose();
    super.dispose();
  }

  List<ChallengeCourse> get courses => widget.meta?.courses ?? const [];
  ChallengeCourse? get course {
    for (final c in courses) {
      if (c.id == courseId) return c;
    }
    return null;
  }

  /// 데모 위치는 출발점과 도착점의 중간 (되돌아선 지점 가정).
  CertPoint? get demoPoint {
    final c = course;
    if (c == null) return null;
    return c.end.copyWith(
      lat: (c.start.lat + c.end.lat) / 2,
      lon: (c.start.lon + c.end.lon) / 2,
      elev: ((c.start.elev + c.end.elev) / 2).roundToDouble(),
    );
  }

  void _resetCk() {
    ck.reset();
    res = null;
  }

  Future<void> submit() async {
    setState(() {
      err = null;
      res = null;
    });
    final nick = challengeNick(widget.nickname);
    if (nick.isEmpty) {
      setState(() => err = '위쪽 "내 진행 현황"에 이름을 입력하세요.');
      return;
    }
    if (ck.photo == null) {
      setState(() => err = '증빙 사진(통제 안내문·현장 기상 상황)을 첨부하세요.');
      return;
    }
    if (!agreed) {
      setState(() => err = '전송 동의를 확인해 주세요.');
      return;
    }
    setState(() => busy = true);
    try {
      final p = ck.pos;
      // No await between the checks above and this body (Weather.tsx
      // submit): the form stays live while the request is on its way. The
      // claim goes out by the owner cookie alone (postAsBrowser).
      final s = await ref
          .read(apiClientProvider)
          .post('/challenge/weather-claim', {
            'nickname': nick,
            'courseId': courseId,
            'reason': reason,
            'note': note.text,
            'photo': ck.photo!.dataUrl,
            'lat': p?.lat,
            'lon': p?.lon,
            'accuracy': p?.accuracy,
            'altitude': p?.altitude,
            'demo': demo,
            if (demo && demoStorm) 'demoWeather': 'storm',
          }, auth: ApiAuth.none);
      if (!mounted) return;
      setState(() => res = ChSession.of(s));
      sessions.reload();
      widget.access.reload();
      widget.onChanged?.call();
    } on ApiException catch (e) {
      if (mounted) setState(() => err = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([sessions, widget.access]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final k = context.tokens;
    final tr = context.translator;
    final sm = MediaQuery.sizeOf(context).width >= 640;
    final nick = challengeNick(widget.nickname);
    final all = sessions.data ?? const <ChSession>[];
    // 서버도 이 사람(이 기기 · 계정)이 시작한 진행 중 도전에만 붙인다 — 같은
    // 이름을 쓰는 다른 사람의 도전이나 작성자 표시가 없는 예전 도전에는 붙지 않고
    // 새 기록 (src/server.ts ownActiveSession; no legacy exception here).
    ChSession? active;
    for (final s in all) {
      if (s.nickname == nick &&
          s.courseId == courseId &&
          s.status == 'active' &&
          widget.access.owns(RecordKind.sessions, s.id)) {
        active = s;
        break;
      }
    }
    final groups = ['한라산 탐방로', '한라산둘레길', '제주올레'];
    final c = course;
    final point = demo ? demoPoint : c?.end;
    final w = lastWeather(res);

    final left = Gap(
      children: [
        GridCols(
          cols: sm ? 2 : 1,
          stretch: false,
          children: [
            OreumSelect<String>(
              label: context.t('도전하던 코스'),
              value: courseId,
              options: [
                for (final g in groups)
                  for (final x in courses.where((x) => x.group == g))
                    SelectOption(
                      x.id,
                      translatePublicText(tr.fn, x.name),
                      group: context.t(g),
                    ),
              ],
              onChanged: (v) => setState(() {
                courseId = v;
                _resetCk();
              }),
            ),
            OreumSelect<String>(
              label: context.t('사유'),
              value: reason,
              options: [
                for (final r in widget.meta?.weatherReasons ?? const ['강풍'])
                  SelectOption(r, context.t(r)),
              ],
              onChanged: (v) => setState(() => reason = v),
            ),
          ],
        ),
        OreumInput(
          label: context.t('상황 메모 (선택)'),
          controller: note,
          hint: context.t('예: 진달래밭 대피소에서 입산 통제'),
          inputFormatters: const [Utf16LengthFormatter(300)],
        ),
        if (active?.start != null)
          ChNote(
            child: Text(
              context.t('{at}에 출발한 구간이 있어, 이 증빙은 그 기록에 붙어 하산으로 처리됩니다.', {
                'at': active!.start!.kst,
              }),
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChCheck(
              value: demo,
              onChanged: (v) => setState(() {
                demo = v;
                _resetCk();
              }),
              label: context.t('집에서 시험하기 (가상 위치)'),
            ),
            if (demo)
              Padding(
                padding: const EdgeInsets.only(left: 28),
                child: ChCheck(
                  small: true,
                  value: demoStorm,
                  onChanged: (v) => setState(() => demoStorm = v),
                  label: context.t('악천후로 가정'),
                ),
              ),
          ],
        ),
        CheckinBox(
          ck: ck,
          point: point,
          demo: demo,
          title: context.t('되돌아선 위치'),
          photoTitle: context.t('증빙 사진'),
          photoHint: context.t('통제 안내문이나 현장 날씨가 보이게 찍어 주세요.'),
        ),
        ConsentCheck(
          value: agreed,
          onChanged: (v) => setState(() => agreed = v),
        ),
        if (err != null) ChError(context.t(err!)),
        OreumButton(
          size: ButtonSize.lg,
          block: true,
          onPressed: busy || c == null ? null : submit,
          child: busy
              ? busyLabel(context, context.t('조회 중…'))
              : Text(context.t('날씨 증빙 제출')),
        ),
      ],
    );

    final right = Gap(
      children: [
        MapFrame(
          height: 288,
          child: ListenableBuilder(
            listenable: ck,
            builder: (_, _) =>
                ChallengeMap(course: c, lines: const [], pos: ck.pos),
          ),
        ),
        if (w != null && res != null)
          Gap(
            gap: 12,
            children: [
              ChCardHead(
                title: context.t('판정 결과'),
                badge: OreumBadge(
                  context.t(w.status == 'confirmed' ? '하산 인정' : '검토 중'),
                  tone: w.status == 'confirmed'
                      ? BadgeTone.green
                      : BadgeTone.amber,
                ),
              ),
              Text(
                '${context.t(w.status == 'confirmed'
                    ? '날씨가 확인되어 안전 하산으로 남겼습니다.'
                    : w.offCourse
                    ? '코스에서 멀어 검토로 넘깁니다.'
                    : '관측만으로는 확인이 안 되어 사진으로 검토합니다.')}'
                '${res!.attachedToActive ? ' ${context.t('진행 중이던 구간에 반영했습니다.')}' : ''}',
                style: OreumType.label.copyWith(
                  color: w.status == 'confirmed' ? k.fg : k.warning,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: k.fillWeak,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: k.line),
                ),
                child: DefaultTextStyle.merge(
                  style: OreumType.caption.copyWith(color: k.fgMuted),
                  child: Gap(
                    gap: 4,
                    children: [
                      Text(
                        '${context.t('근거')}: ${w.autoReasons.map((r) => translatePublicText(tr.fn, r)).join(', ')}',
                      ),
                      if (w.observed != null)
                        Text(
                          _obsLine(context, w.observed!),
                          style: const TextStyle(fontFeatures: tabular),
                        ),
                      if (w.summitLabel != null)
                        Text('${context.t('정상 예보')}: ${w.summitLabel}'),
                      Text(
                        '${context.t('위치')}: ${w.hasPosition ? context.t('해발 약 {elev}m · {name}까지 {km}km', {'elev': w.elev ?? '', 'name': translatePublicText(tr.fn, c?.end.name ?? ''), 'km': w.remainKm ?? ''}) : context.t('위치 없음 · 도착점 기준')}',
                      ),
                      entryCredit(context, w),
                    ],
                  ),
                ),
              ),
            ],
          ),
      ],
    );

    final list = nick.isNotEmpty
        ? all.where((s) => s.nickname == nick && s.weather.isNotEmpty).toList()
        : all.where((s) => s.weather.isNotEmpty).toList();
    final api = ref.read(apiClientProvider);

    return Gap(
      gap: 40,
      children: [
        Gap(
          children: [
            Text(
              context.t('통제나 기상으로 내려왔다면 그 자리와 사진을 남깁니다. 확인되면 안전 하산으로 기록됩니다.'),
              style: OreumType.label.copyWith(color: k.fgMuted, height: 1.625),
            ),
            TwoPane(left: left, right: right),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChSectionTitle(
              nick.isNotEmpty
                  ? context.t('{name}의 날씨 기록', {'name': nick})
                  : context.t('날씨 기록'),
            ),
            if (list.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                decoration: BoxDecoration(
                  color: k.fillWeak,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: k.line),
                ),
                child: Text(
                  context.t('아직 날씨 기록이 없습니다.'),
                  textAlign: TextAlign.center,
                  style: OreumType.label.copyWith(color: k.fgSubtle),
                ),
              )
            else
              ListCard(
                children: [
                  for (final s in list)
                    _WeatherRow(
                      session: s,
                      photo: apiUrl(api, s.weather.last.photoUrl),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _WeatherRow extends StatelessWidget {
  const _WeatherRow({required this.session, required this.photo});
  final ChSession session;
  final String? photo;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final tr = context.translator;
    final s = session;
    final last = s.weather.last;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          if (photo != null) ...[
            ApiPhoto(
              url: photo,
              width: 64,
              height: 48,
              radius: 8,
              alt: context.t('증빙 사진'),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: DefaultTextStyle.merge(
              style: OreumType.caption.copyWith(color: k.fgMuted),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text:
                              '${s.nickname}${s.demo ? ' · ${context.t('시험')}' : ''}',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: k.fg,
                          ),
                        ),
                        TextSpan(
                          text:
                              ' · ${translatePublicText(tr.fn, s.courseName)} · ${last.kst}',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${context.t(last.reason)}${last.note.isNotEmpty ? ' — ${last.note}' : ''} · '
                    '${last.autoReasons.isNotEmpty ? translatePublicText(tr.fn, last.autoReasons.first) : ''}',
                    style: TextStyle(color: k.fgSubtle),
                  ),
                  entryCredit(
                    context,
                    last,
                    variant: WxCreditVariant.inline,
                    brief: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          OreumBadge(context.t(s.statusLabel), tone: chTone(s.status)),
        ],
      ),
    );
  }
}
