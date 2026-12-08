/// 🏁 0 to 1947 챌린지 단계 인증 (challenge/ChallengePage.tsx) — 출발점 →
/// 도착점. Admin approve/reject/delete actions are not shown in the app.
///
/// Only the one who started a challenge may finish it (src/server.ts
/// mayContinue): "my challenge in progress" is the same-name session this
/// viewer can continue (record_access.dart canContinue), not the name alone.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/menus.dart' show CertPrefill;
import '../../core/api/api_client.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/common.dart' show openLink;
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/inputs.dart';
import '../../ui/wx_credit_widget.dart';
import 'api.dart';
import 'ch_ui.dart';
import 'checkin.dart';
import 'models.dart';
import 'nickname.dart';
import 'peaks.dart';
import 'record_access.dart';
import 'weather.dart';

/// Result panel state.
class StageResult {
  const StageResult({
    required this.ok,
    required this.phase,
    this.message,
    this.session,
    this.checks,
  });
  final bool ok;
  final String phase; // start | finish
  final String? message;
  final ChSession? session;
  final List<Check>? checks;
}

/// Reads a start/finish outcome: success → the session; 422 → {checks};
/// 409 → the existing session itself (sessionPublic) or {session}.
StageResult stageResultOf(Outcome o, String phase) {
  if (o.ok) {
    final s = ChSession.of(o.data);
    final leg = phase == 'start' ? s?.start : s?.end;
    return StageResult(ok: true, phase: phase, session: s, checks: leg?.checks);
  }
  final d = o.data is Map ? Map<String, dynamic>.from(o.data as Map) : null;
  ChSession? session;
  List<Check>? checks;
  if (d != null) {
    if (d['session'] is Map) session = ChSession.of(d['session']);
    if (d['checks'] is List) checks = Check.list(d['checks']);
    if (session == null && d['id'] is num && d['status'] is String) {
      session = ChSession(d);
    }
  }
  return StageResult(
    ok: false,
    phase: phase,
    message: o.message,
    session: session,
    checks: checks,
  );
}

class ChallengePage extends ConsumerStatefulWidget {
  const ChallengePage({
    super.key,
    required this.prefill,
    required this.nickname,
    required this.meta,
    required this.access,
    this.onChanged,
    this.onWeather,
    this.onSingle,
  });
  final CertPrefill? prefill;
  final String nickname;
  final ChallengeMeta? meta;

  /// Which sessions this viewer started (CertHub's useRecordAccess).
  final RecordAccessStore access;
  final VoidCallback? onChanged;
  final VoidCallback? onWeather;
  final ValueChanged<String>? onSingle;

  @override
  ConsumerState<ChallengePage> createState() => ChallengePageState();
}

class ChallengePageState extends ConsumerState<ChallengePage> {
  late final ApiClient api = ref.read(apiClientProvider);
  late final Fetch<List<ChSession>> sessions;
  Fetch<CourseDetail>? detail;
  final ck = CheckinController();
  final demoElapsed = TextEditingController();
  String stage = 'p1947';
  String courseId = 't-seongpanak';
  bool demo = false, submitting = false, agreed = false;
  StageResult? result;
  String? error;
  Timer? _tick;
  Timer? _nickDebounce;
  String _sessionsNick = '';
  String _ckKey = '';

  /// Sessions returned by start/finish, shown before the list reloads.
  final _fresh = <int, ChSession>{};

  @override
  void initState() {
    super.initState();
    _sessionsNick = challengeNick(widget.nickname);
    sessions = Fetch(() async {
      final nick = _sessionsNick;
      final data = await api.get(
        '/challenge/sessions',
        query: nick.isEmpty ? null : {'nickname': nick},
        auth: ApiAuth.none,
      );
      return ChSession.list(data);
    });
    _loadDetail();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    _applyPrefill();
  }

  @override
  void didUpdateWidget(ChallengePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (challengeNick(oldWidget.nickname) != challengeNick(widget.nickname)) {
      _nickDebounce?.cancel();
      _nickDebounce = Timer(const Duration(milliseconds: 400), () {
        _sessionsNick = challengeNick(widget.nickname);
        sessions.reload();
      });
    }
    if (oldWidget.prefill?.at != widget.prefill?.at ||
        oldWidget.meta?.courses.length != widget.meta?.courses.length) {
      _applyPrefill();
    }
    _ensureCourse();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _nickDebounce?.cancel();
    sessions.dispose();
    detail?.dispose();
    ck.dispose();
    demoElapsed.dispose();
    super.dispose();
  }

