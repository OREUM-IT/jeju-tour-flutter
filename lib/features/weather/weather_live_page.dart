import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/api/api_exception.dart';
import '../../data/kma_client.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/course_place.dart' show LatLon;
import '../../models/kma.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/map/oreum_map.dart';
import '../../ui/page_scroll.dart';
import '../../ui/selection.dart';
import '../../ui/wx_credit_widget.dart';
import 'kma_stations.dart';
import 'weather_format.dart';
import 'weather_live_map.dart';

/// Device position source — replaced in tests.
abstract class WeatherLocator {
  Future<PickPos> current();
  Stream<PickPos> watch();
}

/// Location failure kinds (GeolocationPositionError codes 1 · 3 · other).
enum LocateError { denied, timeout, unavailable }

class LocateException implements Exception {
  const LocateException(this.kind);
  final LocateError kind;
}

class GeolocatorWeatherLocator implements WeatherLocator {
  const GeolocatorWeatherLocator();

  static PickPos _pos(Position g) =>
      PickPos(g.latitude, g.longitude, PickSrc.gps, accuracy: g.accuracy);

  Future<void> _ready() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocateException(LocateError.unavailable);
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    if (p == LocationPermission.denied ||
        p == LocationPermission.deniedForever) {
      throw const LocateException(LocateError.denied);
    }
  }

  @override
  Future<PickPos> current() async {
    await _ready();
    try {
      return _pos(
        await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        ),
      );
    } on TimeoutException {
      throw const LocateException(LocateError.timeout);
    } on PermissionDeniedException {
      throw const LocateException(LocateError.denied);
    } catch (_) {
      throw const LocateException(LocateError.unavailable);
    }
  }

  @override
  Stream<PickPos> watch() async* {
    await _ready();
    yield* Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    ).map(_pos);
  }
}

String _errText(Object e) => e is ApiException ? e.message : '$e';

/// 실시간 기상 (WeatherLivePage.tsx) — 초단기실황·초단기예보 at the chosen
/// point corrected to its elevation, Hallasan AWS stations, warnings and the
/// map. Refreshes every 5 minutes while open.
class WeatherLivePage extends ConsumerStatefulWidget {
  const WeatherLivePage({super.key, this.locator});
  final WeatherLocator? locator;

  @override
  ConsumerState<WeatherLivePage> createState() => _WeatherLivePageState();
}

class _WeatherLivePageState extends ConsumerState<WeatherLivePage> {
  late final KmaClient _kma = ref.read(kmaClientProvider);
  late final WeatherLocator _locator =
      widget.locator ?? const GeolocatorWeatherLocator();
  final _map = OreumMapController();

  KmaStatus? _status;
  PickPos? _pos;
  KmaNow? _now;
  String? _nowErr;
  bool _nowBusy = false;
  KmaAws? _aws;
  String? _awsErr;
  KmaWarnings? _warn;
  bool _warnErr = false;
  String? _locMsg;
  bool _follow = false;
  KmaAwsStation? _picked;
  int _nowReq = 0;
  PickPos? _lastPos;
  StreamSubscription<PickPos>? _watch;
  VisibleTicker? _ticker;

  bool? get _configured => _status?.configured;

  @override
  void initState() {
    super.initState();
    _kma
        .status()
        .then((s) {
          if (!mounted) return;
          setState(() => _status = s);
          if (s.configured) {
            _loadShared();
            _ticker = VisibleTicker(() {
              _loadShared(true);
              final p = _pos;
              if (p != null) _loadNow(p, true);
            });
          }
        })
        .catchError((Object _) {});
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _watch?.cancel();
    _map.dispose();
    super.dispose();
  }

  Future<void> _loadNow(PickPos p, [bool refresh = false]) async {
    final req = ++_nowReq;
    setState(() {
      _nowBusy = true;
      _nowErr = null;
    });
    try {
      final r = await _kma.now(p.lat, p.lon, refresh: refresh);
      if (mounted && req == _nowReq) setState(() => _now = r);
    } catch (e) {
      if (mounted && req == _nowReq) setState(() => _nowErr = _errText(e));
    } finally {
      if (mounted && req == _nowReq) setState(() => _nowBusy = false);
    }
  }

