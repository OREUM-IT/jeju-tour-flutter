import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../i18n/locale_controller.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'icons/oreum_icons.dart';

/// 16 px ring spinner (Spinner) — 2 px stroke in the current colour with a
/// transparent top, one turn per 0.9 s. Still when animations are disabled.
class Spinner extends StatefulWidget {
  const Spinner({super.key, this.size = 16, this.color});
  final double size;
  final Color? color;
  @override
  State<Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<Spinner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color =
        widget.color ??
        IconTheme.of(context).color ??
        DefaultTextStyle.of(context).style.color ??
        context.tokens.fgSubtle;
    return ExcludeSemantics(
      child: RotationTransition(
        turns: _c,
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _RingPainter(color),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final r = Rect.fromLTWH(1, 1, size.width - 2, size.height - 2);
    // border-t-transparent: the top quarter is missing.
    canvas.drawArc(r, -math.pi / 4, math.pi * 1.5, false, p);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.color != color;
}

/// Page loading — centred 24 px spinner, fg-subtle, 96 px vertical padding.
class PageLoading extends StatelessWidget {
  const PageLoading({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: context.t('불러오는 중…'),
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 96),
      child: Center(child: Spinner(size: 24, color: context.tokens.fgSubtle)),
    ),
  );
}

/// 빈 화면 (EmptyState) — fill-weak panel with ring, optional 48 px circle
/// (emoji or icon name), title 17 bold, desc 15 fg-muted (max 448), action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.desc,
    this.emoji,
    this.icon,
    this.action,
  });
  final String title;
  final String? desc;
  final String? emoji;

  /// OreumIcon name (instead of [emoji]).
  final String? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      decoration: BoxDecoration(
        color: k.fillWeak,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (emoji != null || icon != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ExcludeSemantics(
                child: Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: k.fill,
                    shape: BoxShape.circle,
                  ),
                  child: icon != null
                      ? OreumIcon(icon!, size: 20, color: k.fgSubtle)
                      : Text(
                          emoji!,
                          style: TextStyle(
                            fontSize: 20,
                            height: 1,
                            color: k.fgSubtle,
                          ),
                        ),
                ),
              ),
            ),
          Text(
            title,
            textAlign: TextAlign.center,
            style: OreumType.bodyLg
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
          ),
          if (desc != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: Text(
                  desc!,
                  textAlign: TextAlign.center,
                  style: OreumType.label.copyWith(color: k.fgMuted),
                ),
              ),
            ),
          if (action != null)
            Padding(padding: const EdgeInsets.only(top: 20), child: action),
        ],
      ),
    );
  }
}

/// 지도를 띄우지 못했을 때 (MapError) — [message] is a Korean key.
class MapError extends StatelessWidget {
  const MapError(this.message, {super.key, this.radius = 12});
  final String message;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      liveRegion: true,
      child: Container(
        decoration: BoxDecoration(
          color: k.fillWeak,
          borderRadius: BorderRadius.circular(radius),
        ),
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: k.fill,
                  shape: BoxShape.circle,
                ),
                child: OreumIcon('map', size: 24, color: k.fgSubtle),
              ),
              const SizedBox(height: 12),
              Text(
                context.t('지도를 표시할 수 없습니다'),
                textAlign: TextAlign.center,
                style: OreumType.label
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fg),
              ),
              const SizedBox(height: 4),
              Text(
                context.t(message),
                textAlign: TextAlign.center,
                style: OreumType.caption.copyWith(color: k.fgSubtle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum NoticeKind { error, info, success, warning }

/// Inline feedback (role=alert / role=status) — errors: 13 px danger in a
/// danger-weak rounded-xl p-3 box; info: primary on primary-weak.
/// [boxed] false gives the plain coloured line.
class InlineNotice extends StatelessWidget {
  const InlineNotice(
    this.text, {
    super.key,
    this.kind = NoticeKind.error,
    this.boxed = true,
    this.action,
  });
  final String text;
  final NoticeKind kind;
  final bool boxed;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final (fg, bg) = switch (kind) {
      NoticeKind.error => (k.danger, k.dangerWeak),
      NoticeKind.info => (k.textPrimary, k.primaryWeak),
      NoticeKind.success => (k.success, k.successWeak),
      NoticeKind.warning => (k.warning, k.warningWeak),
    };
    final body = Text(text, style: OreumType.caption.copyWith(color: fg));
    final content = action == null
        ? body
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [body, const SizedBox(height: 8), action!],
          );
    return Semantics(
      liveRegion: true,
      container: true,
      child: boxed
          ? Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: content,
            )
          : content,
    );
  }
}
