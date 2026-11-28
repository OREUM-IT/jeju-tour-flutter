/// CSS `position: sticky` for a side column (PlanPage.tsx: the condition
/// aside `lg:sticky lg:top-[88px] lg:max-h-[calc(100vh-104px)]
/// lg:overflow-y-auto` and the map `xl:sticky xl:top-[92px]`).
///
/// A row of a fixed-width [side] and a flexible [main]. The side stays pinned
/// [top] px below the top of the enclosing vertical [Scrollable]'s viewport
/// while the row is in view, and never leaves the row's box. The row is as
/// tall as the taller of the two. Without an enclosing scrollable the side
/// simply sits at the top.
library;

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class StickyRow extends StatefulWidget {
  const StickyRow({
    super.key,
    required this.side,
    required this.main,
    required this.sideWidth,
    required this.gap,
    this.sideFirst = true,
    this.top = 16,
  });

  /// Builds the side with the viewport's height (the web's `100vh`).
  final Widget Function(BuildContext context, double viewportHeight) side;
  final Widget main;
  final double sideWidth;
  final double gap;

  /// Side on the left (the aside) or on the right (the map).
  final bool sideFirst;

  /// Gap between the viewport's top and the pinned side.
  final double top;

  @override
  State<StickyRow> createState() => _StickyRowState();
}

class _StickyRowState extends State<StickyRow> {
  final _dy = ValueNotifier<double>(0);
  double _sideH = 0;
  ScrollPosition? _pos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = Scrollable.maybeOf(context, axis: Axis.vertical);
    final pos = s?.position;
    if (!identical(pos, _pos)) {
      _pos?.removeListener(_update);
      _pos = pos;
      _pos?.addListener(_update);
    }
  }

  @override
  void dispose() {
    _pos?.removeListener(_update);
    _dy.dispose();
    super.dispose();
  }

  void _update() {
    if (!mounted) return;
    final box = context.findRenderObject();
    final vp = Scrollable.maybeOf(
      context,
      axis: Axis.vertical,
    )?.context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    var dy = 0.0;
    if (vp is RenderBox && vp.attached) {
      final rowTop = box.localToGlobal(Offset.zero, ancestor: vp).dy;
      final room = math.max(0.0, box.size.height - _sideH);
      dy = (widget.top - rowTop).clamp(0.0, room);
    }
    if ((dy - _dy.value).abs() > 0.25) _dy.value = dy;
  }

  void _onSideHeight(double h) {
    if (!mounted) return;
    if ((h - _sideH).abs() > 0.5) setState(() => _sideH = h);
    _update();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
    final pos = _pos;
    final vpH = pos != null && pos.hasViewportDimension
        ? pos.viewportDimension
        : MediaQuery.sizeOf(context).height;
    final slot = SizedBox(width: widget.sideWidth, height: _sideH);
    final main = Expanded(child: widget.main);
    final gap = SizedBox(width: widget.gap);
    return Stack(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: widget.sideFirst ? [slot, gap, main] : [main, gap, slot],
        ),
        ValueListenableBuilder<double>(
          valueListenable: _dy,
          builder: (context, dy, child) => Positioned(
            top: dy,
            left: widget.sideFirst ? 0 : null,
            right: widget.sideFirst ? null : 0,
            width: widget.sideWidth,
            child: child!,
          ),
          child: _MeasureHeight(
            onHeight: _onSideHeight,
            child: widget.side(context, vpH),
          ),
        ),
      ],
    );
  }
}

/// Reports its child's laid-out height after the frame.
class _MeasureHeight extends SingleChildRenderObjectWidget {
  const _MeasureHeight({required this.onHeight, super.child});
  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureHeight(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureHeight renderObject,
  ) => renderObject.onHeight = onHeight;
}

class _RenderMeasureHeight extends RenderProxyBox {
  _RenderMeasureHeight(this.onHeight);
  ValueChanged<double> onHeight;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (h == _last) return;
    _last = h;
    WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(h));
  }
}
