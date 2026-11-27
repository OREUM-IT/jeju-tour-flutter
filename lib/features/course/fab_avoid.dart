/// data-fab-avoid (Assistant.tsx useCovered) — regions the floating
/// assistant button must not cover (the map, the basket bar). While the FAB
/// overlaps one (8 px margin) it hides.
library;

import 'package:flutter/widgets.dart';

class FabAvoidRegistry {
  final _keys = <GlobalKey>{};
  void add(GlobalKey k) => _keys.add(k);
  void remove(GlobalKey k) => _keys.remove(k);

  /// Whether [rect] (global coordinates) overlaps a visible region.
  bool covers(Rect rect, {double margin = 8}) {
    final r = rect.inflate(margin);
    for (final k in _keys) {
      final box = k.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final size = box.size;
      if (size.width <= 0 || size.height <= 0) continue;
      final o = box.localToGlobal(Offset.zero);
      if ((o & size).overlaps(r)) return true;
    }
    return false;
  }
}

class FabAvoidScope extends InheritedWidget {
  const FabAvoidScope({
    super.key,
    required this.registry,
    required super.child,
  });
  final FabAvoidRegistry registry;
  static FabAvoidRegistry? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<FabAvoidScope>()?.registry;
  @override
  bool updateShouldNotify(FabAvoidScope old) => registry != old.registry;
}

/// Marks [child] as a region the FAB avoids.
class FabAvoid extends StatefulWidget {
  const FabAvoid({super.key, required this.child});
  final Widget child;
  @override
  State<FabAvoid> createState() => _FabAvoidState();
}

class _FabAvoidState extends State<FabAvoid> {
  final _key = GlobalKey();
  FabAvoidRegistry? _reg;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reg = FabAvoidScope.of(context);
    if (reg != _reg) {
      _reg?.remove(_key);
      _reg = reg?..add(_key);
    }
  }

  @override
  void dispose() {
    _reg?.remove(_key);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      KeyedSubtree(key: _key, child: widget.child);
}
