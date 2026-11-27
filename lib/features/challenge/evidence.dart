/// 인증 사진 처리 (client/lib/exif.ts) — EXIF 촬영 시각·GPS from the
/// ORIGINAL bytes (resizing drops EXIF), a native JPEG resize
/// (flutter_image_compress, long side 1600, quality 85 like the web canvas)
/// and a data URL the server accepts (decoded ≤ 3 MB). Never fabricates
/// location or time.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;

/// ExifInfo — only what the server checks.
class ExifInfo {
  const ExifInfo({this.dateTime, this.lat, this.lon, this.alt});
  final String? dateTime;
  final double? lat, lon, alt;

  Map<String, Object?> toJson() => {
    'dateTime': dateTime,
    if (lat != null) 'lat': lat,
    if (lon != null) 'lon': lon,
    if (alt != null) 'alt': alt,
  };
}

/// parseExif — minimal JPEG APP1/TIFF reader (exif.ts). Null when the file is
/// not a JPEG or carries no EXIF.
ExifInfo? parseExif(Uint8List buf) {
  try {
    final v = ByteData.sublistView(buf);
    if (v.lengthInBytes < 4 || v.getUint16(0) != 0xffd8) return null;
    var off = 2;
    while (off + 4 < v.lengthInBytes) {
      final marker = v.getUint16(off);
      final len = v.getUint16(off + 2);
      if (marker == 0xffe1 &&
          off + 8 <= v.lengthInBytes &&
          v.getUint32(off + 4) == 0x45786966) {
        return _parseTiff(v, off + 10);
      }
      if ((marker & 0xff00) != 0xff00 || marker == 0xffda) break;
      off += 2 + len;
    }
  } catch (_) {
    // 손상된 EXIF는 무시
  }
  return null;
}

ExifInfo _parseTiff(ByteData v, int t) {
  final le = v.getUint16(t) == 0x4949;
  final endian = le ? Endian.little : Endian.big;
  int u16(int o) => v.getUint16(o, endian);
  int u32(int o) => v.getUint32(o, endian);
  Map<int, ({int count, int at})> ifd(int start) {
    final m = <int, ({int count, int at})>{};
    final n = u16(start);
    for (var i = 0; i < n; i++) {
      final e = start + 2 + i * 12;
      m[u16(e)] = (count: u32(e + 4), at: e + 8);
    }
    return m;
  }

  String? ascii(({int count, int at})? en) {
    if (en == null) return null;
    final o = en.count > 4 ? t + u32(en.at) : en.at;
    final s = StringBuffer();
    for (var i = 0; i < en.count - 1; i++) {
      s.writeCharCode(v.getUint8(o + i));
    }
    return s.toString();
  }

  List<double>? rats(({int count, int at})? en) {
    if (en == null) return null;
    final o = t + u32(en.at);
    return List.generate(en.count, (i) {
      final d = u32(o + i * 8 + 4);
      return u32(o + i * 8) / (d == 0 ? 1 : d);
    });
  }

  final ifd0 = ifd(t + u32(t + 4));
  final exifIfd = ifd0[0x8769] != null
      ? ifd(t + u32(ifd0[0x8769]!.at))
      : <int, ({int count, int at})>{};
  final dt = ascii(exifIfd[0x9003]);
  final dateTime = dt != null && dt.isNotEmpty ? dt : ascii(ifd0[0x0132]);
  double? lat, lon, alt;
  if (ifd0[0x8825] != null) {
    final g = ifd(t + u32(ifd0[0x8825]!.at));
    final la = rats(g[2]), lo = rats(g[4]);
    double dms(List<double> a) => a[0] + a[1] / 60 + a[2] / 3600;
    if (la != null && lo != null && la.length >= 3 && lo.length >= 3) {
      lat = dms(la) * (ascii(g[1]) == 'S' ? -1 : 1);
      lon = dms(lo) * (ascii(g[3]) == 'W' ? -1 : 1);
    }
    final al = rats(g[6]);
    if (al != null && al.isNotEmpty) alt = al[0];
  }
  return ExifInfo(dateTime: dateTime, lat: lat, lon: lon, alt: alt);
}

/// A prepared photo: data URL for the request + the JPEG for the preview.
class Evidence {
  const Evidence({required this.dataUrl, required this.bytes, this.exif});
  final String dataUrl;
  final Uint8List bytes;
  final ExifInfo? exif;
}

/// Budget for the photo's data URL: the server parses bodies with
/// express.json({limit: '4mb'}), so the base64 string must stay well below
/// 4 MiB together with the other fields (plan: ≤ 3 MB data URL).
const maxDataUrlChars = 3 * 1024 * 1024;

const _dataUrlPrefix = 'data:image/jpeg;base64,';

/// Length of `data:image/jpeg;base64,…` for a JPEG of [bytes] bytes.
int dataUrlLength(int bytes) => _dataUrlPrefix.length + 4 * ((bytes + 2) ~/ 3);

({int w, int h})? _dims(Uint8List bytes) {
  try {
    final info = img.findDecoderForData(bytes)?.startDecode(bytes);
    if (info != null && info.width > 0 && info.height > 0) {
      return (w: info.width, h: info.height);
    }
  } catch (_) {}
  return null;
}