  List<ChallengeCourse> get courses => widget.meta?.courses ?? const [];
  String _stageOf(ChallengeCourse c) => c.stage ?? 'etc';
  List<ChallengeCourse> get stageCourses =>
      courses.where((c) => _stageOf(c) == stage).toList();
  ChallengeCourse? get course {
    for (final c in courses) {
      if (c.id == courseId) return c;
    }
    return null;
  }

  void _applyPrefill() {
    final id = widget.prefill?.courseId;
    if (id == null || courses.isEmpty) return;
    for (final c in courses) {
      if (c.id == id) {
        stage = _stageOf(c);
        _setCourse(c.id);
        result = null;
        return;
      }
    }
  }

  /// Keeps the course inside the chosen stage.
  void _ensureCourse() {
    final list = stageCourses;
    if (list.isNotEmpty && !list.any((c) => c.id == courseId)) {
      _setCourse(list.first.id);
    }
  }

  void _setCourse(String id) {
    if (id == courseId && detail != null) return;
    courseId = id;
    _loadDetail();
  }

  void _loadDetail() {
    detail?.dispose();
    final id = courseId;
    detail = Fetch(
      () async => CourseDetail(
        Map<String, dynamic>.from(
          await api.get('/challenge/courses/$id', auth: ApiAuth.none) as Map,
        ),
      ),
    )..addListener(_rebuild);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  String get nick => challengeNick(widget.nickname);

  List<ChSession> get allSessions {
    final list = [...?sessions.data];
    for (final s in _fresh.values) {
      final i = list.indexWhere((x) => x.id == s.id);
      if (i >= 0) {
        list[i] = s;
      } else {
        list.insert(0, s);
      }
    }
    return list;
  }

  List<ChSession> get mine =>
      allSessions.where((s) => nick.isNotEmpty && s.nickname == nick).toList();

  /// 같은 이름을 쓰는 다른 사람의 진행 중 도전은 내 도전으로 보지 않는다 (도착
  /// 인증은 시작한 사람만).
  ChSession? get active {
    for (final s in mine) {
      if (s.courseId == courseId &&
          s.status == 'active' &&
          canContinue(widget.access, s)) {
        return s;
      }
    }
    return null;
  }

  /// A challenge in progress under this name and course that this viewer
  /// cannot continue — started on another device or browser, or by someone
  /// else using the same name. Said only once the access answer is in, so it
  /// never shows on the viewer's own challenge while that loads.
  bool get startedElsewhere =>
      widget.access.ready &&
      active == null &&
      mine.any((s) => s.courseId == courseId && s.status == 'active');

  void reloadAll() {
    sessions.reload().then((_) {
      // Keep the start/finish overrides when the reload failed (Fetch keeps
      // the stale list), otherwise a fresh active session would vanish.
      if (mounted && sessions.error == null) setState(_fresh.clear);
    });
    widget.access.reload();
    widget.onChanged?.call();
  }

  Future<void> submit() async {
    setState(() {
      error = null;
      result = null;
    });
    final act = active;
    final phase = act != null ? 'finish' : 'start';
    final pos = ck.pos;
    if (nick.isEmpty) {
      setState(() => error = '위쪽 "내 진행 현황"에 이름을 입력하세요.');
      return;
    }
    if (pos == null) {
      setState(() => error = '먼저 현재 위치를 측정하세요.');
      return;
    }
    if (ck.photo == null) {
      setState(() => error = '인증 사진을 찍어 주세요.');
      return;
    }
    if (!pos.demo &&
        DateTime.now().millisecondsSinceEpoch - pos.time >
            const Duration(minutes: 2).inMilliseconds) {
      setState(() => error = '위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.');
      return;
    }
    if (!agreed) {
      setState(() => error = '전송 동의를 확인해 주세요.');
      return;
    }
    setState(() => submitting = true);
    try {
      final body = <String, Object?>{
        'nickname': nick,
        'courseId': courseId,
        'lat': pos.lat,
        'lon': pos.lon,
        'accuracy': pos.accuracy,
        'altitude': pos.altitude,
        'gpsTime': pos.time,
        'photo': ck.photo!.dataUrl,
        'exif': ck.exif?.toJson(),
        'demo': demo,
      };
      if (phase == 'finish' && demo && demoElapsed.text.trim().isNotEmpty) {
        body['demoElapsedMin'] = num.tryParse(demoElapsed.text.trim());
      }
      final url = act == null
          ? '/challenge/start'
          : '/challenge/sessions/${act.id}/finish';
      // The owner cookie is minted by the access answer before the first
      // write; start and finish then go out by that cookie alone
      // (postOutcome).
      if (act == null) {
        await widget.access.beforeWrite();
        if (!mounted) return;
      }
      final o = await postOutcome(api, url, body);
      final r = stageResultOf(o, phase);
      if (!mounted) return;
      // A session that answers a start is this viewer's own: the new one, or
      // (409) the one they already have in progress.
      if (act == null && r.session != null) {
        widget.access.startedHere(r.session!.id);
      }
      setState(() {
        result = r;
        if (r.session != null) _fresh[r.session!.id] = r.session!;
      });
      if (r.ok || r.session != null) {
        reloadAll();
      } else if (o.status == 403) {
        // 이 도전을 시작한 브라우저에서만 … — the server does not take this
        // viewer for the starter after all: ask again whose it is.
        widget.access.reload();
      }
    } on ApiException {
      if (mounted) setState(() => error = '서버에 연결하지 못했습니다.');
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  void openWeather(ChSession s) => showWeatherEvidence(
    context,
    session: s,
    reasons: widget.meta?.weatherReasons ?? const [],
    onDone: reloadAll,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([sessions, ck, widget.access]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final k = context.tokens;
    final tr = context.translator;
    final w = MediaQuery.sizeOf(context).width;
    final sm = w >= 640;
    _ensureCourse();
    final c = course;
    final act = active;
    final phase = act != null ? 'finish' : 'start';
    final point = c == null ? null : (phase == 'start' ? c.start : c.end);
    final key = '$courseId|$phase|$demo';
    if (key != _ckKey) {
      if (_ckKey.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) => ck.reset());
      }
      _ckKey = key;
    }
    final d = detail?.data;
    final notices = d != null && d.id == courseId
        ? d.notices
        : const <OlleNotice>[];
    final startAt = act?.start != null
        ? DateTime.tryParse(act!.start!.at)
        : null;
    final elapsed = startAt == null
        ? 0
        : ((DateTime.now().millisecondsSinceEpoch -
                      startAt.millisecondsSinceEpoch) /
                  60000)
              .round();

    final left = Gap(
      children: [
        GridCols(
          cols: sm ? 2 : 1,
          stretch: false,
          children: [
            OreumSelect<String>(
              label: context.t('단계'),
              value: stage,
              options: [
                for (final p in peaks) SelectOption(p.id, peakName(p, tr.fn)),
                SelectOption('etc', context.t('기타 탐방로')),
              ],
              onChanged: (v) => setState(() {
                stage = v;
                result = null;
                _ensureCourse();
              }),
            ),
            OreumSelect<String>(
              label: context.t('코스'),
              value: courseId,
              options: [
                for (final x in stageCourses)
                  SelectOption(
                    x.id,
                    '${translatePublicText(tr.fn, x.name)} · ${x.km}km',
                  ),
              ],
              onChanged: (v) => setState(() {
                _setCourse(v);
                result = null;
              }),
            ),
          ],
        ),
        if (stageTarget[stage] != null && widget.onSingle != null)
          ChNote(
            icon: 'flag',
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${context.t('출발·도착 구간 없이 {name}만 인증하려면', {'name': peakNameOf(stage, tr.fn)})} ',
                ),
                InkWell(
                  onTap: () => widget.onSingle!(stageTarget[stage]!),
                  child: Text(
                    context.t(
                      stage == 'p1947' ? '1947-Peak 단독 인증' : '정상석 단독 인증',
                    ),
                    style: OreumType.caption
                        .weight(FontWeight.w600)
                        .copyWith(
                          color: k.textPrimary,
                          decoration: TextDecoration.underline,
                        ),
                  ),
                ),
              ],
            ),
          ),
        if (c != null)
          LineGrid(
            cols: sm ? 4 : 2,
            children: [
              ChStat(label: context.t('기준'), value: minToHM(c.stdMin)),
              ChStat(label: context.t('제한'), value: minToHM(c.limitMin)),
              ChStat(label: context.t('최소'), value: minToHM(c.minMin)),
              ChStat(
                label: context.t('고도'),
                value: '${c.start.elev.round()}→${c.end.elev.round()}m',
                sub: '${c.km}km',
              ),
            ],
          ),
        if (c?.end.approx == true)
          ChNote(child: Text(context.t('석굴암은 좌표가 근사치라 벗어나면 검토로 넘어갑니다.'))),
        if (c?.note != null) ChNote(child: Text(c!.note!)),
        if (c?.approxLine == true)
          ChNote(
            child: Text(context.t('지도의 코스 선은 참고용 경로예요. 현장 안내 표지를 따라 걸으세요.')),
          ),
        if (notices.isNotEmpty)
          ChNote(
            icon: 'flag',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: context.t('최근 공지'),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: k.fg,
                        ),
                      ),
                      TextSpan(
                        text: ' · ${context.t('제주올레 누리집')}',
                        style: TextStyle(color: k.fgSubtle),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                for (final n in notices)
                  InkWell(
                    onTap: () => openLink(context, n.url),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: n.title,
                              style: const TextStyle(
                                decoration: TextDecoration.underline,
                              ),
                            ),
                            TextSpan(
                              text: ' ${n.date}',
                              style: TextStyle(
                                color: k.fgSubtle,
                                fontFeatures: tabular,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ChCheck(
          value: demo,
          onChanged: (v) => setState(() {
            demo = v;
            result = null;
          }),
          label: context.t('집에서 시험하기 (가상 위치)'),
        ),
        if (widget.onWeather != null && act == null)
          WeatherClaimLink(onTap: widget.onWeather!),
        if (startedElsewhere)
          ChNote(
            key: const ValueKey('challenge-started-elsewhere'),
            child: Text(
              context.t(
                '이 이름으로 진행 중인 도전이 있지만 이 브라우저에서 시작한 도전이 아니에요. 도착 인증은 출발 인증을 한 브라우저(카카오톡 같은 앱 안 브라우저 포함)에서 하세요. 여기서 출발 인증하면 새 도전으로 기록돼요.',
              ),
            ),
          ),
        if (act?.start != null && c != null)
          Container(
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
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Text(
                      context.t('진행 중 · {at} 출발', {'at': act!.start!.kst}),
                      style: OreumType.label
                          .weight(FontWeight.w700)
                          .copyWith(color: k.fg),
                    ),
                    OreumButton(
                      size: ButtonSize.sm,
                      variant: ButtonVariant.outline,
                      onPressed: () => openWeather(act),
                      child: Text(context.t('날씨 증빙')),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ProgressBar(
                  c.limitMin > 0 ? math.min(1, elapsed / c.limitMin) : 0,
                  color: elapsed > c.limitMin && !act.limitWaived
                      ? k.danger
                      : elapsed > c.stdMin
                      ? k.warning
                      : k.primaryBright,
                ),
                const SizedBox(height: 8),
                Text(
                  '${context.t('경과 {elapsed} · 제한 {limit}', {'elapsed': minToHM(math.max(elapsed, 0)), 'limit': minToHM(c.limitMin)})}'
                  '${act.limitWaived ? ' · ${context.t('날씨로 제한 면제')}' : ''}'
                  ' · ${context.t('도착은 {min} 이후', {'min': minToHM(c.minMin)})}',
                  key: const ValueKey('active-progress'),
                  style: OreumType.caption.copyWith(
                    color: k.fgMuted,
                    fontFeatures: tabular,
                  ),
                ),
              ],
            ),
          ),
        CheckinBox(
          ck: ck,
          point: point,
          demo: demo,
          title: context.t(phase == 'start' ? '출발 위치' : '도착 위치'),
          photoTitle: context.t(phase == 'start' ? '출발 사진' : '도착 사진'),
          photoHint: context.t(
            phase == 'start' ? '입구 표지판이 보이게 찍어 주세요.' : '도착 표지판이 보이게 찍어 주세요.',
          ),
        ),
        if (phase == 'finish' && demo)
          OreumInput(
            label: context.t('데모: 소요시간 가정(분) — 비우면 실제 경과시간'),
            controller: demoElapsed,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            hint: context.t('예: {n}', {'n': c?.stdMin ?? ''}),
          ),
        ConsentCheck(
          value: agreed,
          onChanged: (v) => setState(() => agreed = v),
        ),
        if (error != null) ChError(context.t(error!)),
        OreumButton(
          size: ButtonSize.lg,
          block: true,
          onPressed: submitting || c == null ? null : submit,
          child: submitting
              ? busyLabel(context, context.t('확인 중…'))
              : Text(context.t(phase == 'start' ? '출발 인증' : '도착 인증')),
        ),
      ],
    );

    final r = result;
    final right = Gap(
      children: [
        MapFrame(
          height: 320,
          child: ChallengeMap(
            course: c,
            lines: d?.id == courseId ? d!.lines : null,
            pos: ck.pos,
          ),
        ),
        if (r != null) _ResultPanel(result: r, course: c),
      ],
    );

    return Gap(
      gap: 40,
      children: [
        TwoPane(left: left, right: right),
        _Records(page: this),
      ],
    );
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({required this.result, required this.course});
  final StageResult result;
  final ChallengeCourse? course;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final tr = context.translator;
    final r = result;
    final s = r.session;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Gap(
        gap: 12,
        children: [
          ChCardHead(
            title: context.t(r.phase == 'start' ? '출발점 인증 결과' : '도착점 인증 결과'),
            badge: s == null
                ? null
                : OreumBadge(context.t(s.statusLabel), tone: chTone(s.status)),
          ),
          if (!r.ok) ChError(context.t(r.message ?? '')),
          if (!r.ok && s != null && r.checks == null) _SessionLine(session: s),
          if (r.ok && r.phase == 'start')
            Text(
              context.t('출발이 기록됐습니다. 같은 날 {name}에서 도착을 남기세요.', {
                'name': translatePublicText(tr.fn, course?.end.name ?? ''),
              }),
              style: OreumType.label.copyWith(color: k.fg),
            ),
          if (r.ok && r.phase == 'finish' && s != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: k.fillWeak,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: k.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Kicker(context.t('기록')),
                  const SizedBox(height: 4),
                  Text(
                    s.badge != null
                        ? context.t(s.badge!.label)
                        : context.t('완주'),
                    style: OreumType.headline
                        .weight(FontWeight.w700)
                        .copyWith(color: k.fg),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${s.nickname} · ${translatePublicText(tr.fn, s.courseName)} · ${context.t('{n}분', {'n': s.elapsedMin ?? ''})}',
                    style: OreumType.label.copyWith(color: k.fgMuted),
                  ),
                  if (s.status == 'review')
                    Text(
                      context.t('일부 항목이 기준에 못 미쳐 검토 후 확정됩니다.'),
                      style: OreumType.caption.copyWith(color: k.warning),
                    ),
                  if (s.badge?.tier == 'finish')
                    Text(
                      context.t('날씨로 늦었다면 기록에서 날씨 증빙을 내면 제한 시간을 맞춘 것으로 봅니다.'),
                      style: OreumType.caption.copyWith(color: k.fgMuted),
                    ),
                ],
              ),
            ),
          if (r.checks != null) CheckList(checks: r.checks!),
        ],
      ),
    );
  }
}

