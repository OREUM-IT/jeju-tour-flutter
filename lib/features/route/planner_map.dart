/// 경로 편집 지도 (route/PlannerMap.tsx) — tap adds a control point, drag
/// moves it, long-press deletes it (the web's right-click); route line with
/// white casing, segment highlight and the profile hover dot.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../theme/typography.dart';
import '../../ui/map/oreum_map.dart';
import '../challenge/checkin.dart' show buildMap, dotMarker;
import 'route_logic.dart';

LatLng _ll(Pair p) => LatLng(p.lat, p.lon);

class PlannerMap extends StatefulWidget {
  const PlannerMap({
    super.key,
    required this.points,
    required this.line,
    required this.color,
    required this.editable,
    required this.hoverPt,
    required this.highlight,
    required this.focus,
    required this.fitKey,
    required this.onAdd,
    required this.onMove,
    required this.onRemove,
  });
  final List<Pair> points;
  final List<Pair>? line;
  final Color color;
  final bool editable;
  final Pair? hoverPt;
  final ({List<Pair> coords, int dir})? highlight;
  final ({Pair at, int nonce})? focus;
  final String fitKey;
  final ValueChanged<Pair> onAdd;
  final void Function(int i, Pair p) onMove;
  final ValueChanged<int> onRemove;
  @override
  State<PlannerMap> createState() => _PlannerMapState();
}

class _PlannerMapState extends State<PlannerMap> {
  final _c = OreumMapController();
  String _fitted = '';
  Object? _hl;
  int _focusNonce = -1;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _sync() {
    final line = widget.line;
    if (widget.fitKey != _fitted) {
      _fitted = widget.fitKey;
      if (line != null && line.length > 1) {
        _c.fit([for (final p in line) _ll(p)], padding: 30);
      }
    }
    final h = widget.highlight;
    if (h != null && !identical(h, _hl) && h.coords.length > 1) {
      _c.fit([for (final p in h.coords) _ll(p)], padding: 60, maxZoom: 15);
    }
    _hl = h;
    final f = widget.focus;
    if (f != null && f.nonce != _focusNonce) {
      _focusNonce = f.nonce;
      final z = _c.camera?.zoom ?? 10;
      _c.move(_ll(f.at), math.max(z, 15));
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync();
    });
    final line = widget.line;
    final polylines = <Polyline>[
      if (line != null && line.length > 1) ...[
        Polyline(
          points: [for (final p in line) _ll(p)],
          strokeWidth: 8,
          color: Colors.white.withValues(alpha: .85),
        ),
        Polyline(
          points: [for (final p in line) _ll(p)],
          strokeWidth: 5,
          color: widget.color.withValues(alpha: .95),
        ),
      ],
      if (widget.highlight != null && widget.highlight!.coords.length > 1)
        Polyline(
          points: [for (final p in widget.highlight!.coords) _ll(p)],
          strokeWidth: 9,
          color:
              (widget.highlight!.dir > 0
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF2563EB))
                  .withValues(alpha: .9),
        ),
    ];
    final markers = <Marker>[
      if (line != null && line.length > 1) ...[
        dotMarker(
          _ll(line.first),
          const Color(0xFF16A34A),
          title: context.t('출발'),
        ),
        dotMarker(
          _ll(line.last),
          const Color(0xFFDC2626),
          title: context.t('도착'),
        ),
      ],
      if (widget.editable)
        for (var i = 0; i < widget.points.length; i++)
          Marker(
            key: ValueKey('cp-$i-${widget.points.length}'),
            point: _ll(widget.points[i]),
            width: 28,
            height: 28,
            child: _ControlPoint(
              index: i,
              color: i == 0
                  ? const Color(0xFF16A34A)
                  : i == widget.points.length - 1
                  ? const Color(0xFFDC2626)
                  : const Color(0xFF334155),
              point: widget.points[i],
              title: context.t('{n}번 지점 · 드래그로 이동, 우클릭으로 삭제', {'n': i + 1}),
              onMove: (p) => widget.onMove(i, p),
              onRemove: () => widget.onRemove(i),
            ),
          ),
      if (widget.hoverPt != null)
        dotMarker(
          _ll(widget.hoverPt!),
          const Color(0xFFF97316),
          size: 16,
          border: 3,
        ),
    ];
    return buildMap(
      controller: _c,
      semanticLabel: context.t('경로 편집 지도'),
      initialCenter: const LatLng(33.38, 126.55),
      onTap: widget.editable
          ? (p) => widget.onAdd((lat: p.latitude, lon: p.longitude))
          : null,
      layers: [
        PolylineLayer(polylines: polylines),
        MarkerLayer(markers: markers),
      ],
    );
  }
}

/// A numbered control point: drag to move, long-press (or right-click) to
/// delete.
class _ControlPoint extends StatefulWidget {
  const _ControlPoint({
    required this.index,
    required this.color,
    required this.point,
    required this.title,
    required this.onMove,
    required this.onRemove,
  });
  final int index;
  final Color color;
  final Pair point;
  final String title;
  final ValueChanged<Pair> onMove;
  final VoidCallback onRemove;
  @override
  State<_ControlPoint> createState() => _ControlPointState();
}

class _ControlPointState extends State<_ControlPoint> {
  Offset _drag = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    return Tooltip(
      message: widget.title,
      child: GestureDetector(
        onPanStart: (_) => _drag = Offset.zero,
        onPanUpdate: (d) => setState(() => _drag += d.delta),
        onPanEnd: (_) {
          final origin = camera.latLngToScreenOffset(_ll(widget.point));
          final p = camera.screenOffsetToLatLng(origin + _drag);
          setState(() => _drag = Offset.zero);
          widget.onMove((lat: p.latitude, lon: p.longitude));
        },
        onLongPress: widget.onRemove,
        onSecondaryTap: widget.onRemove,
        child: Transform.translate(
          offset: _drag,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Text(
              '${widget.index + 1}',
              style: OreumType.w(
                const TextStyle(
                  fontFamily: OreumType.family,
                  fontSize: 11,
                  height: 1,
                  color: Colors.white,
                ),
                FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
