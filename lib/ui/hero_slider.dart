import 'dart:async';

import 'package:flutter/material.dart';

import '../i18n/locale_controller.dart';
import '../theme/breakpoints.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'icons/oreum_icons.dart';
import 'pressable.dart';

/// One banner slide (HeroSlide). Text fields are Korean keys (t() applied).
class HeroSlide {
  const HeroSlide({
    required this.key,
    required this.kicker,
    required this.title,
    required this.sub,
    this.tab,
    this.icon,
    this.image,
    this.images = const [],
    this.tint,
    this.cta,
    this.onPressed,
  });
  final String key;
  final String kicker;

  /// May contain '\n'.
  final String title;
  final String sub;

  /// Short tab name (defaults to [kicker]) and its emoji.
  final String? tab;
  final String? icon;

  /// `assets/images/<name>.jpg` (served as the `w/<name>-800|1280.webp`
  /// variant, like heroSrcSet) or a network URL.
  final String? image;

  /// Several photos → Ken Burns loop (takes precedence over [image]).
  final List<String> images;

  /// Gradient start when there is no photo (default #3182F6 → ink).
  final Color? tint;
  final String? cta;
  final VoidCallback? onPressed;
}

/// heroSrcSet — the responsive WebP for a bundled hero JPEG.
String heroImageFor(String src, double width) {
  final m = RegExp(r'^assets/images/([^/]+)\.jpe?g$').firstMatch(src);
  if (m == null) return src;
  return 'assets/images/w/${m[1]}-${width >= Breakpoints.md ? 1280 : 800}.webp';
}

