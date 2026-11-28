/// 📍 GPS·사진 한 번의 체크인 (challenge/Checkin.tsx) — 출발점·도착점·기상
/// 증빙·자전거 스탬프 공용 + 코스 지도 (ChallengeMap) + 인증 지점 지도 (CertMap).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/kst.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/map/oreum_map.dart';
import '../../ui/map/pins.dart';
import 'ch_ui.dart';
import 'evidence.dart';
import 'models.dart';

/// havM — haversine metres, rounded (lib/format.ts).
int havM(double aLat, double aLon, double bLat, double bLon) {
  const r = 6371000.0, rad = math.pi / 180;
  final h =
      math.pow(math.sin(((bLat - aLat) * rad) / 2), 2) +
      math.cos(aLat * rad) *
          math.cos(bLat * rad) *
          math.pow(math.sin(((bLon - aLon) * rad) / 2), 2);
  return (2 * r * math.asin(math.sqrt(h))).round();
}

/// Distance label: 1.2km / 850m.
String distLabel(num m) =>
    m >= 1000 ? '${(m / 1000).toStringAsFixed(1)}km' : '${m.round()}m';

/// Thrown by a locator with a Korean message key.
class LocateError implements Exception {
  const LocateError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The device GPS (enableHighAccuracy, 20 s, maximumAge 0).
Future<GeoPos> deviceLocate() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocateError('위치를 가져오지 못했습니다.');
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    if (p == LocationPermission.denied ||
        p == LocationPermission.deniedForever) {
      throw const LocateError('위치 권한이 거부되었습니다. 브라우저 설정에서 위치 접근을 허용하세요.');
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return GeoPos(
      lat: pos.latitude,
      lon: pos.longitude,
      accuracy: pos.accuracy,
      altitude: pos.altitude.isFinite && pos.altitude != 0
          ? pos.altitude
          : null,
      time: pos.timestamp.millisecondsSinceEpoch,
    );
  } on LocateError {
    rethrow;
  } on TimeoutException {
    throw const LocateError('위치 측정 시간이 초과되었습니다. 하늘이 트인 곳에서 다시 시도하세요.');
  } on PermissionDeniedException {
    throw const LocateError('위치 권한이 거부되었습니다. 브라우저 설정에서 위치 접근을 허용하세요.');
  } catch (_) {
    throw const LocateError('위치를 가져오지 못했습니다.');
  }
}

/// `<input type=file accept=image/* capture=environment>` — the camera on
/// phones, a file picker elsewhere.
Future<Uint8List?> devicePickPhoto() async {
  final mobile =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  final f = await ImagePicker().pickImage(
    source: mobile ? ImageSource.camera : ImageSource.gallery,
    requestFullMetadata: true,
  );
  return f?.readAsBytes();
}

/// useCheckin — position + photo state for one check-in.
class CheckinController extends ChangeNotifier {
  CheckinController({
    Future<GeoPos> Function()? locator,
    Future<Uint8List?> Function()? picker,
    math.Random? random,
  }) : _locator = locator ?? debugLocator ?? deviceLocate,
       _picker = picker ?? debugPicker ?? devicePickPhoto,
       _random = random ?? math.Random();

  /// Test hooks (replace the device GPS / camera for every controller).
  @visibleForTesting
  static Future<GeoPos> Function()? debugLocator;
  @visibleForTesting
  static Future<Uint8List?> Function()? debugPicker;

  final Future<GeoPos> Function() _locator;
  final Future<Uint8List?> Function() _picker;
  final math.Random _random;

  GeoPos? pos;
  bool locating = false;
  String? locError;
  Evidence? photo;
  bool busy = false;
  String? photoError;
  int _posGen = 0;
  int _photoGen = 0;
  bool _disposed = false;

  ExifInfo? get exif => photo?.exif;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// 위치 측정 — demo: the point ±~15 m, accuracy 8, its elevation.
  Future<void> locate(CertPoint? point, {required bool demo}) async {
    locError = null;
    if (demo && point != null) {
      pos = GeoPos(
        lat: point.lat + (_random.nextDouble() - 0.5) * 0.0003,
        lon: point.lon + (_random.nextDouble() - 0.5) * 0.0003,
        accuracy: 8,
        altitude: point.elev,
        time: DateTime.now().millisecondsSinceEpoch,
        demo: true,
      );
      _notify();
      return;
    }
    final g = ++_posGen;
    locating = true;
    _notify();
    try {
      final p = await _locator();
      if (g != _posGen) return;
      pos = p;
    } on LocateError catch (e) {
      if (g == _posGen) locError = e.message;
    } catch (_) {
      if (g == _posGen) locError = '위치를 가져오지 못했습니다.';
    } finally {
      if (g == _posGen) {
        locating = false;
        _notify();
      }
    }
  }

