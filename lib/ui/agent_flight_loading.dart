import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../i18n/locale_controller.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'boarding.dart';

enum AgentWaitMode { pending, waiting, queued }

/// AI 대기 카드 (AgentFlightLoading) — a 'JEJU BOARDING PASS' band and a
/// plane looping GMP → CJU every 4 s. Never shows a fake percentage.
///
/// - pending: messages by elapsed time (<30 s, ≥30 s, ≥90 s).
/// - queued: '대기 순서 {position}번째'.
/// - waiting: a Retry-After countdown; at zero [onWaitComplete] fires once
///   so the caller can enable a manual retry button — never resubmit from it.
class AgentFlightLoading extends StatefulWidget {
  const AgentFlightLoading({
    super.key,
    this.mode = AgentWaitMode.pending,
    this.queuePosition,
    this.retryAfterSeconds = 5,
    this.waitUntil,
    this.onWaitComplete,
    this.clock,
  });
  final AgentWaitMode mode;
  final int? queuePosition;
  final num retryAfterSeconds;

  /// Absolute end of the wait (overrides [retryAfterSeconds]).
  final DateTime? waitUntil;
  final VoidCallback? onWaitComplete;

  /// Test hook.
  final DateTime Function()? clock;

  @override
  State<AgentFlightLoading> createState() => _AgentFlightLoadingState();
}

class _AgentFlightLoadingState extends State<AgentFlightLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _plane = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  Timer? _timer;
  int _elapsed = 0;
  late DateTime _started;
  late DateTime _now;
  bool _notified = false;

  DateTime _clock() => (widget.clock ?? DateTime.now)();

  int get _waitSeconds {
    final s = widget.retryAfterSeconds;
    return s.isFinite ? math.max(1, s.ceil()) : 5;
  }

  int get _remaining {
    final until = widget.waitUntil;
    if (until == null) return math.max(0, _waitSeconds - _elapsed);
    return math.max(0, (until.difference(_now).inMilliseconds / 1000).ceil());
  }

  void _restart() {
    _timer?.cancel();
    _started = _clock();
    _now = _started;
    _elapsed = 0;
    _notified = false;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _tick();
  }

  void _tick() {
    final time = _clock();
    final seconds = math.max(0, time.difference(_started).inSeconds);
    if (!mounted) return;
    setState(() {
      _now = time;
      _elapsed = seconds;
    });
    if (widget.mode == AgentWaitMode.waiting && !_notified) {
      final done = widget.waitUntil == null
          ? seconds >= _waitSeconds
          : !time.isBefore(widget.waitUntil!);
      if (done) {
        _notified = true;
        _timer?.cancel();
        widget.onWaitComplete?.call();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _plane.stop();
    } else if (!_plane.isAnimating) {
      _plane.repeat();
    }
  }

  @override
  void didUpdateWidget(AgentFlightLoading old) {
    super.didUpdateWidget(old);
    if (old.mode != widget.mode ||
        old.retryAfterSeconds != widget.retryAfterSeconds ||
        old.waitUntil != widget.waitUntil) {
      _restart();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _plane.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final waiting = widget.mode == AgentWaitMode.waiting;
    final queued = widget.mode == AgentWaitMode.queued;
    final remaining = _remaining;
    final message = queued
        ? t('내 요청이 접수되어 순서를 기다리고 있어요')
        : waiting
        ? (remaining > 0 ? t('서버에서 지금 새 요청을 시작할 수 없어요') : t('다시 요청할 수 있어요'))
        : _elapsed >= 90
        ? t('예상보다 오래 걸리고 있어요. 응답을 기다리고 있어요.')
        : _elapsed >= 30
        ? t('조건에 맞는 후보 응답을 기다리고 있어요')
        : t('나의 제주 여행 후보를 확인하고 있어요');
    final strong = queued
        ? t('대기 순서 {position}번째', {'position': widget.queuePosition ?? 1})
        : waiting
        ? (remaining > 0
              ? t('{seconds}초 뒤 다시 요청할 수 있어요', {'seconds': remaining})
              : t('아래 버튼을 눌러 다시 요청해 주세요'))
        : t('예상 소요시간 약 15초~2분');
    final sub = queued
        ? t('차례가 되면 자동으로 시작해요. 다시 누르지 않아도 돼요. 실행이 시작되면 보통 15초~2분 정도 걸려요.')
        : waiting
        ? t('이번 요청은 접수되지 않았어요. 이전 요청 처리나 서버 제한 때문일 수 있어요. 대기 후 직접 다시 요청해 주세요.')
        : t('{seconds}초 경과 · 응답이 오면 바로 보여드려요.', {'seconds': _elapsed});
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Container(
      key: const ValueKey('agent-flight-loading'),
      margin: const EdgeInsets.only(top: 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.fillWeak,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Container(
              height: 40,
              color: k.primary,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.centerLeft,
              child: Text(
                '✈  JEJU BOARDING PASS',
                style: OreumType.micro
                    .weight(FontWeight.w700)
                    .copyWith(
                      fontSize: 11,
                      color: Colors.white,
                      letterSpacing: 0.14 * 11,
                    ),
              ),
            ),
          ),
          const DashedRule(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Row(
                    children: [
                      AirportCode(code: 'GMP', name: t('김포'), size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: AnimatedBuilder(
                            animation: _plane,
                            builder: (_, _) => CustomPaint(
                              painter: _RoutePainter(
                                line: k.line,
                                plane: k.textPrimary,
                                t: still ? -1 : _plane.value,
                                hold: waiting || queued,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      AirportCode(
                        code: 'CJU',
                        name: t('제주'),
                        size: 22,
                        end: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: OreumType.label
                        .weight(FontWeight.w600)
                        .copyWith(color: k.fg, height: 1.625),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  strong,
                  style: OreumType.label
                      .weight(FontWeight.w700)
                      .copyWith(color: k.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  sub,
                  style: OreumType.caption.copyWith(
                    color: k.fgMuted,
                    height: 1.625,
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

/// The dashed track and the ✈ glyph (agent-flight-crossing / -hold
/// keyframes). t < 0 = reduced motion (plane parked in the middle).
class _RoutePainter extends CustomPainter {
  _RoutePainter({
    required this.line,
    required this.plane,
    required this.t,
    required this.hold,
  });
  final Color line;
  final Color plane;
  final double t;
  final bool hold;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    paintDashedLine(canvas, Offset(0, y), Offset(size.width, y), line, 2);
    const glyph = 26.0;
    double left, lift, opacity = 1;
    if (t < 0) {
      left = size.width / 2 - glyph / 2;
      lift = .6;
    } else if (hold) {
      left = size.width * .08;
      final p = (t * 2) % 1; // 2 s hold bob
      lift = .6 + .2 * math.sin(p * math.pi);
    } else {
      final from = size.width * .08, to = size.width * .92 - glyph;
      final e = Curves.easeInOut.transform(t);
      left = from + (to - from) * e;
      lift = .6 + .4 * math.sin(t * math.pi);
      opacity = t < .15 ? t / .15 : (t > .85 ? (1 - t) / .15 : 1);
    }
    final tp = TextPainter(
      text: TextSpan(
        text: '✈',
        style: TextStyle(
          fontSize: glyph,
          height: 1,
          color: plane.withValues(alpha: opacity.clamp(0, 1).toDouble()),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(left, y - tp.height * lift));
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.t != t || old.line != line || old.plane != plane || old.hold != hold;
}