/// Longest side after resizing (exif.ts resizeToJpeg max = 1600).
const maxPhotoSide = 1600;

/// The original file is read whole before resizing.
const maxOriginalBytes = 30 * 1024 * 1024;

/// Test hook: replaces the native compressor.
@visibleForTesting
Future<Uint8List?> Function(Uint8List bytes, int shortSide, int quality)?
debugCompress;

Future<Uint8List?> _native(Uint8List bytes, int shortSide, int quality) async {
  if (debugCompress != null) return debugCompress!(bytes, shortSide, quality);
  if (kIsWeb) return null; // needs pica.js on web — use the Dart encoder.
  try {
    return await FlutterImageCompress.compressWithList(
      bytes,
      minWidth: shortSide,
      minHeight: shortSide,
      quality: quality,
      format: CompressFormat.jpeg,
      keepExif: false,
    );
  } catch (_) {
    return null;
  }
}

/// Pure-Dart fallback (web, unsupported formats): bake orientation, resize,
/// encode JPEG.
Uint8List? _dartResize(({Uint8List bytes, int max, int quality}) a) {
  final decoded = img.decodeImage(a.bytes);
  if (decoded == null) return null;
  final o = img.bakeOrientation(decoded);
  final long = math.max(o.width, o.height);
  final r = long > a.max
      ? img.copyResize(
          o,
          width: o.width >= o.height ? a.max : null,
          height: o.height > o.width ? a.max : null,
        )
      : o;
  return Uint8List.fromList(img.encodeJpg(r, quality: a.quality));
}

/// Reads EXIF from the original, then resizes to ≤ [maxPhotoSide] JPEG and
/// lowers the quality until the data URL fits [maxDataUrlChars].
/// Throws [FormatException] with a Korean key when the photo cannot be read.
Future<Evidence> prepareEvidence(Uint8List original) async {
  if (original.length > maxOriginalBytes) {
    throw const FormatException('사진을 읽지 못했습니다 (HEIC는 JPEG로 변환 후 올려 주세요).');
  }
  final exif = parseExif(original);
  // Size of the original (cheap header read) → the short side to ask for.
  var dims = _dims(original);
  if (dims == null) {
    // Header unreadable (HEIC …): probe the native compressor once and take
    // the aspect ratio from its output so the long side stays ≤ 1600.
    final probe = await _native(original, maxPhotoSide, 85);
    if (probe != null) dims = _dims(probe);
  }
  final long = dims != null ? math.max(dims.w, dims.h) : maxPhotoSide;
  final short = dims != null ? math.min(dims.w, dims.h) : maxPhotoSide;
  final scale = long > maxPhotoSide ? maxPhotoSide / long : 1.0;
  final shortSide = math.max(1, (short * scale).round());

  Uint8List? out;
  for (final q in const [85, 75, 65, 55]) {
    out = await _native(original, shortSide, q);
    out ??= await compute(_dartResize, (
      bytes: original,
      max: maxPhotoSide,
      quality: q,
    ));
    if (out == null) break;
    if (dataUrlLength(out.length) <= maxDataUrlChars) break;
  }
  if (out == null || dataUrlLength(out.length) > maxDataUrlChars) {
    throw const FormatException('사진을 읽지 못했습니다 (HEIC는 JPEG로 변환 후 올려 주세요).');
  }
  return Evidence(
    dataUrl: '$_dataUrlPrefix${base64Encode(out)}',
    bytes: out,
    exif: exif,
  );
}

/// makeDemoPhoto — 데모용 인증 사진 (현장 밖에서 흐름을 시험할 때). PNG.
Future<Evidence> makeDemoPhoto(String targetName, {DateTime? now}) async {
  const w = 1200.0, h = 800.0;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        const Offset(0, h),
        const [
          Color(0xFF7DD3FC),
          Color(0xFFE0F2FE),
          Color(0xFF65A30D),
          Color(0xFF365314),
        ],
        const [0, .55, .56, 1],
      ),
  );
  c.drawPath(
    Path()
      ..moveTo(80, 560)
      ..lineTo(600, 180)
      ..lineTo(1120, 560)
      ..close(),
    Paint()..color = const Color(0xFF57534E),
  );
  c.drawRect(
    const Rect.fromLTWH(520, 430, 160, 230),
    Paint()..color = const Color(0xFF1C1917),
  );
  void text(String s, double size, double y, {bool bold = true}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: const Color(0xFFFFFFFF),
          fontSize: size,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: w);
    tp.paint(c, Offset((w - tp.width) / 2, y - size));
    tp.dispose();
  }

  final at = (now ?? DateTime.now()).toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  text('한라산', 34, 520);
  text('1947m', 34, 570);
  text('DEMO · $targetName', 40, 110);
  text(
    '${at.year}. ${at.month}. ${at.day}. ${two(at.hour)}:${two(at.minute)}:${two(at.second)}',
    28,
    750,
    bold: false,
  );
  final pic = rec.endRecording();
  final image = await pic.toImage(w.toInt(), h.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  pic.dispose();
  final bytes = data!.buffer.asUint8List();
  return Evidence(
    dataUrl: 'data:image/png;base64,${base64Encode(bytes)}',
    bytes: bytes,
  );
}
