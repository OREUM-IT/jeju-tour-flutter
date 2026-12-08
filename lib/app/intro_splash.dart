/// 시작 화면 (components/IntroSplash.tsx) — 3초 동안 "제주로 떠나는" 탑승권
/// 로딩: 단색 앱 아이콘 · OREUM IT · 굵은 두 줄 제목 · 김포 → 제주로 나는
/// 비행기 · 단계 문구 · 얇은 진행 바. 건너뛰기, REPLAY 로 다시 보기.
///
/// Shown over the whole app (z 2000) once per process; skipped when the app
/// starts from a deep link (ShellState).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/kst.dart';
import '../i18n/i18n.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../ui/boarding.dart';
import '../ui/icons/brand_marks.dart';
import '../ui/icons/oreum_icons.dart';
import '../ui/pressable.dart';

/// INTRO_MS — 3 s. Meanwhile the app wakes the server's functions
/// (lib/core/warmup.dart); it enters on time even when they are not ready.
const introDuration = Duration(milliseconds: 3000);
const introFade = Duration(milliseconds: 300);

/// STAGES — [progress, Korean key].
const introStages = <(double, String)>[
  (0, '여행 가방을 챙기고 있어요'),
  (0.15, '김포공항에서 탑승 수속 중이에요'),
  (0.3, '제주행 비행기가 이륙했어요'),
  (0.48, '구름 위에서 한라산 날씨를 확인하고 있어요'),
  (0.64, '오름과 올레길 코스를 펼치고 있어요'),
  (0.8, '곧 제주국제공항에 착륙해요'),
  (0.95, '제주에 도착했어요. 여행을 시작해요!'),
];

String introStageAt(double p) {
  var cur = introStages.first.$2;
  for (final (at, label) in introStages) {
    if (p >= at) cur = label;
  }
  return cur;
}

/// KST 'MM.DD' — the same date on overseas devices.
String introDate([DateTime? now]) {
  final d = Kst.wall(now);
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.month)}.${two(d.day)}';
}

class IntroSplash extends StatefulWidget {
  const IntroSplash({
    super.key,
    required this.onDone,
    this.duration = introDuration,
  });
  final VoidCallback onDone;
  final Duration duration;

  @override
  State<IntroSplash> createState() => _IntroSplashState();
}