  Future<void> _loadShared([bool refresh = false]) async {
    try {
      final a = await _kma.aws(refresh: refresh);
      if (mounted) {
        setState(() {
          _aws = a;
          _awsErr = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _awsErr = _errText(e));
    }
    try {
      final w = await _kma.warnings(refresh: refresh);
      if (mounted) {
        setState(() {
          _warn = w;
          _warnErr = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _warnErr = true);
    }
  }

  void _refresh() {
    _loadShared(true);
    final p = _pos;
    if (p != null) _loadNow(p, true);
  }

  /// A new point never keeps the previous point's values, except a GPS
  /// update within 1 km while following.
  void _setPosition(PickPos p, {bool keep = false}) {
    if (!JejuBox.contains(p.lat, p.lon)) {
      setState(() => _locMsg = JejuBox.message);
      return;
    }
    final prev = _lastPos;
    _lastPos = p;
    setState(() {
      _locMsg = null;
      _pos = p;
      _picked = null;
      if (!(keep &&
          prev?.src == PickSrc.gps &&
          distKm(LatLon(prev!.lat, prev.lon), LatLon(p.lat, p.lon)) < 1)) {
        _now = null;
      }
    });
    _loadNow(p);
  }

  String _geoMessage(LocateError? e) => switch (e) {
    LocateError.denied =>
      '브라우저가 위치 권한을 막았습니다. 주소창의 위치 아이콘에서 허용하거나 지도를 눌러 지점을 고르세요.',
    LocateError.timeout => '위치 응답이 늦습니다. 다시 누르거나 지도를 눌러 지점을 고르세요.',
    _ => '위치를 가져올 수 없습니다 (HTTPS·권한 필요). 지도를 눌러 지점을 고르세요.',
  };

  Future<void> _locate() async {
    setState(() => _locMsg = '위치 확인 중…');
    try {
      final p = await _locator.current();
      if (!mounted) return;
      setState(() => _locMsg = null);
      _setPosition(p);
    } on LocateException catch (e) {
      if (mounted) setState(() => _locMsg = _geoMessage(e.kind));
    } catch (_) {
      if (mounted) setState(() => _locMsg = _geoMessage(null));
    }
  }

  void _setFollow(bool on) {
    setState(() => _follow = on);
    _watch?.cancel();
    _watch = null;
    if (!on) return;
    _watch = _locator.watch().listen(
      (p) => _setPosition(p, keep: true),
      onError: (Object e) {
        if (mounted) {
          setState(
            () => _locMsg = _geoMessage(e is LocateException ? e.kind : null),
          );
        }
      },
    );
  }

  List<KmaAwsStation> get _stations => _aws?.stations ?? const [];

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final screen = context.screen;
    final configured = _configured;
    final disabled = configured == false;
    final stations = _stations;
    final map = SizedBox(
      height: 560,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: k.line),
        ),
        child: WeatherLiveMap(
          controller: _map,
          stations: stations,
          pos: _pos,
          point: _now == null
              ? null
              : LatLng(
                  asDoublePoint(_now!.point['lat']),
                  asDoublePoint(_now!.point['lon']),
                ),
          mountain: mountainStns,
          onPick: (lat, lon) => _setPosition(PickPos(lat, lon, PickSrc.pick)),
          onStation: (s) => setState(() => _picked = s),
        ),
      ),
    );
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _pointSection(context),
        const SizedBox(height: 40),
        _warningSection(context),
        const SizedBox(height: 40),
        _awsSection(context),
        if (_picked != null) ...[
          const SizedBox(height: 40),
          _stationSection(context, _picked!),
        ],
      ],
    );
    return PageScroll(
      padding: const EdgeInsets.only(top: 32, bottom: 48),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 16,
          runSpacing: 12,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 768),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(t('실시간 기상'), style: UiText.sectionTitle(k)),
                  const SizedBox(height: 4),
                  Text(
                    t(
                      '기상청 API허브 초단기실황·초단기예보를 내 위치 고도로 보정하고, 한라산 AWS 관측소 값과 특보를 위성 지도에 함께 보여 줍니다. 공식 예보·경보는 기상청 안내를 따르세요.',
                    ),
                    style: UiText.desc(k),
                  ),
                ],
              ),
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                OreumButton.icon(
                  onPressed: disabled ? null : _locate,
                  icon: 'navigation',
                  child: Text(t('내 위치 기상')),
                ),
                _FollowBox(
                  value: _follow,
                  label: t('따라가기'),
                  onChanged: disabled ? null : _setFollow,
                ),
                OreumButton.icon(
                  onPressed: disabled ? null : _refresh,
                  icon: 'refresh',
                  variant: ButtonVariant.secondary,
                  size: ButtonSize.sm,
                  child: Text(t('새로고침')),
                ),
              ],
            ),
          ],
        ),
        if (disabled) ...[const SizedBox(height: 20), _keyMissing(context)],
        const SizedBox(height: 20),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 8,
          runSpacing: 2,
          children: [
            Text(
              t('바로 조회:'),
              style: OreumType.caption
                  .weight(FontWeight.w600)
                  .copyWith(color: k.fgMuted),
            ),
            Text(
              t('지도를 누르면 그 지점을 조회합니다'),
              style: OreumType.caption.copyWith(color: k.fgSubtle),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in weatherPresets)
              OreumChip(
                label: t(p.name),
                leading: OreumIcon('map-pin', size: 16, color: k.fgSubtle),
                onPressed: () =>
                    _setPosition(PickPos(p.lat, p.lon, PickSrc.preset)),
              ),
          ],
        ),
        if (_locMsg != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                t(_locMsg!),
                key: const ValueKey('wx-loc-msg'),
                style: OreumType.caption.copyWith(color: k.danger),
              ),
            ),
          ),
        const SizedBox(height: 20),
        if (screen.lg)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: map),
              const SizedBox(width: 24),
              SizedBox(width: 400, child: side),
            ],
          )
        else ...[
          map,
          const SizedBox(height: 24),
          side,
        ],
      ],
    );
  }

  Widget _keyMissing(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final note = _status?.note ?? '';
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: k.warningWeak,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: OreumIcon('alert', size: 20, color: k.warning),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: OreumType.label.copyWith(color: k.warning),
                  children: [
                    TextSpan(
                      text: t('기상청 API허브 키가 없습니다.'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(
                      text:
                          ' ${note.isNotEmpty ? t(note) : ''} — ${t('지도는 볼 수 있지만 관측·예보는 키를 넣은 뒤 표시됩니다.')}',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 지점 기상 ──────────────────────────────────────────────────────────

  Widget _pointSection(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final pos = _pos;
    final now = _now;
    return Section(
      level: 3,
      title: pos?.src == PickSrc.gps
          ? t('내 위치 기상')
          : pos != null
          ? t('조회 지점 기상')
          : t('지점 기상'),
      action: _nowBusy ? Spinner(color: k.fgSubtle) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (pos == null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              decoration: BoxDecoration(
                color: k.fillWeak,
                borderRadius: BorderRadius.circular(16),
                border: lineRing(k),
              ),
              child: Text(
                t('"내 위치 기상"을 누르거나 지도·바로 조회 버튼으로 지점을 고르세요.'),
                textAlign: TextAlign.center,
                style: OreumType.label.copyWith(color: k.fgSubtle),
              ),
            ),
          if (_nowErr != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: InlineNotice(t(_nowErr!)),
            ),
          if (pos != null && now != null) _pointBody(context, pos, now),
        ],
      ),
    );
  }

  Widget _pointBody(BuildContext context, PickPos pos, KmaNow now) {
    final k = context.tokens;
    final t = context.t;
    final nc = now.ncst;
    final d = now.derived;
    final hours = now.hours;
    final point = now.point;
    final caption = OreumType.caption.copyWith(color: k.fgMuted);
    final tab = const [FontFeature.tabularFigures()];
    final nearAws = nearMountainAws(
      LatLon(pos.lat, pos.lon),
      d?.elev,
      _stations,
      mountainStns,
    );
    final next = hours.isEmpty ? null : hours.first;
    final sixSum = hours.isEmpty
        ? null
        : hours.fold<double>(0, (a, h) => a + h.rn1Mm);
    String elev(double? v) => v == null ? '–' : '${_int(v)} m';
    final children = <Widget>[
      Text(
        '${pos.lat.toStringAsFixed(4)}, ${pos.lon.toStringAsFixed(4)}'
        '${pos.accuracy != null && pos.accuracy! > 0 ? ' · GPS ±${pos.accuracy!.round()} m' : ''}'
        ' · ${t('고도')} ${elev(d?.elev)} · ${t('5 km 격자점')} (${point['nx']},${point['ny']})'
        '${d?.pointElev != null ? ', ${t('점 고도 {n} m', {'n': _int(d!.pointElev!)})}' : ''}',
        style: OreumType.caption.copyWith(color: k.fgSubtle, fontFeatures: tab),
      ),
    ];
    if (nc != null) {
      final ncstShown =
          [nc.t1h, nc.rn1, nc.wsd, nc.reh].any((v) => v != null) ||
          (nc.pty ?? 0) != 0 ||
          d?.basis == '실황';
      children.add(
        _TileGrid(
          tiles: [
            _Tile(
              label: t('기온 (실황)'),
              value: fmt(nc.t1h, 1),
              unit: '℃',
              sub: d != null ? t('보정 {t}℃', {'t': fmt(d.cellT, 1)}) : null,
              tone: BadgeTone.blue,
            ),
            _Tile(
              label: t('1시간 강수'),
              value: fmt(nc.rn1, 1),
              unit: 'mm',
              sub: (nc.pty ?? 0) != 0
                  ? t(ptyLabel[nc.pty] ?? '')
                  : t(rainLabel(nc.rn1)),
              tone: rainTone(nc.rn1),
            ),
            _Tile(
              label: t('바람'),
              value: fmt(nc.wsd, 1),
              unit: 'm/s',
              sub: t('{dir}풍', {'dir': windName(nc.vec, t)}),
            ),
            _Tile(
              label: t('습도'),
              value: fmt(nc.reh, 0),
              unit: '%',
              sub: d?.td != null ? t('이슬점 {t}℃', {'t': fmt(d!.td, 1)}) : null,
            ),
          ],
          credit: WxCredit(
            spec: wxSpec(
              [
                if (ncstShown) KmaProduct.ncst,
                if (d != null && d.basis != '실황') KmaProduct.ufcst,
              ],
              const [],
              d != null
                  ? [WxHow.elev, if (d.td != null) WxHow.derive]
                  : const [],
            ),
          ),
        ),
      );
    } else {
      children.add(
        Text(
          '${t('실황 자료 없음')}${now.errors.isNotEmpty ? ' (${now.errors.join(' · ')})' : ''}',
          style: OreumType.label.copyWith(color: k.fgSubtle),
        ),
      );
    }
    if (d != null) {
      final b = OreumType.caption.weight(FontWeight.w700).copyWith(color: k.fg);
      final sub = OreumType.caption.copyWith(color: k.fgSubtle);
      final dzText = '${d.dz >= 0 ? '+' : ''}${_int(d.dz)}';
      final diff = nearAws == null ? null : (d.cellT - nearAws.atElev).abs();
      children.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: lineRing(k),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t('고도 보정 ({basis}, 격자점 고도 대비 {dz} m · 감률 6.5 ℃/km)', {
                  'basis': d.basis ?? '',
                  'dz': dzText,
                }),
                style: OreumType.micro
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fgSubtle),
              ),
              const SizedBox(height: 6),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 4,
                children: [
                  Text.rich(
                    TextSpan(
                      style: caption,
                      children: [
                        TextSpan(text: '${t('체감')} '),
                        TextSpan(text: '${fmt(d.apparent, 1)}℃', style: b),
                        TextSpan(
                          text:
                              ' (${d.apparentDiff >= 0 ? '+' : ''}${d.apparentDiff.toStringAsFixed(1)}, ${d.formula})',
                          style: sub,
                        ),
                      ],
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      style: caption,
                      children: [
                        TextSpan(text: '${t('기온−이슬점')} '),
                        TextSpan(text: '${fmt(d.dewdep, 1)}℃', style: b),
                      ],
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      style: caption,
                      children: [
                        TextSpan(text: '${t('운고(LCL)')} '),
                        TextSpan(
                          text: d.lclAlt == null ? '–' : '${_int(d.lclAlt!)} m',
                          style: b,
                        ),
                      ],
                    ),
                  ),
                  if (d.fogPossible)
                    OreumBadge(
                      d.inCloud ? t('구름 속 · 운무 가능') : t('운무 가능'),
                      tone: BadgeTone.amber,
                    ),
                ],
              ),
              if (nearAws != null) ...[
                const SizedBox(height: 8),
                Divider(height: 1, thickness: 1, color: k.line),
                const SizedBox(height: 8),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text.rich(
                      TextSpan(
                        style: caption,
                        children: [
                          TextSpan(text: '${t('가까운 산지 AWS 실측')} '),
                          TextSpan(
                            text:
                                '${t(nearAws.station.name)} ${fmt(nearAws.ta, 1)}℃',
                            style: b,
                          ),
                          TextSpan(
                            text:
                                ' (${nearAws.km.toStringAsFixed(1)} km · ${nearAws.station.elev.round()} m)',
                            style: sub,
                          ),
                        ],
                      ),
                    ),
                    Text.rich(
                      TextSpan(
                        style: caption,
                        children: [
                          TextSpan(text: '${t('이 고도 환산')} '),
                          TextSpan(
                            text: '${fmt(nearAws.atElev, 1)}℃',
                            style: b,
                          ),
                        ],
                      ),
                    ),
                    if (diff != null && diff >= 1)
                      OreumBadge(
                        t('격자 보정값과 {n}℃ 차이 — 실측을 우선하세요', {'n': fmt(diff, 1)}),
                        tone: BadgeTone.amber,
                      ),
                  ],
                ),
              ],
              WxCredit(
                margin: const EdgeInsets.only(top: 8),
                spec: wxSpec(
                  [
                    d.basis == '실황' ? KmaProduct.ncst : KmaProduct.ufcst,
                    if (nearAws != null) KmaProduct.aws,
                  ],
                  const [],
                  const [WxHow.elev, WxHow.derive],
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (hours.isNotEmpty) {
      children.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: lineRing(k),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 12,
                runSpacing: 2,
                children: [
                  Text(
                    t('초단기예보 6시간'),
                    style: OreumType.caption
                        .weight(FontWeight.w700)
                        .copyWith(color: k.fg),
                  ),
                  Text.rich(
                    TextSpan(
                      style: OreumType.caption.copyWith(color: k.fgSubtle),
                      children: [
                        TextSpan(
                          text:
                              '${t('발표')} ${kstLabel(now.fcstBase)} · ${t('합계')} ',
                        ),
                        TextSpan(
                          text: '${fmt(sixSum, 1)} mm',
                          style: TextStyle(
                            color: k.fg,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (next != null)
                          TextSpan(
                            text:
                                ' · ${t('다음')} ${hourLabel(next.time, t)} ${t(ptyLabel[next.pty ?? 0] ?? '')}'
                                '${next.sky != null && next.sky != 0 ? ' · ${t(skyCodeLabel[next.sky] ?? '')}' : ''}',
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              _ForecastBars(hours: hours),
              const SizedBox(height: 8),
              Text(
                t("막대 = 1시간 강수(mm, '1mm 미만' = 0.5) · 위 숫자 = 기온"),
                style: OreumType.micro.copyWith(color: k.fgSubtle),
              ),
              WxCredit(
                margin: const EdgeInsets.only(top: 4),
                spec: wxSpec(
                  const [KmaProduct.ufcst],
                  const [],
                  const [WxHow.rainMm],
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      children.add(
        Text(t('초단기예보 없음'), style: OreumType.label.copyWith(color: k.fgSubtle)),
      );
    }
    final nearest = _nearest(pos);
    if (nearest.isNotEmpty) {
      children.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              t('가까운 관측소'),
              style: OreumType.caption
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
            const SizedBox(height: 8),
            ListCard(
              children: [
                for (final (s, km) in nearest)
                  ListRow(
                    onTap: () => setState(() => _picked = s),
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                style: OreumType.label
                                    .weight(FontWeight.w600)
                                    .copyWith(color: k.fg),
                                children: [
                                  TextSpan(text: '${t(s.name)} '),
                                  TextSpan(
                                    text:
                                        '${km.toStringAsFixed(1)} km · ${s.elev.round()} m',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w400,
                                      color: k.fgSubtle,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${fmt(s.obs?.ta, 1, '℃')} · 1h ${fmt(s.obs?.rn60, 1, ' mm')} · ${fmt(s.obs?.ws10, 1, ' m/s')}',
                              style: OreumType.caption.copyWith(
                                color: k.fgMuted,
                                fontFeatures: tab,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OreumIcon('chevron-right', size: 16, color: k.fgSubtle),
                    ],
                  ),
              ],
            ),
            if (nearest.any((e) => hasObsValue(e.$1.obs)))
              WxCredit(spec: kmaAwsSpec),
          ],
        ),
      );
    }
    children.add(
      Text(
        t('실황 {base} 기준 · 조회 {at} · 5 km 격자점 값을 고도만 보정한 분석값', {
          'base': kstLabel(nc?.base),
          'at': kstTimeLabel(now.fetchedAt, context.appLocale),
        }),
        style: OreumType.micro.copyWith(color: k.fgSubtle),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 16),
          children[i],
        ],
      ],
    );
  }

  List<(KmaAwsStation, double)> _nearest(PickPos pos) {
    final list = [
      for (final s in _stations)
        if (s.obs != null)
          (s, distKm(LatLon(pos.lat, pos.lon), LatLon(s.lat, s.lon))),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return list.take(3).toList();
  }

  // ── 제주 기상특보 ──────────────────────────────────────────────────────

  Widget _warningSection(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final w = _warn;
    final subtle = OreumType.label.copyWith(color: k.fgSubtle);
    final List<Widget> items;
    if (w == null && !_warnErr) {
      items = [
        Text(_configured == false ? t('키 없음') : t('확인 중…'), style: subtle),
      ];
    } else if (w != null && w.status == 'ok') {
      items = w.jeju.isEmpty
          ? [
              OreumBadge(
                t('제주 특보 없음'),
                tone: BadgeTone.green,
                leading: OreumIcon(
                  'check',
                  size: 14,
                  strokeWidth: 2.6,
                  color: k.success,
                ),
              ),
            ]
          : [
              for (final x in w.jeju)
                OreumBadge(
                  '${x.region != null && x.region!.isNotEmpty ? '${t(x.region!)} ' : ''}${t(x.warning ?? '')} ${t(x.level ?? '')}',
                  tone: x.level == '경보' ? BadgeTone.red : BadgeTone.amber,
                ),
            ];
    } else {
      final status = w?.status;
      items = [
        Text(
          status == 'not_authorized'
              ? t('특보 API 활용신청 필요')
              // no_key etc.: the server's message ('KMA_API_KEY 없음'), as the
              // web. error / failed fetch: the fixed note, then the server's
              // message with the last list time and the warnings then in force.
              : w != null && status != 'error' && w.message.isNotEmpty
              ? t(w.message)
              : [
                  t('특보 조회 불가 — 특보 없음과 다릅니다.'),
                  if (w != null && w.message.isNotEmpty) t(w.message),
                ].join(' '),
          style: subtle,
        ),
      ];
    }
    return Section(
      level: 3,
      title: t('제주 기상특보'),
      meta: w == null ? null : kstTimeLabel(w.checkedAt, context.appLocale),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(spacing: 6, runSpacing: 6, children: items),
          if (w?.status == 'ok')
            WxCredit(
              margin: const EdgeInsets.only(top: 8),
              spec: wxSpec(const [KmaProduct.warning]),
            ),
        ],
      ),
    );
  }

  // ── 한라산 관측소 ──────────────────────────────────────────────────────

  Widget _awsSection(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final aws = _aws;
    final mtn = [
      for (final id in mountainStns)
        ..._stations.where((s) => s.stn == id).take(1),
    ];
    final tab = const [FontFeature.tabularFigures()];
    return Section(
      level: 3,
      title: t('한라산 관측소 (AWS)'),
      meta: aws?.tm != null
          ? t('관측 {time}', {'time': kstLabel(aws!.tm)})
          : _awsErr ?? aws?.error,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_awsErr != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InlineNotice(t(_awsErr!)),
            ),
          if (mtn.isEmpty && _awsErr == null)
            Text(
              _configured == false ? t('키 없음') : t('불러오는 중…'),
              style: OreumType.label.copyWith(color: k.fgSubtle),
            ),
          if (mtn.isNotEmpty)
            ListCard(
              children: [
                for (final s in mtn)
                  ListRow(
                    onTap: () => setState(() => _picked = s),
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tempColor(s.obs?.ta),
                        ),
                      ),
                      SizedBox(
                        width: 100,
                        child: Text(
                          t(s.name),
                          style: OreumType.label
                              .weight(FontWeight.w600)
                              .copyWith(color: k.fg),
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        child: Text(
                          '${s.elev.round()} m',
                          style: OreumType.caption.copyWith(
                            color: k.fgSubtle,
                            fontFeatures: tab,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          s.obs == null
                              ? t('관측 없음')
                              : '${fmt(s.obs!.ta, 1, '℃')} · 1h ${fmt(s.obs!.rn60, 1, ' mm')} · ${windName(s.obs!.wd10, t)} ${fmt(s.obs!.ws10, 1, ' m/s')}'
                                    '${s.obs!.wsGust != null && s.obs!.wsGust! >= 10 ? ' (${t('돌풍')} ${fmt(s.obs!.wsGust, 0)})' : ''}'
                                    ' · ${fmt(s.obs!.hm, 0, '%')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OreumType.caption.copyWith(
                            color: s.obs == null ? k.fgSubtle : k.fgMuted,
                            fontFeatures: tab,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          if (mtn.any((s) => hasObsValue(s.obs))) WxCredit(spec: kmaAwsSpec),
        ],
      ),
    );
  }

  Widget _stationSection(BuildContext context, KmaAwsStation s) {
    final k = context.tokens;
    final t = context.t;
    final o = s.obs;
    final tab = const [FontFeature.tabularFigures()];
    Widget cell(String label, String value, [String? extra]) => Container(
      color: k.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Text.rich(
        TextSpan(
          style: OreumType.caption.copyWith(color: k.fgSubtle),
          children: [
            TextSpan(text: '$label\n'),
            TextSpan(
              text: value,
              style: TextStyle(
                color: k.fg,
                fontWeight: FontWeight.w700,
                fontFeatures: tab,
              ),
            ),
            if (extra != null) TextSpan(text: extra),
          ],
        ),
      ),
    );
    return Section(
      level: 3,
      title: t(s.name),
      meta: '${s.kind} ${s.stn} · ${s.elev.round()} m',
      action: OreumTextButton(
        onPressed: () => setState(() => _picked = null),
        label: t('닫기'),
        icon: null,
      ),
      child: o == null
          ? Text(
              t('이 시각 관측값이 없습니다.'),
              style: OreumType.label.copyWith(color: k.fgSubtle),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                LayoutBuilder(
                  builder: (context, c) {
                    final cols = context.screen.sm ? 3 : 2;
                    final w = (c.maxWidth - 2 - (cols - 1)) / cols;
                    final cells = [
                      cell(
                        t('기온 / 이슬점'),
                        '${fmt(o.ta, 1)} / ${fmt(o.td, 1)} ℃',
                      ),
                      cell(t('습도'), fmt(o.hm, 0, ' %')),
                      cell(
                        t('바람 (10분)'),
                        '${windName(o.wd10, t)} ${fmt(o.ws10, 1, ' m/s')}',
                        o.wsGust != null
                            ? ' ${t('돌풍')} ${fmt(o.wsGust, 1)}'
                            : null,
                      ),
                      cell(
                        t('강수 15분 / 1시간'),
                        '${fmt(o.rn15, 1)} / ${fmt(o.rn60, 1)} mm',
                      ),
                      cell(
                        t('강수 12시간 / 일'),
                        '${fmt(o.rn12h, 1)} / ${fmt(o.rnDay, 1)} mm',
                      ),
                      cell(
                        t('기압 (현지 / 해면)'),
                        '${fmt(o.pa, 1)} / ${fmt(o.ps, 1)} hPa',
                      ),
                    ];
                    return Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: k.line,
                        borderRadius: BorderRadius.circular(16),
                        border: lineRing(k),
                      ),
                      child: Wrap(
                        spacing: 1,
                        runSpacing: 1,
                        children: [
                          for (final c in cells)
                            SizedBox(width: w.floorToDouble(), child: c),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                Wrap(
                  children: [
                    Text(
                      t('관측 {time} · 강수감지 {yn}', {
                        'time': kstLabel(o.tm),
                        'yn': o.raining == null
                            ? '–'
                            : o.raining!
                            ? t('있음')
                            : t('없음'),
                      }),
                      style: OreumType.micro.copyWith(color: k.fgMuted),
                    ),
                    WxCredit(
                      variant: WxCreditVariant.inline,
                      spec: hasObsValue(o) ? kmaAwsSpec : null,
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

double asDoublePoint(Object? v) => v is num ? v.toDouble() : double.nan;

String _int(double v) =>
    v == v.truncateToDouble() ? v.toInt().toString() : v.toString();

class _Tile {
  const _Tile({
    required this.label,
    required this.value,
    required this.unit,
    this.sub,
    this.tone = BadgeTone.slate,
  });
  final String label, value, unit;
  final String? sub;
  final BadgeTone tone;
}

/// grid-cols-2 sm:grid-cols-4 lg:grid-cols-2 with the credit spanning all.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles, required this.credit});
  final List<_Tile> tiles;
  final Widget credit;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final screen = context.screen;
    final cols = screen.sm && !screen.lg ? 4 : 2;
    return LayoutBuilder(
      builder: (context, c) {
        final w = ((c.maxWidth - 8 * (cols - 1)) / cols).floorToDouble();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final x in tiles)
                  Container(
                    width: w,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: k.fill,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          x.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OreumType.caption
                              .weight(FontWeight.w500)
                              .copyWith(color: k.fgMuted),
                        ),
                        const SizedBox(height: 2),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: x.value,
                                style: OreumType.body
                                    .weight(FontWeight.w700)
                                    .copyWith(
                                      fontSize: 22,
                                      height: 1.25,
                                      color: k.fg,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                              TextSpan(
                                text: ' ${x.unit}',
                                style: OreumType.micro
                                    .weight(FontWeight.w500)
                                    .copyWith(color: k.fgSubtle),
                              ),
                            ],
                          ),
                        ),
                        if (x.sub != null) ...[
                          const SizedBox(height: 6),
                          OreumBadge(x.sub!, tone: x.tone),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
            credit,
          ],
        );
      },
    );
  }
}

/// ForecastBars — 6 hourly rain bars (max 40 px) with temperature above.
class _ForecastBars extends StatelessWidget {
  const _ForecastBars({required this.hours});
  final List<KmaFcstHour> hours;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    var mx = 1.0;
    for (final h in hours) {
      if (h.rn1Mm > mx) mx = h.rn1Mm;
    }
    final tab = const [FontFeature.tabularFigures()];
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < hours.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Tooltip(
                message:
                    '${hourLabel(hours[i].time, t)} ${hours[i].rn1.isNotEmpty ? hours[i].rn1 : t('강수없음')} · ${t(ptyLabel[hours[i].pty ?? 0] ?? '')} · ${fmt(hours[i].t1h, 0, '℃')} · ${fmt(hours[i].wsd, 0, ' m/s')}',
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      hours[i].t1h == null
                          ? '–'
                          : '${(hours[i].t1h! + 0.5).floor()}°',
                      style: OreumType.micro
                          .weight(FontWeight.w600)
                          .copyWith(color: k.fg, fontFeatures: tab),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      height: (40 * hours[i].rn1Mm / mx).roundToDouble().clamp(
                        3,
                        40,
                      ),
                      decoration: BoxDecoration(
                        color: hours[i].rn1Mm > 0 ? k.primaryBright : k.line,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hourLabel(hours[i].time, t),
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 11,
                        color: k.fgSubtle,
                        fontFeatures: tab,
                      ),
                    ),
                    Text(
                      hours[i].rn1Mm > 0
                          ? (hours[i].rn1Mm < 1
                                ? hours[i].rn1Mm.toStringAsFixed(1)
                                : '${(hours[i].rn1Mm + 0.5).floor()}')
                          : '0',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: hours[i].rn1Mm > 0
                            ? k.textPrimary
                            : k.fgDisabled,
                        fontFeatures: tab,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FollowBox extends StatelessWidget {
  const _FollowBox({
    required this.value,
    required this.label,
    required this.onChanged,
  });
  final bool value;
  final String label;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return MergeSemantics(
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: value,
                  onChanged: onChanged == null
                      ? null
                      : (v) => onChanged!(v ?? false),
                  activeColor: k.primary,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const SizedBox(width: 8),
              Text(label, style: OreumType.label.copyWith(color: k.fgMuted)),
            ],
          ),
        ),
      ),
    );
  }
}