  /// 사진 선택 — EXIF from the original, resized JPEG.
  Future<void> pickPhoto() async {
    final g = _photoGen;
    Uint8List? bytes;
    try {
      bytes = await _picker();
    } catch (_) {
      photoError = '사진을 읽지 못했습니다 (HEIC는 JPEG로 변환 후 올려 주세요).';
      _notify();
      return;
    }
    if (bytes == null) return;
    busy = true;
    photoError = null;
    _notify();
    try {
      final ev = await prepareEvidence(bytes);
      if (g != _photoGen) return;
      photo = ev;
    } on FormatException catch (e) {
      if (g == _photoGen) photoError = e.message;
    } catch (_) {
      if (g == _photoGen) {
        photoError = '사진을 읽지 못했습니다 (HEIC는 JPEG로 변환 후 올려 주세요).';
      }
    } finally {
      busy = false;
      _notify();
    }
  }

  /// 가상 사진.
  Future<void> demoPhoto(String name) async {
    photo = await makeDemoPhoto(name);
    _notify();
  }

  void clearPhoto() {
    photo = null;
    _notify();
  }

  /// Clears only the measured position (the photo is kept).
  void clearPos() {
    _posGen++;
    pos = null;
    locError = null;
    locating = false;
    _notify();
  }

  void reset() {
    _posGen++;
    _photoGen++;
    pos = null;
    photo = null;
    locError = null;
    photoError = null;
    locating = false;
    busy = false;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// StepHead — 아이콘 원 | 제목 + 오른쪽 버튼 (wrapping under the title).
class StepHead extends StatelessWidget {
  const StepHead({
    super.key,
    required this.icon,
    required this.title,
    required this.actions,
  });
  final String icon;
  final String title;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconCircle(child: OreumIcon(icon, size: 18, color: k.fgMuted)),
        const SizedBox(width: 12),
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: OreumType.body
                        .weight(FontWeight.w700)
                        .copyWith(color: k.fg),
                  ),
                ),
                Wrap(spacing: 8, runSpacing: 8, children: actions),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Spinner + label inside a button.
Widget busyLabel(BuildContext context, String text) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    const Spinner(size: 14),
    const SizedBox(width: 6),
    Flexible(child: Text(text, overflow: TextOverflow.ellipsis)),
  ],
);

/// 측정 시각 — KST HH:MM.
String kstHm(int epochMs) {
  final w = Kst.wall(DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true));
  return '${w.hour.toString().padLeft(2, '0')}:${w.minute.toString().padLeft(2, '0')}';
}

/// The four measurement cells (인증 지점까지 · GPS 정확도 · 고도 · 측정 시각).
List<Widget> measureCells(
  BuildContext context,
  GeoPos pos, {
  int? dist,
  double? radius,
  double? reviewRadius,
}) {
  String? zone;
  if (dist != null && radius != null && reviewRadius != null) {
    zone = dist <= radius
        ? '반경 안'
        : dist <= reviewRadius
        ? '검토 범위'
        : '범위 밖';
  }
  return [
    ChStat(
      label: context.t('인증 지점까지'),
      value: dist == null ? '-' : distLabel(dist),
      sub: zone == null ? null : context.t(zone),
    ),
    ChStat(
      label: context.t('GPS 정확도'),
      value: '±${(pos.accuracy ?? 0).round()}m',
    ),
    ChStat(
      label: context.t('고도'),
      value: pos.altitude != null
          ? '${pos.altitude!.round()}m'
          : context.t('미제공'),
    ),
    ChStat(label: context.t('측정 시각'), value: kstHm(pos.time)),
  ];
}

/// Preview of the chosen photo + 촬영 시각 / 촬영 위치.
class PhotoPreview extends StatelessWidget {
  const PhotoPreview({
    super.key,
    required this.photo,
    required this.alt,
    this.distTo,
    this.wide = false,
  });
  final Evidence photo;
  final String alt;

