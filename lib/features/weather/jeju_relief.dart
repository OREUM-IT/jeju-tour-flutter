import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Jeju coastline and Hallasan relief bands (jeju-relief.json, Copernicus
/// GLO-30 → scripts/build-weather-map.py) in the 800×500 frame shared with
/// [projectWeatherPoint].
class JejuRelief {
  const JejuRelief({required this.coast, required this.bands});
  final Path coast;
  final List<Path> bands;

  static const asset = 'assets/data/jeju-relief.json';
  static Future<JejuRelief>? _cache;

  /// The drawing once [load] finished (draw it without waiting).
  static JejuRelief? loaded;

  /// Loads and parses the bundled drawing once per process.
  static Future<JejuRelief> load([AssetBundle? bundle]) =>
      _cache ??= (bundle ?? rootBundle).loadString(asset).then((s) {
        final r = fromJson(jsonDecode(s));
        loaded = r;
        return r;
      });

  static JejuRelief fromJson(Object? json) {
    final m = json is Map ? json : const {};
    final bands = m['bands'] is List ? m['bands'] as List : const [];
    return JejuRelief(
      coast: parseMlzPath(m['coast'] is String ? m['coast'] as String : ''),
      bands: [
        for (final b in bands)
          if (b is Map && b['d'] is String) parseMlzPath(b['d'] as String),
      ],
    );
  }
}

/// Parses the M/L/Z-only path data of jeju-relief.json (even-odd fill).
Path parseMlzPath(String d) {
  final path = Path()..fillType = PathFillType.evenOdd;
  final re = RegExp(r'([MLZ])([^MLZ]*)');
  for (final m in re.allMatches(d)) {
    final cmd = m[1]!;
    if (cmd == 'Z') {
      path.close();
      continue;
    }
    final nums = m[2]!
        .split(RegExp(r'[ ,]+'))
        .where((s) => s.isNotEmpty)
        .map(double.parse)
        .toList();
    for (var i = 0; i + 1 < nums.length; i += 2) {
      if (cmd == 'M' && i == 0) {
        path.moveTo(nums[i], nums[i + 1]);
      } else {
        path.lineTo(nums[i], nums[i + 1]);
      }
    }
  }
  return path;
}

/// Board colours (.jeju-weather-board custom properties), light and dark.
class WxBoardColors {
  const WxBoardColors._({
    required this.sea,
    required this.seaEnd,
    required this.land,
    required this.coast,
    required this.halo,
    required this.muted,
    required this.ink,
    required this.relief,
  });
  final Color sea, seaEnd, land, coast, halo, muted, ink;
  final List<Color> relief;

  static const light = WxBoardColors._(
    sea: Color(0xFF9BD3F4),
    seaEnd: Color(0xFF83C4EC),
    land: Color(0xFFFFFEFB),
    coast: Color(0xFFA9CDE0),
    halo: Color(0xFFD6EEFA),
    muted: Color(0xFF4B7D95),
    ink: Color(0xFF16394B),
    relief: [
      Color(0xFFF0F2E6),
      Color(0xFFE5E8D6),
      Color(0xFFD9DCC7),
      Color(0xFFCED2C6),
      Color(0xFFDADDDD),
      Color(0xFFEEF1F2),
    ],
  );

  static const dark = WxBoardColors._(
    sea: Color(0xFF244B67),
    seaEnd: Color(0xFF244B67),
    land: Color(0xFF3A5B70),
    coast: Color(0xFF6F97AE),
    halo: Color(0xFF2E5A77),
    muted: Color(0xFF8FB4C8),
    ink: Color(0xFF0F2E43),
    relief: [
      Color(0xFF41637A),
      Color(0xFF4A6C82),
      Color(0xFF54768A),
      Color(0xFF5F8093),
      Color(0xFF6D8C9D),
      Color(0xFF86A2B0),
    ],
  );
}

/// JejuWeatherBackdrop — the island drawn `xMidYMid meet` into the map box.
class JejuReliefPainter extends CustomPainter {
  JejuReliefPainter(this.relief, this.colors);
  final JejuRelief? relief;
  final WxBoardColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final r = relief;
    if (r == null) return;
    final scale = math.min(size.width / 800, size.height / 500);
    canvas.save();
    canvas.translate(
      (size.width - 800 * scale) / 2,
      (size.height - 500 * scale) / 2,
    );
    canvas.scale(scale);
    canvas.drawPath(
      r.coast,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeJoin = StrokeJoin.round
        ..color = colors.halo.withValues(alpha: .55),
    );
    canvas.drawPath(r.coast, Paint()..color = colors.land);
    canvas.drawPath(
      r.coast,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9
        ..strokeJoin = StrokeJoin.round
        ..color = colors.coast,
    );
    for (var i = 0; i < r.bands.length; i++) {
      canvas.drawPath(
        r.bands[i],
        Paint()..color = colors.relief[math.min(i, colors.relief.length - 1)],
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(JejuReliefPainter old) =>
      old.relief != relief || old.colors != colors;
}