Widget _photo(String src, double width) {
  final path = heroImageFor(src, width);
  final fallback = path == src
      ? null
      : (BuildContext _, Object _, StackTrace? _) =>
            Image.asset(src, fit: BoxFit.cover);
  if (path.startsWith('http')) {
    return Image.network(
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      path,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }
  return Image.asset(
    path,
    fit: BoxFit.cover,
    errorBuilder: fallback ?? (_, _, _) => const SizedBox.shrink(),
  );
}

/// 홈 머리 슬라이드 (HeroSlider) — 400 px (460 from 768); full-bleed on
/// phones, radius 16 from 768 (place it outside the page gutters below 768).
/// Auto-advances every 3 s; pauses on hover, keyboard focus, drag, or the
/// pause button. Swipe threshold min(50 px, 15% of width), 1/3 resistance at
/// the ends. The active theme tab fills a 3 px primary bar over 3 s.
class HeroSlider extends StatefulWidget {
  const HeroSlider({
    super.key,
    required this.slides,
    this.height,
    this.autoplay,
  });
  final List<HeroSlide> slides;

  /// Overrides 400 / 460.
  final double? height;

  /// Auto-advance and the moving photos; null follows [autoplayByDefault].
  /// Off, the slider still changes on swipe, arrows and tabs.
  final bool? autoplay;

  /// App-wide default for [autoplay]. Widget tests turn it off
  /// (test/flutter_test_config.dart) so the endless loop lets
  /// pumpAndSettle finish.
  static bool autoplayByDefault = true;

  static const interval = Duration(milliseconds: 3000);

  @override
  State<HeroSlider> createState() => _HeroSliderState();
}

class _HeroSliderState extends State<HeroSlider>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bar = AnimationController(
    vsync: this,
    duration: HeroSlider.interval,
  )..addStatusListener(_onBar);
  int _i = 0;
  bool _hover = false, _focusIn = false, _held = false, _dragging = false;
  double _dx = 0;
  final _seen = <int>{0};
  final _tabsScroll = ScrollController();
  final _tabKeys = <int, GlobalKey>{};

  int get _n => widget.slides.length;
  bool get _autoplay => widget.autoplay ?? HeroSlider.autoplayByDefault;
  bool get _stopped => !_autoplay || _hover || _focusIn || _held || _dragging;

  void _onBar(AnimationStatus s) {
    if (s == AnimationStatus.completed && !_stopped && _n > 1) {
      _go(_i + 1);
    }
  }

  void _sync() {
    if (_stopped || _n < 2) {
      _bar.stop();
    } else if (!_bar.isAnimating) {
      _bar.forward(from: 0);
    }
  }

  void _go(int k) {
    if (_n == 0) return;
    setState(() {
      _i = ((k % _n) + _n) % _n;
      _seen.add(_i);
    });
    _bar.value = 0;
    _sync();
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealTab());
  }

  void _revealTab() {
    final ctx = _tabKeys[_i]?.currentContext;
    if (ctx == null || !_tabsScroll.hasClients) return;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final target = ctx.findRenderObject();
    if (target == null) return;
    // Only the tab strip may move: Scrollable.ensureVisible would also scroll
    // every ancestor (the page), pulling the reader back up to the hero each
    // time the slide changes. The web scrolls the tab row horizontally only.
    _tabsScroll.position.ensureVisible(
      target,
      alignment: .5,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 300),
    );
  }

  void _set(VoidCallback fn) {
    setState(fn);
    _sync();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync();
    });
  }

  @override
  void dispose() {
    _bar.dispose();
    _tabsScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_n == 0) return const SizedBox.shrink();
    final w = MediaQuery.sizeOf(context).width;
    final md = w >= Breakpoints.md;
    final h = widget.height ?? (md ? 460.0 : 400.0);
    final cur = _i.clamp(0, _n - 1);
    return Semantics(
      container: true,
      label: context.t('테마 고르기'),
      child: MouseRegion(
        onEnter: (_) => _set(() => _hover = true),
        onExit: (_) => _set(() => _hover = false),
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (v) => _set(() => _focusIn = v),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(md ? 16 : 0),
            child: SizedBox(
              height: h,
              child: ColoredBox(
                color: OreumTokens.ink,
                child: LayoutBuilder(
                  builder: (context, box) {
                    final width = box.maxWidth;
                    return Stack(
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onHorizontalDragStart: _n < 2
                              ? null
                              : (_) => _set(() => _dragging = true),
                          onHorizontalDragUpdate: _n < 2
                              ? null
                              : (d) => setState(() {
                                  final next = _dx + d.delta.dx;
                                  final edge =
                                      (cur == 0 && next > 0) ||
                                      (cur == _n - 1 && next < 0);
                                  _dx = edge ? _dx + d.delta.dx / 3 : next;
                                }),
                          onHorizontalDragEnd: _n < 2
                              ? null
                              : (_) {
                                  final limit = (width * .15).clamp(0, 50);
                                  final dx = _dx;
                                  setState(() {
                                    _dx = 0;
                                    _dragging = false;
                                  });
                                  if (dx <= -limit) {
                                    _go(cur + 1);
                                  } else if (dx >= limit) {
                                    _go(cur - 1);
                                  } else {
                                    _sync();
                                  }
                                },
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(end: cur.toDouble()),
                            duration:
                                _dragging ||
                                    (MediaQuery.maybeDisableAnimationsOf(
                                          context,
                                        ) ??
                                        false)
                                ? Duration.zero
                                : const Duration(milliseconds: 500),
                            curve: Curves.easeOut,
                            builder: (context, pos, _) => Stack(
                              children: [
                                for (var k = 0; k < _n; k++)
                                  if ((k - pos).abs() < 1.5)
                                    Positioned.fill(
                                      child: Transform.translate(
                                        offset: Offset(
                                          (k - pos) * width + _dx,
                                          0,
                                        ),
                                        child: ExcludeSemantics(
                                          excluding: k != cur,
                                          child: _SlideView(
                                            moving: _autoplay,
                                            slide: widget.slides[k],
                                            active: k == cur,
                                            showPhoto:
                                                _seen.contains(k) ||
                                                k == (cur + 1) % _n ||
                                                (_dragging &&
                                                    (k - cur).abs() == 1),
                                            md: md,
                                            width: w,
                                          ),
                                        ),
                                      ),
                                    ),
                              ],
                            ),
                          ),
                        ),
                        if (_n > 1 && md) ...[
                          Positioned(
                            left: 12,
                            top: h / 2 - 22,
                            child: _Arrow(
                              icon: 'chevron-left',
                              label: context.t('이전'),
                              onTap: () => _go(cur - 1),
                            ),
                          ),
                          Positioned(
                            right: 12,
                            top: h / 2 - 22,
                            child: _Arrow(
                              icon: 'chevron-right',
                              label: context.t('다음'),
                              onTap: () => _go(cur + 1),
                            ),
                          ),
                        ],
                        if (_n > 1)
                          Positioned(
                            left: md ? 56 : 12,
                            right: 0,
                            bottom: md ? 24 : 16,
                            child: Row(
                              children: [
                                Pressable(
                                  onTap: () => _set(() => _held = !_held),
                                  toggled: _held,
                                  semanticLabel: context.t(
                                    _held ? '재생' : '일시정지',
                                  ),
                                  borderRadius: BorderRadius.circular(36),
                                  builder: (_, s) => Container(
                                    width: 36,
                                    height: 36,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: s.hovered
                                          ? Colors.white.withValues(alpha: .15)
                                          : null,
                                    ),
                                    child: OreumIcon(
                                      _held ? 'play' : 'pause',
                                      size: 20,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: SingleChildScrollView(
                                    controller: _tabsScroll,
                                    scrollDirection: Axis.horizontal,
                                    padding: EdgeInsets.only(
                                      top: 4,
                                      bottom: 4,
                                      right: md ? 64 : 20,
                                    ),
                                    child: Row(
                                      children: [
                                        for (var k = 0; k < _n; k++) ...[
                                          if (k > 0) const SizedBox(width: 6),
                                          KeyedSubtree(
                                            key: _tabKeys.putIfAbsent(
                                              k,
                                              GlobalKey.new,
                                            ),
                                            child: _ThemeTab(
                                              slide: widget.slides[k],
                                              on: k == cur,
                                              bar: _bar,
                                              stopped: _stopped,
                                              onTap: () => _go(k),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.label, required this.onTap});
  final String icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    borderRadius: BorderRadius.circular(44),
    builder: (_, s) => Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: OreumTokens.ink.withValues(alpha: s.hovered ? .7 : .45),
      ),
      child: OreumIcon(icon, size: 20, color: Colors.white),
    ),
  );
}

class _ThemeTab extends StatelessWidget {
  const _ThemeTab({
    required this.slide,
    required this.on,
    required this.bar,
    required this.stopped,
    required this.onTap,
  });
  final HeroSlide slide;
  final bool on;
  final Animation<double> bar;
  final bool stopped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final label = context.t(slide.tab ?? slide.kicker);
    return Pressable(
      onTap: onTap,
      selected: on,
      borderRadius: BorderRadius.circular(12),
      builder: (_, s) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: on
                ? Colors.white
                : OreumTokens.ink.withValues(alpha: s.hovered ? .6 : .4),
            borderRadius: BorderRadius.circular(12),
            border: on
                ? null
                : Border.all(color: Colors.white.withValues(alpha: .3)),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (slide.icon != null) ...[
                    ExcludeSemantics(child: Text(slide.icon!)),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: OreumType.caption
                        .weight(on ? FontWeight.w700 : FontWeight.w600)
                        .copyWith(color: on ? OreumTokens.ink : Colors.white),
                  ),
                ],
              ),
              if (on)
                Positioned(
                  left: -12,
                  right: -12,
                  bottom: 0,
                  child: SizedBox(
                    height: 3,
                    child: ColoredBox(
                      color: OreumTokens.ink.withValues(alpha: .1),
                      child: AnimatedBuilder(
                        animation: bar,
                        builder: (_, _) => FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: stopped || reduce ? 1 : bar.value,
                          child: ColoredBox(color: k.primary),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({
    required this.slide,
    required this.moving,
    required this.active,
    required this.showPhoto,
    required this.md,
    required this.width,
  });
  final HeroSlide slide;
  final bool moving;
  final bool active;
  final bool showPhoto;
  final bool md;
  final double width;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final hasPhoto = slide.images.isNotEmpty || slide.image != null;
    const shadow = [
      Shadow(blurRadius: 3, offset: Offset(0, 1), color: Color(0x4D000000)),
    ];
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!hasPhoto)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  slide.tint ?? const Color(0xFF3182F6),
                  OreumTokens.ink,
                ],
              ),
            ),
          )
        else if (showPhoto)
          slide.images.isNotEmpty
              ? _PhotoLoop(
                  images: slide.images,
                  active: active && moving,
                  width: width,
                )
              : _photo(slide.image!, width),
        // 글자가 읽히도록 위 · 아래만 어둡게.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                OreumTokens.ink.withValues(alpha: .8),
                OreumTokens.ink.withValues(alpha: .3),
                OreumTokens.ink.withValues(alpha: .6),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: 128,
            width: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    OreumTokens.ink.withValues(alpha: .85),
                    OreumTokens.ink.withValues(alpha: .45),
                    OreumTokens.ink.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (md)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  OreumTokens.ink.withValues(alpha: .55),
                  OreumTokens.ink.withValues(alpha: .15),
                  OreumTokens.ink.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            md ? 64 : 20,
            md ? 48 : 28,
            md ? 64 : 20,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                color: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  t(slide.kicker).toUpperCase(),
                  style: OreumType.micro
                      .weight(FontWeight.w700)
                      .copyWith(
                        color: OreumTokens.ink,
                        letterSpacing: 0.14 * 12,
                      ),
                ),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 576),
                child: Text(
                  t(slide.title),
                  style: OreumType.w(
                    TextStyle(
                      fontFamily: OreumType.family,
                      fontSize: md ? 36 : 26,
                      height: md ? 1.25 : 1.3,
                      letterSpacing: -0.025 * (md ? 36 : 26),
                      color: Colors.white,
                      shadows: shadow,
                    ),
                    FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: Text(
                  t(slide.sub),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: (md ? OreumType.body : OreumType.label).copyWith(
                    color: Colors.white.withValues(alpha: .85),
                    shadows: shadow,
                  ),
                ),
              ),
              if (slide.cta != null && slide.onPressed != null)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: ExcludeFocus(
                    excluding: !active,
                    child: Pressable(
                      onTap: slide.onPressed,
                      pressScale: .98,
                      borderRadius: BorderRadius.circular(12),
                      // `inline-flex min-h-11 items-center gap-1.5 px-4`:
                      // as wide as its text, and a sentence wider than the
                      // slide wraps inside the button with the arrow kept
                      // (Russian 'Места для активного отдыха и спорта' at
                      // 360 px). One line stays 44 px; two lines get 8 px of
                      // air above and below.
                      builder: (_, s) => Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(
                            alpha: s.hovered ? .9 : 1,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                t(slide.cta!),
                                style: OreumType.label
                                    .weight(FontWeight.w700)
                                    .copyWith(color: OreumTokens.ink),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const OreumIcon(
                              'arrow-right',
                              size: 16,
                              color: OreumTokens.ink,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 움직이는 사진 — photos cross-fade every 1.4 s (700 ms) while slowly
/// zooming 1 → 1.12 over 2.2 s. Still with reduced motion.
class _PhotoLoop extends StatefulWidget {
  const _PhotoLoop({
    required this.images,
    required this.active,
    required this.width,
  });
  final List<String> images;
  final bool active;
  final double width;
  @override
  State<_PhotoLoop> createState() => _PhotoLoopState();
}

class _PhotoLoopState extends State<_PhotoLoop> {
  int _k = 0;
  Timer? _timer;

  void _arm() {
    _timer?.cancel();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!widget.active || reduce || widget.images.length < 2) return;
    _timer = Timer.periodic(const Duration(milliseconds: 1400), (_) {
      if (mounted) setState(() => _k = (_k + 1) % widget.images.length);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _arm();
  }

  @override
  void didUpdateWidget(_PhotoLoop old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _arm();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var j = 0; j < widget.images.length; j++)
          AnimatedOpacity(
            opacity: j == _k ? 1 : 0,
            duration: reduce
                ? Duration.zero
                : const Duration(milliseconds: 700),
            curve: Curves.easeOut,
            child: TweenAnimationBuilder<double>(
              key: ValueKey('$j-${j == _k ? _k : -1}'),
              tween: Tween(
                begin: 1,
                end: j == _k && !reduce && widget.active ? 1.12 : 1,
              ),
              duration: const Duration(milliseconds: 2200),
              curve: Curves.easeOut,
              builder: (_, scale, child) => Transform.scale(
                scale: scale,
                alignment: j.isOdd ? Alignment.topLeft : Alignment.bottomRight,
                child: child,
              ),
              child: _photo(widget.images[j], widget.width),
            ),
          ),
      ],
    );
  }
}