  /// Point to show the EXIF distance to (CertPage).
  final ({double lat, double lon})? distTo;
  final bool wide;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final ex = photo.exif;
    final loc = ex?.lat != null && ex?.lon != null
        ? '${ex!.lat!.toStringAsFixed(5)}, ${ex.lon!.toStringAsFixed(5)}'
              '${distTo != null ? ' (${havM(ex.lat!, ex.lon!, distTo!.lat, distTo!.lon)}m)' : ''}'
        : context.t('없음');
    final dt = ex?.dateTime;
    final meta = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (label, value) in [
          ('촬영 시각', dt != null && dt.isNotEmpty ? dt : context.t('없음')),
          ('촬영 위치', loc),
        ])
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: context.t(label),
                  style: TextStyle(color: k.fgSubtle),
                ),
                TextSpan(text: ': $value'),
              ],
            ),
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
      ],
    );
    final image = Semantics(
      image: true,
      label: alt,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(
          photo.bytes,
          width: wide ? 160 : 128,
          height: wide ? 112 : 96,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => SizedBox(
            width: wide ? 160 : 128,
            height: wide ? 112 : 96,
            child: ColoredBox(color: k.fill),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          image,
          const SizedBox(width: 12),
          Expanded(child: meta),
        ],
      ),
    );
  }
}

/// CheckinBox — 위치 · 사진 두 단계 (ListCard 두 줄).
class CheckinBox extends StatelessWidget {
  const CheckinBox({
    super.key,
    required this.ck,
    required this.point,
    required this.demo,
    required this.title,
    required this.photoTitle,
    required this.photoHint,
    this.hideAltitude = false,
  });
  final CheckinController ck;
  final CertPoint? point;
  final bool demo;
  final String title, photoTitle, photoHint;

  /// 가상 위치의 고도는 지어낸 값이라 「미제공」으로 (bike).
  final bool hideAltitude;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: ck,
    builder: (context, _) {
      final k = context.tokens;
      final tr = context.translator;
      final pt = point;
      var pos = ck.pos;
      if (pos != null && hideAltitude && pos.demo) pos = pos.withoutAltitude();
      final dist = pos != null && pt != null
          ? havM(pos.lat, pos.lon, pt.lat, pt.lon)
          : null;
      final caption = OreumType.caption.copyWith(color: k.fgSubtle);
      return ListCard(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StepHead(
                  icon: 'map-pin',
                  title: title,
                  actions: [
                    OreumButton(
                      size: ButtonSize.sm,
                      variant: pos != null
                          ? ButtonVariant.secondary
                          : ButtonVariant.primary,
                      onPressed: ck.locating || pt == null
                          ? null
                          : () => ck.locate(pt, demo: demo),
                      child: ck.locating
                          ? busyLabel(context, context.t('측정 중…'))
                          : Text(
                              context.t(
                                pos != null
                                    ? '다시 측정'
                                    : demo
                                    ? '가상 위치'
                                    : '위치 측정',
                              ),
                            ),
                    ),
                  ],
                ),
                if (pt != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: '${context.t('인증 지점')}: '),
                          TextSpan(
                            text: translatePublicText(tr.fn, pt.name),
                            style: OreumType.caption
                                .weight(FontWeight.w600)
                                .copyWith(color: k.fgMuted),
                          ),
                          TextSpan(
                            text:
                                ' · ${context.t('반경 {r}m (검토 {rr}m)', {'r': pt.radius.round(), 'rr': pt.reviewRadius.round()})}'
                                '${pt.approx ? ' · ⚠ ${context.t('근사 좌표')}' : ''}',
                          ),
                        ],
                      ),
                      style: caption,
                    ),
                  ),
                if (ck.locError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        context.t(ck.locError!),
                        style: OreumType.caption.copyWith(color: k.danger),
                      ),
                    ),
                  ),
                if (pos != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: MeasureGrid(
                      children: measureCells(
                        context,
                        pos,
                        dist: dist,
                        radius: pt?.radius,
                        reviewRadius: pt?.reviewRadius,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StepHead(
                  icon: 'camera',
                  title: photoTitle,
                  actions: [
                    if (demo)
                      OreumButton(
                        size: ButtonSize.sm,
                        variant: ButtonVariant.secondary,
                        onPressed: () => ck.demoPhoto(pt?.name ?? ''),
                        child: Text(context.t('가상 사진')),
                      ),
                    OreumButton(
                      size: ButtonSize.sm,
                      variant: ck.photo != null
                          ? ButtonVariant.secondary
                          : ButtonVariant.primary,
                      onPressed: ck.busy ? null : ck.pickPhoto,
                      semanticLabel: photoTitle,
                      child: ck.busy
                          ? busyLabel(context, context.t('처리 중…'))
                          : Text(
                              context.t(ck.photo != null ? '다시 찍기' : '사진 선택'),
                            ),
                    ),
                  ],
                ),
                if (ck.photoError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      context.t(ck.photoError!),
                      style: OreumType.caption.copyWith(color: k.danger),
                    ),
                  ),
                if (ck.photo != null)
                  PhotoPreview(photo: ck.photo!, alt: context.t('사진 미리보기'))
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(photoHint, style: caption),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// Map frame (CH.map) — fill, ring, radius 16, fixed height.
class MapFrame extends StatelessWidget {
  const MapFrame({super.key, required this.height, required this.child});
  final double height;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: child,
    );
  }
}

