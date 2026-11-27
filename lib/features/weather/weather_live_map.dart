import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../models/categories.dart' show BadgeTone;
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../models/kma.dart';
import '../../ui/map/oreum_map.dart';
import '../../ui/pressable.dart';
import '../../ui/wx_credit_widget.dart';
import 'weather_format.dart';

/// The queried point: GPS, a map pick or a preset (PickPos).
enum PickSrc { gps, pick, preset }

@immutable
class PickPos {
  const PickPos(this.lat, this.lon, this.src, {this.accuracy});
  final double lat;
  final double lon;
  final double? accuracy;
  final PickSrc src;
  LatLng get latLng => LatLng(lat, lon);
}

/// 실시간 기상 지도 (WeatherMap.tsx): AWS stations coloured by temperature
/// (mountain stations larger, rain glow), the 관측소 toggle, the viewer's
/// point with its GPS accuracy and the 5 km grid point. Map taps call
/// [onPick]; the map is created once and only its camera moves.
///
/// The web draws Google's satellite hybrid. The app asks for the optional
/// satellite tiles (MAP_SATELLITE_URL) and falls back to the road map until
/// a licensed imagery source is configured.
class WeatherLiveMap extends StatefulWidget {
  const WeatherLiveMap({
    super.key,
    required this.stations,
    required this.pos,
    required this.point,
    required this.mountain,
    required this.onPick,
    required this.onStation,
    this.controller,
  });

  final List<KmaAwsStation> stations;
  final PickPos? pos;
  final LatLng? point;
  final List<int> mountain;
  final void Function(double lat, double lon) onPick;
  final ValueChanged<KmaAwsStation> onStation;
  final OreumMapController? controller;

  @override
  State<WeatherLiveMap> createState() => _WeatherLiveMapState();
}

class _WeatherLiveMapState extends State<WeatherLiveMap> {
  OreumMapController? _own;
  OreumMapController get _c =>
      widget.controller ?? (_own ??= OreumMapController());
  bool _showStn = true;

  @override
  void didUpdateWidget(WeatherLiveMap old) {
    super.didUpdateWidget(old);
    // WeatherMap.tsx re-runs the rule on [pos, point]: the grid point that
    // arrives with /kma/now checks bounds and zoom again.
    final p = widget.pos;
    if (p != null && (p != old.pos || widget.point != old.point)) _follow(p);
  }

  @override
  void initState() {
    super.initState();
    final p = widget.pos;
    if (p != null) _follow(p);
  }