class _IntroSplashState extends State<IntroSplash>
    with TickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  Timer? _fallback;
  Timer? _leaveTimer;
  bool _shown = false;
  bool _leaving = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _progress.addStatusListener((s) {
      if (s == AnimationStatus.completed) _finish();
    });
    _progress.forward();
    // rAF can stop in a hidden tab; enter anyway when the time is up.
    _fallback = Timer(
      widget.duration + const Duration(milliseconds: 500),
      _finish,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _shown = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _bob.stop();
    } else if (!_bob.isAnimating) {
      _bob.repeat(reverse: true);
    }
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _fallback?.cancel();
    if (!mounted) return;
    setState(() => _leaving = true);
    _leaveTimer = Timer(introFade, widget.onDone);
  }

  @override
  void dispose() {
    _fallback?.cancel();
    _leaveTimer?.cancel();
    _progress.dispose();
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final enter = reduce ? Duration.zero : const Duration(milliseconds: 700);
    final top = math.max(8.0, MediaQuery.paddingOf(context).top);
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: context.t('오름잇 시작 화면'),
      child: AnimatedOpacity(
        opacity: _leaving ? 0 : 1,
        duration: introFade,
        child: Material(
          color: k.fillWeak,
          child: SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 480,
                  minHeight: MediaQuery.sizeOf(context).height,
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(24, top, 24, 40),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: Pressable(
                            onTap: _finish,
                            borderRadius: BorderRadius.circular(12),
                            builder: (_, s) => Container(
                              constraints: const BoxConstraints(minHeight: 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: s.hovered ? k.fill : null,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Center(
                                widthFactor: 1,
                                heightFactor: 1,
                                child: Text(
                                  context.t('건너뛰기'),
                                  style: OreumType.label
                                      .weight(FontWeight.w500)
                                      .copyWith(color: k.fgMuted),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            child: AnimatedSlide(
                              offset: _shown
                                  ? Offset.zero
                                  : const Offset(0, .14),
                              duration: enter,
                              child: AnimatedScale(
                                scale: _shown ? 1 : .9,
                                duration: enter,
                                child: AnimatedOpacity(
                                  opacity: _shown ? 1 : 0,
                                  duration: enter,
                                  child: Center(
                                    child: AnimatedBuilder(
                                      animation: _bob,
                                      builder: (_, child) =>
                                          Transform.translate(
                                            offset: Offset(
                                              0,
                                              -6 *
                                                  Curves.easeInOut.transform(
                                                    _bob.value,
                                                  ),
                                            ),
                                            child: child,
                                          ),
                                      child: JejuGlyph(color: k.primary),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        AnimatedOpacity(
                          opacity: _shown ? 1 : 0,
                          duration: enter,
                          child: _Copy(progress: _progress, tokens: k),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Copy extends StatelessWidget {
  const _Copy({required this.progress, required this.tokens});
  final Animation<double> progress;
  final OreumTokens tokens;

  @override
  Widget build(BuildContext context) {
    final k = tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'OREUM IT',
          style: OreumType.caption
              .weight(FontWeight.w700)
              .copyWith(color: k.fg, letterSpacing: 13 * .12),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Divider(height: 1, thickness: 1, color: k.line),
        ),
        Semantics(
          header: true,
          child: Text(
            '${context.t('우리 이제')}\n${context.t('같이 제주로 떠나는 사이!')}',
            style: OreumType.display
                .weight(FontWeight.w800)
                .copyWith(color: k.fg),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          context.t('바다에서 정상까지, 테마별 제주 여행을 시작해 보세요!'),
          style: OreumType.label.copyWith(color: k.fgMuted),
        ),
        const SizedBox(height: 28),
        AnimatedBuilder(
          animation: progress,
          builder: (context, _) {
            final p = progress.value;
            final pct = (p * 100).floor();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BoardingPass(progress: p),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          context.t(introStageAt(p)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OreumType.w(
                            TextStyle(
                              fontFamily: OreumType.family,
                              fontSize: 14,
                              height: 1.4,
                              color: k.fg,
                            ),
                            FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '$pct%',
                      style: OreumType.caption
                          .weight(FontWeight.w700)
                          .copyWith(
                            color: k.fgSubtle,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Semantics(
                  label: context.t('여행 준비 진행률'),
                  value: '$pct%',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 4,
                      child: Stack(
                        children: [
                          Positioned.fill(child: ColoredBox(color: k.fill)),
                          FractionallySizedBox(
                            widthFactor: p,
                            heightFactor: 1,
                            child: ColoredBox(color: k.fg),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// 탑승권 — primary band, dashed tear line with two 9 px notches at 40 px,
/// the plane flying GMP → CJU along [progress].
class BoardingPass extends StatelessWidget {
  const BoardingPass({super.key, required this.progress, this.now});
  final double progress;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final p = progress.clamp(0.0, 1.0);
    final lift = math.sin(p * math.pi) * 8;
    Widget field(String label, String value, CrossAxisAlignment a) => Column(
      crossAxisAlignment: a,
      children: [
        Text(
          label,
          style: OreumType.w(
            TextStyle(
              fontFamily: OreumType.family,
              fontSize: 10,
              height: 1.4,
              letterSpacing: 1.2,
              color: k.fgSubtle,
            ),
            FontWeight.w700,
          ),
        ),
        Text(
          value,
          style: OreumType.caption
              .weight(FontWeight.w700)
              .copyWith(color: k.fg),
        ),
      ],
    );
    return ClipPath(
      clipper: const _NotchClipper(),
      child: Container(
        decoration: BoxDecoration(
          color: k.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: k.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: k.primary,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
              ),
              child: Row(
                children: [
                  Transform.rotate(
                    angle: math.pi / 2,
                    child: const OreumIcon(
                      'air',
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'BOARDING PASS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OreumType.w(
                        const TextStyle(
                          fontFamily: OreumType.family,
                          fontSize: 11,
                          letterSpacing: 1.76,
                          color: Colors.white,
                        ),
                        FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const DashedRule(inset: 15),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      AirportCode(code: 'GMP', name: context.t('김포')),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 36,
                          child: LayoutBuilder(
                            builder: (context, c) {
                              final w = c.maxWidth;
                              return Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    top: 17,
                                    child: DashedRule(color: k.line),
                                  ),
                                  Positioned(
                                    left: 0,
                                    width: w * p,
                                    top: 17,
                                    child: DashedRule(color: k.primary),
                                  ),
                                  Positioned(
                                    left: (w - 22) * p,
                                    top: 7 - lift,
                                    child: ExcludeSemantics(
                                      child: Transform.rotate(
                                        angle: math.pi / 2,
                                        child: OreumIcon(
                                          'air',
                                          size: 22,
                                          color: k.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      AirportCode(
                        code: 'CJU',
                        name: context.t('제주'),
                        end: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      field('DATE', introDate(now), CrossAxisAlignment.start),
                      field('GATE', context.t('오름'), CrossAxisAlignment.center),
                      field('Seat No.', '1947m', CrossAxisAlignment.end),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cuts the two half-circle notches (r 9) at the tear line (y 40).
class _NotchClipper extends CustomClipper<Path> {
  const _NotchClipper();
  @override
  Path getClip(Size size) {
    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
      );
    final notches = Path()
      ..addOval(Rect.fromCircle(center: const Offset(0, 40), radius: 9))
      ..addOval(Rect.fromCircle(center: Offset(size.width, 40), radius: 9));
    return Path.combine(PathOperation.difference, body, notches);
  }

  @override
  bool shouldReclip(_NotchClipper oldClipper) => false;
}
