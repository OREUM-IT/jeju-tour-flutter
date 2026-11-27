import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/breakpoints.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'icons/oreum_icons.dart';

/// 담기 · 빼기 알림 (HomePage / CoursePage toast) — a fg-coloured rounded-2xl
/// pill with a primary-bright check, label semibold surface text, rising
/// above the bottom nav (and the basket bar when [aboveBasket]); one at a
/// time, announced politely.
///
/// ```dart
/// OreumToast.show(context, context.t('코스에 담았어요: {name}', {'name': n}));
/// ```
abstract final class OreumToast {
  static OverlayEntry? _entry;
  static Timer? _timer;

  static const duration = Duration(milliseconds: 2400);

  static void show(
    BuildContext context,
    String message, {
    bool aboveBasket = false,
    String icon = 'check',
    Duration? visibleFor,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    hide();
    final entry = OverlayEntry(
      builder: (ctx) =>
          _ToastView(message: message, icon: icon, aboveBasket: aboveBasket),
    );
    _entry = entry;
    overlay.insert(entry);
    _timer = Timer(visibleFor ?? duration, hide);
  }

  static void hide() {
    _timer?.cancel();
    _timer = null;
    _entry?.remove();
    _entry = null;
  }
}

class _ToastView extends StatelessWidget {
  const _ToastView({
    required this.message,
    required this.icon,
    required this.aboveBasket,
  });
  final String message;
  final String icon;
  final bool aboveBasket;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final w = MediaQuery.sizeOf(context).width;
    final xl = w >= Breakpoints.xl;
    // bottom-24 / bottom-40 below xl, bottom-8 / bottom-24 from xl.
    final bottom =
        (aboveBasket ? (xl ? 96.0 : 160.0) : (xl ? 32.0 : 96.0)) +
        MediaQuery.paddingOf(context).bottom;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    Widget pill = Container(
      constraints: const BoxConstraints(maxWidth: 448),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: k.fg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OreumIcon(icon, size: 16, strokeWidth: 2.4, color: k.primaryBright),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              style: OreumType.label
                  .weight(FontWeight.w600)
                  .copyWith(color: k.surface),
            ),
          ),
        ],
      ),
    );
    if (!reduce) {
      pill = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 250),
        builder: (_, v, child) => Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, (1 - v) * 8),
            child: child,
          ),
        ),
        child: pill,
      );
    }
    return Positioned(
      left: 16,
      right: 16,
      bottom: bottom,
      child: IgnorePointer(
        child: Semantics(
          liveRegion: true,
          child: Material(
            type: MaterialType.transparency,
            child: Center(child: pill),
          ),
        ),
      ),
    );
  }
}