  /// Centre on the point when it is off screen or the map is zoomed out.
  void _follow(PickPos p) {
    final cam = _c.camera;
    if (cam == null) {
      // Before the map is ready the move is queued. The ready camera is the
      // initial view (zoom 10 < 11), so the rule there is always this move.
      _c.move(p.latLng, 12);
      return;
    }
    final z = cam.zoom;
    if (!cam.visibleBounds.contains(p.latLng) || z < 11) {
      _c.move(p.latLng, math.max(z, 12));
    }
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  Marker _station(BuildContext context, KmaAwsStation s) {
    final o = s.obs;
    final mtn = widget.mountain.contains(s.stn);
    final rain = o != null && ((o.rn60 ?? 0) > 0 || o.raining == true);
    final size = mtn ? 34.0 : 28.0;
    final ta = o?.ta;
    final tip = o != null
        ? context.t(
            '{name} ({elev} m) · {ta} ℃ · 1h 강수 {rn} mm · 바람 {ws} m/s · 습도 {hm} %',
            {
              'name': context.t(s.name),
              'elev': s.elev.round(),
              'ta': _num(o.ta),
              'rn': _num(o.rn60),
              'ws': _num(o.ws10),
              'hm': _num(o.hm),
            },
          )
        : context.t('{name} ({elev} m) · 관측 없음', {
            'name': context.t(s.name),
            'elev': s.elev.round(),
          });
    return Marker(
      point: LatLng(s.lat, s.lon),
      width: size + 6,
      height: size + 6,
      child: Tooltip(
        message: tip,
        child: Pressable(
          onTap: () => widget.onStation(s),
          semanticLabel: tip,
          borderRadius: BorderRadius.circular(999),
          builder: (_, _) => Center(
            child: Container(
              key: ValueKey('wx-stn-${s.stn}'),
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tempColor(ta),
                border: Border.all(
                  color: rain ? const Color(0xFF2B7FFF) : Colors.white,
                  width: mtn ? 3 : 2,
                ),
                boxShadow: [
                  if (rain)
                    const BoxShadow(color: Color(0x732B7FFF), spreadRadius: 2),
                  const BoxShadow(
                    color: Color(0x73000000),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: Text(
                '${ta == null ? '–' : _round(ta)}°',
                maxLines: 1,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: mtn ? 12 : 11,
                  fontWeight: FontWeight.w700,
                  height: 1,
                  shadows: const [
                    Shadow(color: Color(0x66000000), offset: Offset(0, 1)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _num(double? v) {
    if (v == null) return '–';
    return v == v.truncateToDouble() ? v.toInt().toString() : v.toString();
  }

  static int _round(double v) => (v + 0.5).floor();

  Marker _dot(
    LatLng p, {
    required double size,
    required Color fill,
    required double border,
    required String title,
    Key? key,
  }) => Marker(
    point: p,
    width: size,
    height: size,
    child: Tooltip(
      message: title,
      child: Container(
        key: key,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: fill,
          border: Border.all(color: Colors.white, width: border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x59000000),
              blurRadius: 3,
              offset: Offset(0, 1),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final pos = widget.pos;
    final point = widget.point;
    final stations = widget.stations;
    final mtnLast = [
      ...stations.where((s) => !widget.mountain.contains(s.stn)),
      ...stations.where((s) => widget.mountain.contains(s.stn)),
    ];
    final hasObs = stations.any((s) => hasObsValue(s.obs));
    return OreumMap(
      controller: _c,
      radius: 16,
      // Satellite only when MAP_SATELLITE_URL is set; otherwise the road map
      // with its subdomains (MapTiles.layer drops them for satellite).
      satellite: MapTiles.satelliteUrl.isNotEmpty,
      semanticLabel: context.t('실시간 기상 위성 지도'),
      onTap: (p) => widget.onPick(p.latitude, p.longitude),
      layers: [
        if (_showStn)
          MarkerLayer(markers: [for (final s in mtnLast) _station(context, s)]),
        if (pos != null &&
            pos.accuracy != null &&
            pos.accuracy! > 0 &&
            pos.accuracy! < 3000)
          CircleLayer(
            circles: [
              CircleMarker(
                point: pos.latLng,
                radius: pos.accuracy!,
                useRadiusInMeter: true,
                color: const Color(0xFF2563EB).withValues(alpha: .12),
                borderColor: const Color(0xFF2563EB),
                borderStrokeWidth: 1,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            if (point != null)
              _dot(
                point,
                size: 10,
                fill: const Color(0xFFF59E0B),
                border: 1.5,
                title: context.t('초단기 5 km 격자점 (실황·예보 기준)'),
                key: const ValueKey('wx-grid-point'),
              ),
            if (pos != null)
              _dot(
                pos.latLng,
                size: 16,
                fill: pos.src == PickSrc.gps
                    ? const Color(0xFF2563EB)
                    : const Color(0xFF7C3AED),
                border: 2.5,
                title: pos.src == PickSrc.gps
                    ? context.t('내 위치 (GPS)')
                    : context.t('조회 지점'),
                key: const ValueKey('wx-pos'),
              ),
          ],
        ),
      ],
      overlays: [
        Positioned(
          top: 10,
          right: 10,
          child: _Toggle(
            label: context.t('관측소'),
            on: _showStn,
            onChanged: (v) => setState(() => _showStn = v),
          ),
        ),
        if (hasObs) WxCreditOverlay(spec: kmaAwsSpec),
      ],
    );
  }
}

/// toggleControl — '☑ 관측소' white map button.
class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.label,
    required this.on,
    required this.onChanged,
  });
  final String label;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: on,
    child: GestureDetector(
      onTap: () => onChanged(!on),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(4),
          boxShadow: const [
            BoxShadow(
              color: Color(0x4D000000),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              on ? Icons.check_box : Icons.check_box_outline_blank,
              size: 14,
              color: const Color(0xFF111111),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF111111),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Badge (radius 8, micro medium, tone colours) whose text wraps — the
/// shared OreumBadge keeps one line and overflows narrow phones with the
/// long Korean notes of this page.
class WxBadge extends StatelessWidget {
  const WxBadge(
    this.text, {
    super.key,
    this.tone = BadgeTone.slate,
    this.leading,
  });
  final String text;
  final BadgeTone tone;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = context.tokens.badge(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 4)],
          Flexible(
            child: Text(
              text,
              style: OreumType.micro
                  .weight(FontWeight.w500)
                  .copyWith(color: c.fg),
            ),
          ),
        ],
      ),
    );
  }
}
