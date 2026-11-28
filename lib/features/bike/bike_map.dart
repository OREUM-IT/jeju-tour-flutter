/// 🗺️ 제주환상자전거길 지도 (bike/BikeMap.tsx) — 구간별 흰 테두리 + 색 선
/// (고른 구간 굵게), 인증센터 번호 핀 10개, 칩으로 켜는 편의시설 · 대여소 ·
/// 보관소 · 연계 자전거길.
library;

import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../ui/map/oreum_map.dart';
import '../../ui/map/pins.dart';
import '../challenge/checkin.dart' show buildMap, labelMarker;
import '../challenge/models.dart' show Pair;
import 'bike_logic.dart';

const _ring = [Color(0xFF0284C7), Color(0xFF0D9488)];
const _ringSel = Color(0xFFEA580C);
const _pin = Color(0xFF1D4ED8);
const _link = Color(0xFF64748B);

LatLng _ll(Pair p) => LatLng(p.lat, p.lon);

class BikeFocus {
  const BikeFocus(this.id, this.nonce);
  final String id;
  final int nonce;
}

class BikeMap extends StatefulWidget {
  const BikeMap({
    super.key,
    required this.data,
    required this.layers,
    required this.section,
    required this.focus,
    this.onCenter,
  });
  final BikeMeta data;
  final Set<BikeLayer> layers;
  final String? section;
  final BikeFocus? focus;
  final ValueChanged<String>? onCenter;
  @override
  State<BikeMap> createState() => _BikeMapState();
}

class _BikeMapState extends State<BikeMap> {
  final _c = OreumMapController();
  String? _fitSection = '\u0000';
  int _focusNonce = -1;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _sync() {
    final d = widget.data;
    if (widget.section != _fitSection) {
      _fitSection = widget.section;
      BikeSection? s;
      for (final x in d.sections) {
        if (x.id == widget.section) s = x;
      }
      final pts = s != null
          ? [for (final p in s.line) _ll(p)]
          : [
              for (final c in d.centers) LatLng(c.lat, c.lon),
              for (final x in d.sections)
                if (x.line.isNotEmpty) ...[
                  _ll(x.line.first),
                  _ll(x.line[x.line.length ~/ 2]),
                ],
            ];
      _c.fit(pts, padding: s != null ? 40 : 16, maxZoom: s != null ? 14 : 11);
    }
    final f = widget.focus;
    if (f != null && f.nonce != _focusNonce) {
      _focusNonce = f.nonce;
      for (final c in d.centers) {
        if (c.id == f.id) {
          final z = _c.camera?.zoom ?? 9;
          _c.move(LatLng(c.lat, c.lon), z < 14 ? 14 : z);
        }
      }
    }
  }

  Marker _glyph(LatLng p, String text, String title) => Marker(
    point: p,
    width: 24,
    height: 24,
    child: Tooltip(
      message: title,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFCBD5E1)),
        ),
        child: Text(text, style: const TextStyle(fontSize: 12, height: 1)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync();
    });
    final d = widget.data;
    final sel = widget.section;
    final lines = <Polyline>[];
    final secs = sectionsInOrder(d);
    for (var i = 0; i < secs.length; i++) {
      final s = secs[i];
      if (s.line.length < 2) continue;
      final on = s.id == sel;
      final dim = sel != null && !on;
      final pts = [for (final p in s.line) _ll(p)];
      lines.add(
        Polyline(
          points: pts,
          strokeWidth: on ? 11 : 7,
          color: Colors.white.withValues(alpha: dim ? .6 : .9),
        ),
      );
      lines.add(
        Polyline(
          points: pts,
          strokeWidth: on ? 6 : 4,
          color: (on ? _ringSel : _ring[i % _ring.length]).withValues(
            alpha: dim ? .45 : .95,
          ),
        ),
      );
    }
    if (widget.layers.contains(BikeLayer.links)) {
      for (final l in d.links) {
        if (l.line.length > 1) {
          lines.add(
            Polyline(
              points: [for (final p in l.line) _ll(p)],
              strokeWidth: 3,
              color: _link.withValues(alpha: .85),
              pattern: StrokePattern.dashed(segments: const [6, 4]),
            ),
          );
        }
      }
    }
    final extra = <Marker>[
      for (final f in d.facilities)
        if (f.kind != null &&
            widget.layers.contains(BikeLayer.values[f.kind!.index]))
          _glyph(
            LatLng(f.lat, f.lon),
            fac[f.kind!]!.$2,
            context.t(fac[f.kind!]!.$1),
          ),
      if (widget.layers.contains(BikeLayer.rental))
        for (final r in d.rentals)
          _glyph(
            LatLng(r.lat, r.lon),
            layerIcon[BikeLayer.rental]!,
            '${context.t('공공 대여소')} · ${context.t(r.name)}',
          ),
      if (widget.layers.contains(BikeLayer.storage))
        for (final r in d.storage)
          _glyph(
            LatLng(r.lat, r.lon),
            layerIcon[BikeLayer.storage]!,
            '${context.t('보관소')} · ${context.t(r.name)}',
          ),
    ];
    final pins = <Marker>[
      for (final c in centersInOrder(d))
        PinMarkers.number(
          LatLng(c.lat, c.lon),
          '${c.order}',
          _pin,
          z: 50,
          title:
              '${c.order}. ${context.t('{name} 인증센터', {'name': context.t(c.name)})}',
          onTap: () => widget.onCenter?.call(c.id),
        ).marker,
    ];
    BikeCenter? focused;
    for (final c in d.centers) {
      if (c.id == widget.focus?.id) focused = c;
    }
    return buildMap(
      controller: _c,
      semanticLabel: context.t('제주환상자전거길 지도'),
      initialCenter: const LatLng(33.38, 126.55),
      initialZoom: 9,
      layers: [
        PolylineLayer(polylines: lines),
        MarkerLayer(markers: extra),
        MarkerLayer(markers: pins),
        if (focused != null)
          MarkerLayer(
            markers: [
              labelMarker(
                LatLng(focused.lat, focused.lon),
                '${focused.order}. ${context.t(focused.name)}',
              ),
            ],
          ),
      ],
    );
  }
}