/// The existing session of a 409 answer.
class _SessionLine extends StatelessWidget {
  const _SessionLine({required this.session});
  final ChSession session;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final tr = context.translator;
    final s = session;
    return ChNote(
      child: Text(
        '${s.nickname} · ${translatePublicText(tr.fn, s.courseName)}'
        '${s.start != null ? ' · ${context.t('출발 {at}', {'at': s.start!.kst})}' : ''}',
        style: OreumType.caption.copyWith(color: k.fgMuted),
      ),
    );
  }
}

class _Records extends StatelessWidget {
  const _Records({required this.page});
  final ChallengePageState page;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final nick = page.nick;
    final loading = page.sessions.loading && page.sessions.data == null;
    final list = nick.isNotEmpty ? page.mine : page.allSessions;
    Widget body;
    if (loading) {
      body = Row(
        children: [
          const Spinner(),
          const SizedBox(width: 6),
          Text(
            context.t('불러오는 중…'),
            style: OreumType.label.copyWith(color: k.fgSubtle),
          ),
        ],
      );
    } else if (list.isEmpty) {
      body = EmptyState(
        icon: 'camera',
        title: context.t('아직 기록이 없습니다'),
        desc: context.t('코스를 고르고 출발 위치와 사진을 남기세요.'),
      );
    } else {
      body = GridCols(
        cols: recordCols(context),
        children: [for (final s in list) _RecordCard(session: s, page: page)],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChSectionTitle(
          nick.isNotEmpty
              ? context.t('{name}의 기록', {'name': nick})
              : context.t('최근 기록'),
        ),
        body,
      ],
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.session, required this.page});
  final ChSession session;
  final ChallengePageState page;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final tr = context.translator;
    final s = session;
    final api = page.api;
    final pk = peakOf(s.stage);
    final startPhoto = apiUrl(api, s.start?.photoUrl);
    final wxPhoto = s.weather.isNotEmpty
        ? apiUrl(api, s.weather.first.photoUrl)
        : null;
    final endPhoto = apiUrl(api, s.end?.photoUrl);
    final first = startPhoto != null
        ? ApiPhoto(url: startPhoto, height: 96, alt: context.t('출발 인증 사진'))
        : wxPhoto != null
        ? ApiPhoto(url: wxPhoto, height: 96, alt: context.t('기상 악화 증빙 사진'))
        : NoPhoto(context.t('사진 없음'));
    final second = endPhoto != null
        ? ApiPhoto(url: endPhoto, height: 96, alt: context.t('도착 인증 사진'))
        : NoPhoto(context.t('도착 전'));
    final time = s.start != null
        ? '${context.t('출발 {at}', {'at': s.start!.kst})}'
              '${s.end != null ? ' → ${context.t('도착 {at}', {'at': s.end!.kst.length > 11 ? s.end!.kst.substring(11) : s.end!.kst})}' : ''}'
              '${s.elapsedNow != null ? ' · ${context.t('{n}분', {'n': s.elapsedNow})}' : ''}'
        : context.t('출발 없음 · 날씨 {at}', {
            'at': s.weather.isNotEmpty ? s.weather.first.kst : '',
          });
    // 날씨 증빙 only on a challenge this viewer can continue (the server
    // refuses the others).
    final canWx =
        (['active', 'overtime', 'review'].contains(s.status) ||
            s.badge?.tier == 'finish') &&
        canContinue(page.widget.access, s);
    return RecordCard(
      children: [
        ColoredBox(
          color: k.line,
          child: Row(
            children: [
              Expanded(child: first),
              const SizedBox(width: 1),
              Expanded(child: second),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: DefaultTextStyle.merge(
            style: OreumType.caption.copyWith(color: k.fgMuted),
            child: Gap(
              gap: 4,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${s.nickname}${s.demo ? ' · ${context.t('시험')}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: OreumType.body
                            .weight(FontWeight.w600)
                            .copyWith(color: k.fg),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OreumBadge(
                      context.t(s.statusLabel),
                      tone: chTone(s.status),
                    ),
                  ],
                ),
                Text(
                  '${pk != null ? '${peakName(pk, tr.fn)} · ' : ''}${translatePublicText(tr.fn, s.courseName)}',
                ),
                Text(
                  time,
                  style: TextStyle(color: k.fgSubtle, fontFeatures: tabular),
                ),
                if (s.badge != null)
                  Text(
                    context.t(s.badge!.label),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: k.success,
                    ),
                  ),
                for (final w in s.weather)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: w.status == 'confirmed'
                          ? k.successWeak
                          : w.status == 'rejected'
                          ? k.dangerWeak
                          : k.warningWeak,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        color: w.status == 'confirmed'
                            ? k.success
                            : w.status == 'rejected'
                            ? k.danger
                            : k.warning,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${context.t(w.reason)} · ${context.t(w.status == 'confirmed'
                                ? '확인'
                                : w.status == 'rejected'
                                ? '반려'
                                : '검토')}'
                            '${w.abort ? ' · ${context.t('중단')}' : ''}'
                            '${w.autoReasons.isNotEmpty ? ' — ${w.autoReasons.first}' : ''}',
                          ),
                          entryCredit(
                            context,
                            w,
                            variant: WxCreditVariant.inline,
                            brief: true,
                          ),
                          if (apiUrl(api, w.photoUrl) != null)
                            InkWell(
                              onTap: () =>
                                  openLink(context, apiUrl(api, w.photoUrl)!),
                              child: Text(
                                context.t('사진'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (canWx)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        OreumButton(
                          size: ButtonSize.sm,
                          variant: ButtonVariant.secondary,
                          onPressed: () => page.openWeather(s),
                          child: Text(context.t('날씨 증빙')),
                        ),
                      ],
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