/// Builds the base map. Tests replace it ([debugMapBuilder]) so no tiles
/// are fetched.
typedef MapBuilder =
    Widget Function({
      required OreumMapController controller,
      required List<Widget> layers,
      required String semanticLabel,
      void Function(LatLng)? onTap,
      void Function(LatLng)? onLongPress,
      LatLng initialCenter,
      double initialZoom,
    });

MapBuilder? debugMapBuilder;

Widget buildMap({
  required OreumMapController controller,
  required List<Widget> layers,
  required String semanticLabel,
  void Function(LatLng)? onTap,
  void Function(LatLng)? onLongPress,
  LatLng initialCenter = jejuCenter,
  double initialZoom = 10,
}) {
  final b = debugMapBuilder;
  if (b != null) {
    return b(
      controller: controller,
      layers: layers,
      semanticLabel: semanticLabel,
      onTap: onTap,
      onLongPress: onLongPress,
      initialCenter: initialCenter,
      initialZoom: initialZoom,
    );
  }
  return OreumMap(
    controller: controller,
    layers: layers,
    semanticLabel: semanticLabel,
    onTap: onTap,
    onLongPress: onLongPress,
    initialCenter: initialCenter,
    initialZoom: initialZoom,
    radius: 0,
  );
}

/// A dot marker (gmaps dot).
Marker dotMarker(
  LatLng p,
  Color fill, {
  double size = 14,
  String? title,
  double border = 2,
}) => Marker(
  point: p,
  width: size + 4,
  height: size + 4,
  child: Tooltip(
    message: title ?? '',
    child: Center(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: fill,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: border),
        ),
      ),
    ),
  ),
);

/// A label marker (gmaps label).
Marker labelMarker(LatLng p, String text) => Marker(
  point: p,
  width: 220,
  height: 44,
  alignment: Alignment.topCenter,
  child: Align(alignment: Alignment.bottomCenter, child: MapLabel(text)),
);

/// Radius circles (review dashed amber + inner coloured).
List<CircleMarker> radiusCircles(
  LatLng p, {
  required double radius,
  required double reviewRadius,
  required Color color,
  double fill = .2,
  double reviewFill = .04,
  double weight = 2,
}) => [
  CircleMarker(
    point: p,
    radius: reviewRadius,
    useRadiusInMeter: true,
    color: const Color(0xFFF59E0B).withValues(alpha: reviewFill),
    borderColor: const Color(0xFFF59E0B),
    borderStrokeWidth: 1,
  ),
  CircleMarker(
    point: p,
    radius: radius,
    useRadiusInMeter: true,
    color: color.withValues(alpha: fill),
    borderColor: color,
    borderStrokeWidth: weight,
  ),
];

/// ChallengeMap — 코스 선형 + 출발·도착 인증 반경 + 내 위치.
class ChallengeMap extends StatefulWidget {
  const ChallengeMap({super.key, this.course, this.lines, this.pos});
  final ChallengeCourse? course;
  final List<List<Pair>>? lines;
  final GeoPos? pos;
  @override
  State<ChallengeMap> createState() => _ChallengeMapState();
}

