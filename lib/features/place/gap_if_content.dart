/// Tailwind `space-y-*` for sections that may render nothing: the gap is
/// laid out above the child only when the child has a non-zero height (a web
/// component returning null produces no element, so no margin).
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class GapIfContent extends SingleChildRenderObjectWidget {
  const GapIfContent({super.key, required this.gap, super.child});
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderGapIfContent(gap);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGapIfContent renderObject,
  ) {
    renderObject.gap = gap;
  }
}

class RenderGapIfContent extends RenderShiftedBox {
  RenderGapIfContent(this._gap) : super(null);

  double _gap;
  double get gap => _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  BoxConstraints _inner(BoxConstraints c) => c.copyWith(
    minHeight: 0,
    maxHeight: c.hasBoundedHeight
        ? (c.maxHeight - gap).clamp(0, c.maxHeight)
        : c.maxHeight,
  );

  Size _sizeFor(BoxConstraints c, Size child) => child.height <= 0
      ? c.constrain(Size(child.width, 0))
      : c.constrain(Size(child.width, child.height + gap));

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final c = child;
    if (c == null) return constraints.constrain(Size.zero);
    return _sizeFor(constraints, c.getDryLayout(_inner(constraints)));
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    final h = child?.getMinIntrinsicHeight(width) ?? 0;
    return h > 0 ? h + gap : 0;
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    final h = child?.getMaxIntrinsicHeight(width) ?? 0;
    return h > 0 ? h + gap : 0;
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.constrain(Size.zero);
      return;
    }
    c.layout(_inner(constraints), parentUsesSize: true);
    size = _sizeFor(constraints, c.size);
    (c.parentData! as BoxParentData).offset = c.size.height <= 0
        ? Offset.zero
        : Offset(0, gap);
  }
}
