import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../theme/breakpoints.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'icons/oreum_icons.dart';

/// 담기 · 빼기 알림 (HomePage / CoursePage toast) — a fg-coloured rounded-2xl
/// pill with a primary-bright check, label semibold surface text, rising
/// above the bottom nav (and the basket bar when [aboveBasket]); one at a
/// time, announced politely.
///
/// The web's distances from the screen bottom (`bottom-24`, `bottom-40` above
/// the basket bar; `bottom-8` / `bottom-24` from 1280 px, where there are no
/// bottom tabs) are written for the 56 px tabs. Here the tabs grow with their
/// labels at a larger system text size (lib/app/bottom_nav.dart), so below
/// 1280 px the toast keeps at least 16 px above the tabs on stage
/// ([ToastClearance]): `max(96, tabs + 16)`, and the same excess over 96 is
/// added to the 160. With no tabs on stage (a full-screen page over the
/// shell) the web's distances apply as they are. The basket bar is not
/// measured: it grows with the text as well, and at large sizes the toast can
/// still reach its top.
///
/// ```dart
/// OreumToast.show(context, context.t('코스에 담았어요: {name}', {'name': n}));
/// ```
abstract final class OreumToast {
  static OverlayEntry? _entry;
  static Timer? _timer;

  /// The [ToastClearance] boxes in the tree.
  static final _bars = <_RenderToastClearance>{};

  /// The height of the tallest bar on stage (its bottom safe-area padding
  /// included), 0 without one.
  static double get _barHeight {
    var height = 0.0;
    for (final bar in _bars) {
      if (bar.onStage && bar.height > height) height = bar.height;
    }
    return height;
  }

  /// A bar came, went, changed its height or left the stage: the toast on
  /// screen takes its place again after this frame (the news arrives while
  /// the tree is being built, laid out or taken down, when nothing may be
  /// marked for a rebuild).
  static void _barsChanged() {
    if (_entry == null) return;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _entry?.markNeedsBuild())
      ..ensureVisualUpdate();
  }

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
    final inset = MediaQuery.paddingOf(context).bottom;
    // bottom-24 / bottom-40 below xl, bottom-8 / bottom-24 from xl.
    var bottom =
        (aboveBasket ? (xl ? 96.0 : 160.0) : (xl ? 32.0 : 96.0)) + inset;
    if (!xl) {
      // The measured tabs already hold the safe-area inset: counted once.
      final excess = OreumToast._barHeight + 16 - (96 + inset);
      if (excess > 0) bottom += excess;
    }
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

/// Around the bar at the bottom of the screen that [OreumToast] must stay
/// clear of (the bottom tabs): its laid-out height, bottom safe-area padding
/// included, is what the toast reads. The toast lives in the root overlay,
/// outside the page's Scaffold, so the bar reports itself.
///
/// A bar under a full-screen page (its route is off stage: not laid out, not
/// painted) does not count; one behind a dialog or a sheet still does.
class ToastClearance extends SingleChildRenderObjectWidget {
  const ToastClearance({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderToastClearance()..onStage = TickerMode.valuesOf(context).enabled;

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    // The Overlay turns the tickers off below an opaque route.
    (renderObject as _RenderToastClearance).onStage = TickerMode.valuesOf(
      context,
    ).enabled;
  }
}

class _RenderToastClearance extends RenderProxyBox {
  bool get onStage => _onStage;
  bool _onStage = true;
  set onStage(bool value) {
    if (value == _onStage) return;
    _onStage = value;
    OreumToast._barsChanged();
  }

  /// The height of the last layout.
  double get height => _height;
  double _height = 0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    OreumToast._bars.add(this);
    OreumToast._barsChanged();
  }

  @override
  void detach() {
    OreumToast._bars.remove(this);
    OreumToast._barsChanged();
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    if (size.height == _height) return;
    _height = size.height;
    OreumToast._barsChanged();
  }
}