class _ChallengeMapState extends State<ChallengeMap> {
  final _c = OreumMapController();
  String _fitKey = '';

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.translator;
    final course = widget.course;
    final lines = widget.lines ?? const [];
    final pts = <LatLng>[];
    final polylines = <Polyline>[];
    final circles = <CircleMarker>[];
    final markers = <Marker>[];
    if (course != null) {
      final color = course.stage == 'zero'
          ? const Color(0xFF16A34A)
          : const Color(0xFFB45309);
      for (final l in lines) {
        if (l.length > 1) {
          polylines.add(
            Polyline(
              points: [for (final p in l) ll(p)],
              color: color.withValues(alpha: .85),
              strokeWidth: 4,
            ),
          );
        }
      }
      for (final (lbl, p, c) in [
        ('출발', course.start, const Color(0xFF2563EB)),
        ('도착', course.end, const Color(0xFFDC2626)),
      ]) {
        circles.addAll(
          radiusCircles(
            p.latLng,
            radius: p.radius,
            reviewRadius: p.reviewRadius,
            color: c,
          ),
        );
        markers.add(
          labelMarker(
            p.latLng,
            '${context.t(lbl)} · ${translatePublicText(tr.fn, p.name)}',
          ),
        );
        pts.add(p.latLng);
      }
      final pos = widget.pos;
      if (pos != null) {
        markers.add(
          dotMarker(
            pos.latLng,
            const Color(0xFF0F172A),
            title: context.t('내 위치'),
          ),
        );
        pts.add(pos.latLng);
      }
      for (final l in lines) {
        for (final p in l) {
          pts.add(ll(p));
        }
      }
      final key = '${course.id}|${lines.length}|${pos?.lat}|${pos?.lon}';
      if (key != _fitKey) {
        _fitKey = key;
        _c.fit(pts, padding: 30, maxZoom: 15);
      }
    }
    return buildMap(
      controller: _c,
      semanticLabel: context.t('0 to 1947 챌린지 코스와 인증 지점 지도'),
      initialCenter: const LatLng(33.37, 126.55),
      layers: [
        PolylineLayer(polylines: polylines),
        CircleLayer(circles: circles),
        MarkerLayer(markers: markers),
      ],
    );
  }
}

/// CertMap — 인증 지점(반경·검토 범위)과 내 위치.
class CertMap extends StatefulWidget {
  const CertMap({
    super.key,
    required this.targets,
    required this.targetId,
    this.pos,
  });
  final List<CertTarget>? targets;
  final String targetId;
  final GeoPos? pos;
  @override
  State<CertMap> createState() => _CertMapState();
}

class _CertMapState extends State<CertMap> {
  final _c = OreumMapController();
  String _fitKey = '';

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final circles = <CircleMarker>[];
    final markers = <Marker>[];
    final pts = <LatLng>[];
    final targets = widget.targets;
    if (targets != null) {
      for (final x in targets) {
        final on = x.id == widget.targetId;
        final p = LatLng(x.lat, x.lon);
        circles.addAll(
          radiusCircles(
            p,
            radius: x.radius,
            reviewRadius: x.reviewRadius,
            color: const Color(0xFF059669),
            fill: on ? .2 : .05,
            reviewFill: on ? .08 : .02,
            weight: on ? 2 : 1,
          ),
        );
        if (on) {
          markers.add(labelMarker(p, context.t(x.name)));
          pts.add(p);
        }
      }
      final pos = widget.pos;
      if (pos != null) {
        circles.add(
          CircleMarker(
            point: pos.latLng,
            radius: math.max(pos.accuracy ?? 0, 5),
            useRadiusInMeter: true,
            color: const Color(0xFF2563EB).withValues(alpha: .15),
            borderColor: const Color(0xFF2563EB),
            borderStrokeWidth: 1,
          ),
        );
        markers.add(
          dotMarker(
            pos.latLng,
            const Color(0xFF2563EB),
            title: context.t('내 위치'),
          ),
        );
        pts.add(pos.latLng);
      }
      final key =
          '${widget.targetId}|${pos?.lat}|${pos?.lon}|${targets.length}';
      if (key != _fitKey && pts.isNotEmpty) {
        _fitKey = key;
        _c.fit(pts, padding: 40, maxZoom: 16, singleZoom: 16);
      }
    }
    return buildMap(
      controller: _c,
      semanticLabel: context.t('인증 지점과 내 위치 지도'),
      initialCenter: const LatLng(33.37, 126.52),
      initialZoom: 12,
      layers: [
        CircleLayer(circles: circles),
        MarkerLayer(markers: markers),
      ],
    );
  }
}
