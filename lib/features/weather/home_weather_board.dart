import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../core/cache/memo_store.dart';
import '../../core/kst.dart';
import '../../data/kma_client.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/course_place.dart' show LatLon;
import '../../models/json.dart';
import '../../models/kma.dart';
import '../../models/weather.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/common.dart' show openLink;
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/wx_credit_widget.dart';
import 'home_weather_regions.dart';
import 'jeju_relief.dart';
import 'kma_resource.dart';
import 'kma_stations.dart';
import 'local_weather.dart';
import 'local_weather_symbol.dart';
import 'regional_forecast.dart';
import 'weather_format.dart';

const _groups = {
  StationGroup.coast: '해안·도서',
  StationGroup.inland: '중산간',
  StationGroup.mountain: '한라산',
};

/// 핀 아이콘(초단기예보) 불러오기: first (no value yet) · again · idle.
enum PinLoad { first, again, idle }

enum _Wait { off, on, out }

enum _Manual { off, asked, running }

LatLon _ll(KmaAwsStation s) => LatLon(s.lat, s.lon);

/// 홈 › 여행정보 › 제주 날씨 (TravelInfoPage weather + HomeObservationMap):
/// the 13-region board over the relief drawing, period toggle, details as a
/// popover (desktop mouse) or a bottom sheet (touch / narrow), comparisons,
/// warnings and the 42-station select. Does not scroll on its own.
class HomeWeatherBoard extends ConsumerStatefulWidget {
  const HomeWeatherBoard({super.key, this.clock, this.sheetMode});

  /// Epoch-ms clock (tests).
  final int Function()? clock;

  /// Forces the bottom-sheet (true) or popover (false) detail.
  final bool? sheetMode;

  @override
  ConsumerState<HomeWeatherBoard> createState() => _HomeWeatherBoardState();
}

class _HomeWeatherBoardState extends ConsumerState<HomeWeatherBoard> {
  late final KmaClient _kma = ref.read(kmaClientProvider);
  late final MemoStore<WeatherData> _weather = ref
      .read(weatherRepositoryProvider)
      .store;
  late final KmaResource<KmaAws> _aws = KmaResource(
    _kma,
    (r) => KmaAws(asMap(r)),
    path: '/kma/aws',
  );
  late final KmaResource<KmaWarnings> _warnings = KmaResource(
    _kma,
    (r) => KmaWarnings(asMap(r)),
    path: '/kma/warnings',
  );
  late final Map<int, KmaResource<KmaNow>> _pins = {
    for (final r in homeWeatherRegions)
      r.stn: KmaResource(
        _kma,
        (raw) => KmaNow(asMap(raw)),
        path: weatherRegionPointPath(_staticStation(r.stn), r),
      ),
  };
  late final KmaResource<KmaNow> _detail = KmaResource(
    _kma,
    (raw) => KmaNow(asMap(raw)),
    delay: const Duration(milliseconds: 300),
  );

  /// Notifies the open sheet (a separate route) of every state change.
  final _changes = _Ping();
  final _rects = _PinRects();
  final _focus = FocusNode(debugLabel: 'home-weather-board');

  WeatherPeriod _period = WeatherPeriod.now;
  int? _selected;
  bool _pinned = false;
  bool _sheetOpen = false;
  bool _sheetQueued = false;
  BuildContext? _sheetContext;
  Timer? _closeTimer;
  bool _moreOpen = false;
  bool _compareOpen = false;

  _Manual _manual = _Manual.off;
  Timer? _manualTimer;
  _Wait _wait = _Wait.off;
  bool _effBusy = false;
  _Wait _effPhase = _Wait.off;
  Timer? _waitTimer;
  int _waitShownAt = 0;

  JejuRelief? _relief = JejuRelief.loaded;

  int get _nowMs => widget.clock?.call() ?? nowMs();

  static LatLon _staticStation(int stn) {
    final s = jejuStations.firstWhere((x) => x.stn == stn);
    return LatLon(s.lat, s.lon);
  }

  Listenable get _all =>
      Listenable.merge([_aws, _warnings, _detail, _weather, ..._pins.values]);

  @override
  void initState() {
    super.initState();
    _all.addListener(_changed);
    _rects.onAnchors = () {
      if (mounted) setState(() {});
    };
    _weather.load();
    if (_relief == null) {
      JejuRelief.load().then((r) {
        if (mounted) setState(() => _relief = r);
      }, onError: (_) {});
    }
  }

  @override
  void dispose() {
    _all.removeListener(_changed);
    _closeTimer?.cancel();
    _manualTimer?.cancel();
    _waitTimer?.cancel();
    _aws.dispose();
    _warnings.dispose();
    _detail.dispose();
    for (final p in _pins.values) {
      p.dispose();
    }
    _changes.dispose();
    _rects.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(_syncManual);
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _syncWait();
    _changes.ping();
  }

  // ── wait notice (useWaitNotice 350 / 600 / 250 ms) ──────────────────────

  bool get _anyLoading => _aws.loading || _pins.values.any((p) => p.loading);
  bool get _firstLoad =>
      (_aws.loading && _aws.data == null) ||
      _pins.values.any((p) => p.loading && p.data == null);

  void _syncManual() {
    if (_manual == _Manual.asked && _aws.loading) {
      _manual = _Manual.running;
      _manualTimer?.cancel();
    } else if (_manual == _Manual.running && !_anyLoading) {
      _manual = _Manual.off;
    }
  }

  /// useWaitNotice — an effect keyed on (busy, phase).
  void _syncWait() {
    final busy =
        _period == WeatherPeriod.now && (_firstLoad || _manual != _Manual.off);
    if (busy == _effBusy && _wait == _effPhase) return;
    _effBusy = busy;
    _effPhase = _wait;
    _waitTimer?.cancel();
    _waitTimer = null;
    if (busy && _wait != _Wait.on) {
      _waitTimer = Timer(
        Duration(milliseconds: _wait == _Wait.out ? 0 : 350),
        () => _setWait(_Wait.on),
      );
    } else if (!busy && _wait == _Wait.on) {
      final left = 600 - (DateTime.now().millisecondsSinceEpoch - _waitShownAt);
      _waitTimer = Timer(
        Duration(milliseconds: math.max(0, left)),
        () => _setWait(_Wait.out),
      );
    } else if (!busy && _wait == _Wait.out) {
      _waitTimer = Timer(
        const Duration(milliseconds: 250),
        () => _setWait(_Wait.off),
      );
    }
  }

  void _setWait(_Wait w) {
    if (!mounted) return;
    if (w == _Wait.on) _waitShownAt = DateTime.now().millisecondsSinceEpoch;
    setState(() => _wait = w);
  }

  // ── data ─────────────────────────────────────────────────────────────────

  List<KmaAwsStation> get _stations {
    final received = {
      for (final s in _aws.data?.stations ?? const <KmaAwsStation>[]) s.stn: s,
    };
    return [for (final s in emptyStations) received[s.stn] ?? s];
  }

  KmaAwsStation _stationOf(int stn, List<KmaAwsStation> list) =>
      list.firstWhere((s) => s.stn == stn);

  String get _today => ref.read(kstClockProvider).today;
  String get _date => Kst.addDays(_today, _period.offset);

  void _refreshAll() {
    _aws.reload();
    _warnings.reload();
    _detail.reload();
    for (final p in _pins.values) {
      p.reload();
    }
    _manualTimer?.cancel();
    _manualTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _manual == _Manual.asked) {
        setState(() => _manual = _Manual.off);
      }
    });
    setState(() => _manual = _Manual.asked);
    _weather.load(force: true);
  }

  void _retryWeather() => _weather.load(force: true);

  // ── selection ────────────────────────────────────────────────────────────

  bool _isSheet(BuildContext context) {
    if (widget.sheetMode != null) return widget.sheetMode!;
    final touch =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    return MediaQuery.sizeOf(context).width < Breakpoints.md || touch;
  }

  void _select(int? stn) {
    if (stn == _selected) return;
    _selected = stn;
    final list = _stations;
    _detail.path = stn == null
        ? null
        : weatherRegionPointPath(_ll(_stationOf(stn, list)), regionOf(stn));
  }

  void _pick(KmaAwsStation s) {
    _closeTimer?.cancel();
    setState(() {
      _select(s.stn);
      _pinned = true;
      if (regionOf(s.stn) == null) _period = WeatherPeriod.now;
    });
    if (_isSheet(context) && !_sheetOpen) _openSheet();
  }

  void _close() {
    _closeTimer?.cancel();
    final sheet = _sheetContext;
    if (_sheetOpen && sheet != null && sheet.mounted) {
      Navigator.of(sheet).pop();
      return;
    }
    if (_selected == null && !_pinned) return;
    setState(() {
      _select(null);
      _pinned = false;
    });
  }

  Future<void> _openSheet() async {
    _sheetOpen = true;
    final size = MediaQuery.sizeOf(context);
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      barrierColor: const Color(0x660F172A),
      backgroundColor: context.tokens.surface,
      elevation: 0,
      constraints: BoxConstraints(maxWidth: 560, maxHeight: size.height * .86),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: context.tokens.line),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (ctx) {
        _sheetContext = ctx;
        return ListenableBuilder(
          listenable: _changes,
          builder: (ctx, _) => _selected == null
              ? const SizedBox.shrink()
              : _panel(ctx, sheet: true),
        );
      },
    );
    _sheetOpen = false;
    _sheetContext = null;
    if (mounted) {
      setState(() {
        _select(null);
        _pinned = false;
      });
    }
  }

  void _hover(int stn) {
    _closeTimer?.cancel();
    if (_pinned) return;
    setState(() => _select(stn));
  }

  // ── build ────────────────────────────────────────────────────────────────

  /// WeatherPopup.tsx re-renders an open selection as the modal sheet when
  /// the window crosses WEATHER_SHEET_MEDIA: an open popover whose layout
  /// turns into the sheet layout moves into the sheet (never left hidden).
  void _syncSheet(BuildContext context) {
    if (_selected == null || _sheetOpen || _sheetQueued) return;
    if (!_isSheet(context)) return;
    _sheetQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sheetQueued = false;
      if (!mounted || _selected == null || _sheetOpen) return;
      if (!_isSheet(context)) return;
      _closeTimer?.cancel();
      _openSheet();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final today = ref.watch(kstClockProvider).today;
    _syncSheet(context);
    return Section(
      title: t('오늘 제주 날씨'),
      meta: dateLabel(today, context.appLocale),
      action: OreumTextButton(
        onPressed: () => ref.read(appIntentsProvider).goHike(HikeTab.weather),
        label: t('실시간 기상 보기'),
      ),
      child: _board(context),
    );
  }

  Widget _board(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final mobile = !context.screen.sm;
    final isNow = _period == WeatherPeriod.now;
    final wx = _weather.value;
    final stations = _stations;
    final pins = [
      for (final r in homeWeatherRegions) (r, _stationOf(r.stn, stations)),
    ];
    final visible = [for (final p in pins) p.$2];
    final date = _date;
    final now = _nowMs;
    final colors = k.isDark ? WxBoardColors.dark : WxBoardColors.light;
    final hPad = mobile ? 14.0 : 24.0;

    // 날씨 출처 — only what the pins show.
    var anyPinForecast = false;
    for (final (r, s) in pins) {
      final sky = localSky(s, _pins[r.stn]!.data, now);
      if (isNow &&
          sky != SkyKind.unknown &&
          !(freshObs(s, now) && s.obs?.raining == true)) {
        anyPinForecast = true;
      }
    }
    final anyPinAws = visible.any(
      (s) => s.obs?.ta != null || (freshObs(s, now) && s.obs?.raining == true),
    );
    final nowSpec = wxSpec(
      [if (anyPinForecast) KmaProduct.ufcst, if (anyPinAws) KmaProduct.aws],
      const [],
      anyPinForecast && anyPinAws ? const [WxHow.combine] : const [],
    );
    final daySpec = mergeSpecs([
      for (final (r, _) in pins)
        specFromSrc([
          regionalDaily(wx.data, r, date)?.src,
        ], summit: r.forecastKey == 'summit'),
    ]);

    final toolbar = Padding(
      padding: mobile
          ? const EdgeInsets.all(14)
          : const EdgeInsets.fromLTRB(24, 20, 24, 17),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFF4C8E76),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        '${t('제주 주요 지역')} · ${homeWeatherRegions.length}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: k.fg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  isNow
                      ? '${t('관측')} ${stampLabel(_aws.data?.tm, context.appLocale)} KST'
                            '${mobile ? '' : ' · ${t('5분마다 갱신')}'}'
                      : '${dateLabel(date, context.appLocale)} · ${t('최저')} / ${t('최고')} · ${t('권역 예보')}',
                  style: TextStyle(
                    fontSize: mobile ? 10 : 12,
                    color: k.fgMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _RefreshButton(
            label: t('새로고침'),
            compact: mobile,
            onPressed: _aws.loading || wx.loading ? null : _refreshAll,
          ),
        ],
      ),
    );

    final periods = Padding(
      padding: EdgeInsets.fromLTRB(hPad, 0, hPad, mobile ? 12 : 16),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: _Periods(
            value: _period,
            label: t('날씨 시간 선택'),
            onChanged: (p) {
              _close();
              setState(() => _period = p);
            },
          ),
        ),
      ),
    );

    final scene = LayoutBuilder(
      builder: (context, c) {
        final mapW = math.min(c.maxWidth, 900.0);
        final mapH = context.screen.sm ? 660.0 : 560.0;
        final mapSize = Size(mapW, mapH);
        final popover = !_isSheet(context) && _selected != null;
        final selRect = _selected == null ? null : _rects.rects[_selected];
        final left = selRect == null
            ? true
            : selRect.$1 + selRect.$3 >= mapSize.width;
        return MouseRegion(
          onEnter: (_) => _closeTimer?.cancel(),
          onExit: (e) {
            if (e.kind == PointerDeviceKind.mouse && !_pinned) {
              _closeTimer?.cancel();
              _closeTimer = Timer(const Duration(milliseconds: 200), _close);
            }
          },
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [colors.sea, colors.seaEnd],
              ),
            ),
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: mapW,
                    height: mapH,
                    child: _mapStack(context, mapSize, pins, colors, now),
                  ),
                ),
                if (popover)
                  Positioned(
                    top: 12,
                    left: left ? 12 : null,
                    right: left ? null : 12,
                    width: math.min(420, c.maxWidth * .46),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: [
                          560.0,
                          mapH - 24,
                          MediaQuery.sizeOf(context).height * .75,
                        ].reduce(math.min),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: Container(
                          key: const ValueKey('wx-popover'),
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: k.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: k.line),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x33183646),
                                blurRadius: 36,
                                offset: Offset(0, 12),
                              ),
                            ],
                          ),
                          child: _panel(context, sheet: false),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );

    final small = OreumType.caption.copyWith(color: k.fgMuted);
    final board = Container(
      key: const ValueKey('home-observations'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          toolbar,
          periods,
          if (wx.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(t('최신 예보를 불러오지 못했습니다.'), style: small),
                  _BoldLink(label: t('다시 시도'), onTap: _retryWeather),
                ],
              ),
            ),
          if (_aws.error || _aws.data?.error != null)
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: k.fill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                t('관측 조회에 실패했습니다. 남아 있는 값의 관측 시각을 확인하세요.'),
                style: small,
              ),
            ),
          scene,
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: hPad,
              vertical: mobile ? 12 : 14,
            ),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: k.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    t('지역에 마우스를 올리거나 눌러 상세 예보를 확인하세요.'),
                    style: TextStyle(
                      fontSize: mobile ? 11 : 12,
                      color: k.fgMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  isNow ? '℃' : '${t('최저')} / ${t('최고')} · ℃',
                  style: TextStyle(
                    fontSize: mobile ? 11 : 12,
                    color: k.fgMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, 0, hPad, mobile ? 12 : 14),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: mobile ? 10 : 11,
                height: 1.7,
                color: k.fgSubtle,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WxCredit(
                    reserve: true,
                    margin: EdgeInsets.zero,
                    spec: isNow ? nowSpec : daySpec,
                  ),
                  if (isNow) ...[
                    Text(t('기온은 관측값, 날씨 아이콘은 지역별 초단기예보입니다.')),
                    Text(
                      '${t('강수 감지 시 실측을 우선합니다.')} ${t('흐린 표시는 관측 지연·결측입니다.')}',
                    ),
                  ] else ...[
                    Text(t('일별 예보는 해당 권역의 대표 예보입니다.')),
                    Text(t('한라산 일별 예보는 정상부 기준이며, 현재 관측은 윗세오름입니다.')),
                  ],
                ],
              ),
            ),
          ),
          _more(context, stations, hPad),
        ],
      ),
    );
    return TapRegion(
      onTapOutside: (_) {
        if (_selected != null && !_sheetOpen) _close();
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () {
            if (_selected != null) _close();
          },
        },
        child: Focus(focusNode: _focus, child: board),
      ),
    );
  }

  Widget _more(
    BuildContext context,
    List<KmaAwsStation> stations,
    double hPad,
  ) {
    final k = context.tokens;
    final t = context.t;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: hPad),
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: k.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              onTap: () => setState(() => _moreOpen = !_moreOpen),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OreumIcon(
                      _moreOpen ? 'chevron-down' : 'chevron-right',
                      size: 14,
                      color: k.fgMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${t('전체 관측소 더 보기')} · 42',
                      style: TextStyle(fontSize: 12, color: k.fgMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_moreOpen) ...[
            const SizedBox(height: 12),
            Text(
              t('세부지역 선택'),
              style: OreumType.caption
                  .weight(FontWeight.w500)
                  .copyWith(color: k.fg),
            ),
            const SizedBox(height: 4),
            OreumSelect<int>(
              value: _selected ?? 0,
              options: [
                SelectOption(0, t('관측지점을 선택하세요')),
                for (final g in StationGroup.values)
                  for (final s in stations.where((s) => stationGroup(s) == g))
                    SelectOption(
                      s.stn,
                      '${t(s.name)} · ${reading(s.obs?.ta)}℃',
                      group: t(_groups[g]!),
                    ),
              ],
              onChanged: (v) {
                if (v == 0) return;
                _pick(_stationOf(v, stations));
              },
            ),
            if (stations.any((s) => s.obs?.ta != null))
              WxCredit(spec: kmaAwsSpec),
          ],
        ],
      ),
    );
  }

  Widget _mapStack(
    BuildContext context,
    Size mapSize,
    List<(HomeWeatherRegion, KmaAwsStation)> pins,
    WxBoardColors colors,
    int now,
  ) {
    final t = context.t;
    final mobile = !context.screen.sm;
    final isNow = _period == WeatherPeriod.now;
    final date = _date;
    final wx = _weather.value;
    final firstObs = _aws.loading && _aws.data == null;
    return Semantics(
      container: true,
      label: t('제주 주요 {n}개 지역 날씨 지도', {'n': homeWeatherRegions.length}),
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: JejuReliefPainter(_relief, colors)),
            ),
            Positioned(
              left: mobile ? 12 : 20,
              top: mobile ? 14 : 20,
              child: ExcludeSemantics(
                child: Column(
                  children: [
                    Text(
                      '↑',
                      style: TextStyle(
                        fontSize: mobile ? 18 : 22,
                        height: 1,
                        color: const Color(0xFF457C9B),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'N',
                      style: TextStyle(
                        fontSize: 9,
                        height: 1,
                        color: Color(0xFF457C9B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _LeaderPainter(
                  rects: _rects,
                  dots: {
                    for (final (r, s) in pins)
                      r.stn: weatherStationPoint(mapSize, _ll(s)),
                  },
                  active: _selected,
                  color: colors.muted,
                ),
              ),
            ),
            Positioned.fill(
              child: CustomMultiChildLayout(
                delegate: _PinLayout(
                  mapSize: mapSize,
                  pins: pins,
                  rects: _rects,
                ),
                children: [
                  for (final (r, s) in pins)
                    LayoutId(
                      id: r.stn,
                      child: _RegionPin(
                        key: ValueKey('pin-${r.stn}'),
                        station: s,
                        region: r,
                        place: _rects.places[r.stn],
                        active: _selected == r.stn,
                        period: _period,
                        sky: isNow
                            ? localSky(s, _pins[r.stn]!.data, now)
                            : dailySky(regionalDaily(wx.data, r, date)?.code),
                        current: freshObs(s, now),
                        daily: regionalDaily(wx.data, r, date),
                        loading: wx.loading,
                        firstObs: firstObs,
                        mobile: mobile,
                        mapWidth: mapSize.width,
                        colors: colors,
                        onHover: !_isSheet(context)
                            ? () => _hover(r.stn)
                            : null,
                        onFocus: !_isSheet(context)
                            ? () {
                                if (!_pinned) setState(() => _select(r.stn));
                              }
                            : null,
                        onPick: () {
                          if (_pinned && _selected == r.stn) {
                            _close();
                          } else {
                            _pick(s);
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              top: mobile ? 8 : 10,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Semantics(
                  liveRegion: true,
                  child: Center(
                    child: isNow && _wait != _Wait.off
                        ? AnimatedOpacity(
                            opacity: _wait == _Wait.out ? 0 : 1,
                            duration: const Duration(milliseconds: 250),
                            child: _WaitPill(
                              label: t('잠시만 기다려 주세요'),
                              mobile: mobile,
                              dark: context.tokens.isDark,
                              ink: colors.ink,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── detail panel ─────────────────────────────────────────────────────────

  Widget _panel(BuildContext context, {required bool sheet}) {
    final k = context.tokens;
    final t = context.t;
    final stations = _stations;
    final stn = _selected;
    if (stn == null) return const SizedBox.shrink();
    final s = _stationOf(stn, stations);
    final region = regionOf(stn);
    final now = _nowMs;
    final wx = _weather.value;
    final date = _date;
    final day = regionalDaily(wx.data, region, date);
    final obs = s.obs;
    final point = _detail.data;
    final headSpec = mergeSpecs([
      hasObsValue(obs) || point != null || _warnings.data?.status == 'ok'
          ? wxSpec(
              const [
                KmaProduct.aws,
                KmaProduct.ncst,
                KmaProduct.ufcst,
                KmaProduct.warning,
              ],
              const [],
              const [WxHow.elev, WxHow.derive],
            )
          : null,
      region != null && day?.src != null
          ? specFromSrc([day!.src], summit: region.forecastKey == 'summit')
          : null,
    ]);
    final header = Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: k.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  header: true,
                  child: Text.rich(
                    TextSpan(
                      style: OreumType.body
                          .weight(FontWeight.w700)
                          .copyWith(color: k.fg),
                      children: [
                        TextSpan(text: '${t(region?.name ?? s.name)} '),
                        TextSpan(
                          text: '${s.elev.round()} m',
                          style: OreumType.caption.copyWith(color: k.fgMuted),
                        ),
                      ],
                    ),
                  ),
                ),
                Wrap(
                  children: [
                    Text(
                      '${t('관측소')}: ${t(s.name)}',
                      style: OreumType.micro.copyWith(color: k.fgMuted),
                    ),
                    WxCredit(
                      variant: WxCreditVariant.inline,
                      brief: true,
                      spec: headSpec,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 44,
            height: 44,
            child: IconButton(
              tooltip: t('닫기'),
              onPressed: _close,
              icon: OreumIcon('x', size: 20, color: k.fg),
            ),
          ),
        ],
      ),
    );
    final body = _detailBody(context, s, region, day, now);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        header,
        Flexible(
          child: SingleChildScrollView(
            key: ValueKey('wx-detail-$stn-${_period.name}'),
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              sheet ? math.max(20, MediaQuery.paddingOf(context).bottom) : 16,
            ),
            child: body,
          ),
        ),
      ],
    );
    return Semantics(
      container: true,
      scopesRoute: sheet,
      namesRoute: sheet,
      explicitChildNodes: sheet,
      label: t('세부지역 기상 분석'),
      child: content,
    );
  }

  Widget _detailBody(
    BuildContext context,
    KmaAwsStation s,
    HomeWeatherRegion? region,
    DayWx? day,
    int now,
  ) {
    final k = context.tokens;
    final t = context.t;
    final locale = context.appLocale;
    final isNow = _period == WeatherPeriod.now;
    final wx = _weather.value;
    final obs = s.obs;
    final fresh = freshObs(s, now);
    final point = _detail.data;
    final hours = point?.hours ?? const <KmaFcstHour>[];
    final future = hours
        .where((h) => (kmaTimeMs(h.time) ?? 0) > now)
        .take(6)
        .toList();
    final derived = point?.derived;
    final visible = [
      for (final r in homeWeatherRegions) _stationOf(r.stn, _stations),
    ];
    final summary = extremes(visible, now);
    final muted = OreumType.micro.copyWith(color: k.fgMuted);
    final cap = OreumType.caption.copyWith(color: k.fgMuted);
    final tab = const [FontFeature.tabularFigures()];
    final dailyPanel = region == null
        ? null
        : RegionalForecast(
            region: region,
            date: _date,
            weather: day,
            loading: wx.loading,
            error: wx.error != null,
            onRetry: _retryWeather,
          );
    final hour = isNow ? localForecastHour(point, now) : null;
    String dir(double? d) => windName(d, t);
    Widget h4(String text, {double top = 16, double bottom = 8}) => Padding(
      padding: EdgeInsets.only(top: top, bottom: bottom),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: OreumType.label.weight(FontWeight.w700).copyWith(color: k.fg),
        ),
      ),
    );
    Widget topRule(List<Widget> children, {double top = 16}) => Container(
      margin: EdgeInsets.only(top: top),
      padding: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: k.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
    final w = _warnings.data;
    final warnOk = !_warnings.error && w?.status == 'ok';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isNow && dailyPanel != null) dailyPanel,
        h4(t('현재 관측')),
        Text(
          '${t('실측')} · ${stampLabel(obs?.tm, locale)} KST · ${s.kind}',
          style: muted,
        ),
        if (s.stn == 871)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(t('한라산은 윗세오름 관측값입니다. 정상 기온과 다를 수 있어요.'), style: cap),
          ),
        if (s.stn == 330)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(t('함덕은 인근 대흘 관측소의 관측값입니다.'), style: cap),
          ),
        if (!fresh)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '${t('관측 지연·결측')} — ${t('현재 상태로 단정하지 마세요.')}',
              style: OreumType.caption.copyWith(color: k.warning),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            children: [
              Text(
                '${reading(obs?.ta)}℃',
                style: TextStyle(
                  fontSize: 30,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  color: k.fg,
                  fontFeatures: tab,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  obs == null
                      ? t('실황 자료 없음')
                      : t(
                          obs.raining == null
                              ? '강수 감지 자료 없음'
                              : obs.raining!
                              ? '강수 감지'
                              : '강수 감지 없음',
                        ),
                  style: cap,
                ),
              ),
            ],
          ),
        ),
        if (hour != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              '${t('날씨 아이콘 예보 시각')} · ${stampLabel(hour.time, locale)} KST',
              style: cap,
            ),
          ),
        DefGrid(
          items: [
            (t('습도'), '${reading(obs?.hm, 0)}%'),
            (t('풍향·풍속'), '${dir(obs?.wd10)} ${reading(obs?.ws10)} m/s'),
            (t('돌풍'), '${reading(obs?.wsGust)} m/s'),
            (t('1시간 강수'), '${reading(obs?.rn60)} mm'),
            (t('일 강수량'), '${reading(obs?.rnDay)} mm'),
            (t('기압'), '${reading(obs?.pa)} hPa'),
            (t('15분 강수'), '${reading(obs?.rn15)} mm'),
            (t('12시간 강수'), '${reading(obs?.rn12h)} mm'),
            (t('이슬점'), '${reading(obs?.td)}℃'),
            (t('해면기압'), '${reading(obs?.ps)} hPa'),
          ],
        ),
        if (hasObsValue(obs)) WxCredit(spec: kmaAwsSpec),
        if (isNow && dailyPanel != null) dailyPanel,
        topRule([
          Text(
            t('초단기예보 6시간'),
            style: OreumType.caption
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
          ),
          if (_detail.loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(t('불러오는 중…'), style: cap),
            ),
          if (_detail.error)
            Align(
              alignment: Alignment.centerLeft,
              child: LinkButton(label: t('예보 다시 불러오기'), onTap: _detail.reload),
            ),
          if (future.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '${t('발표')} ${stampLabel(point?.fcstBase, locale)} KST · ${t('5 km 격자 예보')}',
              style: muted,
            ),
            const SizedBox(height: 8),
            _ForecastTable(hours: future),
            WxCredit(spec: wxSpec(const [KmaProduct.ufcst])),
          ] else if (!_detail.loading)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(t('초단기예보 없음'), style: cap),
            ),
        ]),
        if (point?.ncst != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              children: [
                Text(
                  '${t('격자 실황')} · ${stampLabel(point!.ncst!.base, locale)} KST · ${reading(point.ncst!.t1h)}℃ · ${t('습도')} ${reading(point.ncst!.reh, 0)}% · ${reading(point.ncst!.wsd)} m/s',
                  style: muted,
                ),
                WxCredit(
                  variant: WxCreditVariant.inline,
                  spec: wxSpec(const [KmaProduct.ncst]),
                ),
              ],
            ),
          ),
        if (derived != null)
          topRule([
            Text(
              t('고도 보정 추정'),
              style: OreumType.caption
                  .weight(FontWeight.w600)
                  .copyWith(color: k.fg),
            ),
            const SizedBox(height: 4),
            Text(
              '${t('체감')} ${reading(derived.apparent)}℃ · ${t('습도')} ${reading(derived.rh, 0)}%',
              style: OreumType.caption.copyWith(color: k.fg),
            ),
            Text(
              '${t('운고(LCL)')} ${reading(derived.lclAlt, 0)} m',
              style: OreumType.caption.copyWith(color: k.fg),
            ),
            const SizedBox(height: 4),
            Text(
              '${t('운무 가능')}: ${t(derived.fogPossible ? '추정됨' : '뚜렷한 신호 없음')} · ${t(derived.basis ?? '–')}',
              style: cap,
            ),
            WxCredit(
              margin: const EdgeInsets.only(top: 4),
              spec: wxSpec(
                [derived.basis == '실황' ? KmaProduct.ncst : KmaProduct.ufcst],
                const [],
                const [WxHow.elev, WxHow.derive],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              t('격자·고도 기반 추정값이며 관측소 실측과 구분하세요.'),
              style: OreumType.micro.copyWith(color: k.fgSubtle),
            ),
          ], top: 12),
        if (point != null && point.errors.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(t('일부 격자 자료를 가져오지 못했습니다.'), style: muted),
          ),
        topRule([
          Text(
            '${t('주요 {n}개 관측지점 비교', {'n': homeWeatherRegions.length})} · ${t('최근 20분 이내 관측')} ${summary.count}/${homeWeatherRegions.length}',
            style: muted,
          ),
          for (final (label, value, sub) in [
            (
              t('기온 범위'),
              summary.cold != null && summary.warm != null
                  ? '${reading(summary.cold!.obs?.ta)} ~ ${reading(summary.warm!.obs?.ta)}℃'
                  : '–',
              summary.cold != null && summary.warm != null
                  ? '${t(summary.cold!.name)} · ${t(summary.warm!.name)}'
                  : '',
            ),
            (
              t('가장 많은 1시간 강수'),
              summary.rain != null
                  ? '${reading(summary.rain!.obs?.rn60)} mm'
                  : '–',
              summary.rain != null ? t(summary.rain!.name) : '',
            ),
            (
              t('가장 강한 바람'),
              summary.wind != null
                  ? '${reading(summary.wind!.obs?.ws10)} m/s'
                  : '–',
              summary.wind != null ? t(summary.wind!.name) : '',
            ),
          ])
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: k.fill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: cap),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: value,
                          style: OreumType.caption
                              .weight(FontWeight.w700)
                              .copyWith(color: k.fg, fontFeatures: tab),
                        ),
                        TextSpan(text: '  $sub', style: muted),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ]),
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: k.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => setState(() => _compareOpen = !_compareOpen),
                child: Row(
                  children: [
                    OreumIcon(
                      _compareOpen ? 'chevron-down' : 'chevron-right',
                      size: 14,
                      color: k.fg,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '${t('지역별 실측 비교')} · ${visible.length}',
                        style: OreumType.caption
                            .weight(FontWeight.w600)
                            .copyWith(color: k.fg),
                      ),
                    ),
                  ],
                ),
              ),
              if (_compareOpen)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _CompareTable(
                    stations: visible,
                    now: now,
                    onPick: _pick,
                  ),
                ),
            ],
          ),
        ),
        if (visible.any((x) => hasObsValue(x.obs))) WxCredit(spec: kmaAwsSpec),
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: k.fill,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(
                    style: OreumType.caption.copyWith(color: k.fg),
                    children: [
                      TextSpan(
                        text: t('제주 기상특보'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: w != null && w.checkedAt.isNotEmpty
                            ? ' ${kstKoStamp(w.checkedAt)}'
                            : '',
                        style: TextStyle(color: k.fgSubtle),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                if (warnOk && w!.jeju.isNotEmpty)
                  for (final x in w.jeju)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(() {
                        final parts = [x.region, x.warning, x.level]
                            .whereType<String>()
                            .where((p) => p.isNotEmpty)
                            .map(t)
                            .join(' · ');
                        return parts.isEmpty ? t('특보 상세 확인 필요') : parts;
                      }(), style: OreumType.caption.copyWith(color: k.fg)),
                    )
                else if (warnOk)
                  Text(
                    t('제주 특보 없음'),
                    style: OreumType.caption.copyWith(color: k.fg),
                  )
                else
                  Text(
                    _warnings.loading
                        ? t('불러오는 중…')
                        : t('특보 조회 불가 — 특보 없음과 다릅니다.'),
                    style: cap,
                  ),
                if (warnOk)
                  WxCredit(
                    margin: const EdgeInsets.only(top: 8),
                    spec: wxSpec(const [KmaProduct.warning]),
                  ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => openLink(
                    context,
                    'https://www.kma.go.kr/jeju/html/main/index.jsp',
                  ),
                  child: Text(
                    t('기상청 공식 정보 확인'),
                    style: OreumType.caption.copyWith(
                      color: k.textPrimary,
                      decoration: TextDecoration.underline,
                      decorationColor: k.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── pins ───────────────────────────────────────────────────────────────────

/// Measured pin rects and attach places, written during layout and read by
/// the leader painter and the popover side.
class _Ping extends ChangeNotifier {
  void ping() => notifyListeners();
}

class _PinRects extends ChangeNotifier {
  /// Called after a frame whose layout changed a pin's side (the pins align
  /// their text towards their dot).
  VoidCallback? onAnchors;
  final rects = <int, (double, double, double, double)>{};
  final places = <int, WeatherPinPlace>{};

  void update(
    Map<int, (double, double, double, double)> r,
    Map<int, WeatherPinPlace> p,
  ) {
    var changed = r.length != rects.length;
    for (final e in r.entries) {
      if (rects[e.key] != e.value) changed = true;
    }
    var anchors = false;
    for (final e in p.entries) {
      if (places[e.key]?.anchor != e.value.anchor) anchors = true;
    }
    if (anchors && onAnchors != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) => onAnchors?.call());
    }
    places
      ..clear()
      ..addAll(p);
    if (!changed) return;
    rects
      ..clear()
      ..addAll(r);
    notifyListeners();
  }
}

/// weatherLabelPlace with each pin's measured size (the web's
/// ResizeObserver), then positions the pins.
class _PinLayout extends MultiChildLayoutDelegate {
  _PinLayout({required this.mapSize, required this.pins, required this.rects});
  final Size mapSize;
  final List<(HomeWeatherRegion, KmaAwsStation)> pins;
  final _PinRects rects;

  @override
  void performLayout(Size size) {
    final r = <int, (double, double, double, double)>{};
    final p = <int, WeatherPinPlace>{};
    for (final (region, s) in pins) {
      if (!hasChild(region.stn)) continue;
      final measured = layoutChild(region.stn, BoxConstraints.loose(size));
      final place = weatherLabelPlace(mapSize, _ll(s), region, (
        measured.width,
        measured.height,
      ));
      final rect = weatherPinRect(place, (measured.width, measured.height));
      positionChild(region.stn, Offset(rect.$1, rect.$2));
      r[region.stn] = rect;
      p[region.stn] = place;
    }
    rects.update(r, p);
  }

  @override
  bool shouldRelayout(_PinLayout old) =>
      old.mapSize != mapSize || old.pins != pins;
}

class _LeaderPainter extends CustomPainter {
  _LeaderPainter({
    required this.rects,
    required this.dots,
    required this.active,
    required this.color,
  }) : super(repaint: rects);
  final _PinRects rects;
  final Map<int, Offset2> dots;
  final int? active;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()..color = color;
    for (final e in dots.entries) {
      final dot = e.value;
      final rect = rects.rects[e.key];
      final end = rect == null ? null : weatherLeaderEnd(dot, rect);
      if (end != null && end.$1.isFinite && end.$2.isFinite) {
        final on = e.key == active;
        final paint = Paint()
          ..color = color.withValues(alpha: on ? 1 : .24)
          ..strokeWidth = on ? 2 : 1;
        if (on) {
          canvas.drawLine(
            Offset(dot.$1, dot.$2),
            Offset(end.$1, end.$2),
            paint,
          );
        } else {
          _dashed(
            canvas,
            Offset(dot.$1, dot.$2),
            Offset(end.$1, end.$2),
            paint,
          );
        }
      }
      canvas.drawCircle(Offset(dot.$1, dot.$2), 2, dotPaint);
    }
  }

  void _dashed(Canvas c, Offset a, Offset b, Paint p) {
    final d = b - a;
    final len = d.distance;
    if (len == 0) return;
    final u = d / len;
    for (var s = 0.0; s < len; s += 5) {
      c.drawLine(a + u * s, a + u * math.min(s + 2, len), p);
    }
  }

  @override
  bool shouldRepaint(_LeaderPainter old) =>
      old.active != active || old.color != color || old.dots != dots;
}

class _RegionPin extends StatelessWidget {
  const _RegionPin({
    super.key,
    required this.station,
    required this.region,
    required this.place,
    required this.active,
    required this.period,
    required this.sky,
    required this.current,
    required this.daily,
    required this.loading,
    required this.firstObs,
    required this.mobile,
    required this.mapWidth,
    required this.colors,
    required this.onPick,
    this.onHover,
    this.onFocus,
  });
  final KmaAwsStation station;
  final HomeWeatherRegion region;
  final WeatherPinPlace? place;
  final bool active;
  final WeatherPeriod period;
  final SkyKind sky;
  final bool current;
  final DayWx? daily;
  final bool loading;
  final bool firstObs;
  final bool mobile;
  final double mapWidth;
  final WxBoardColors colors;
  final VoidCallback onPick;
  final VoidCallback? onHover;
  final VoidCallback? onFocus;

  double _nameSize(AppLocale l) {
    if (mobile) {
      return switch (l) {
        AppLocale.ko || AppLocale.th || AppLocale.ja => 12,
        _ => 11,
      };
    }
    return switch (l) {
      AppLocale.en || AppLocale.id || AppLocale.ms => 13,
      AppLocale.ru || AppLocale.es || AppLocale.vi => 13,
      AppLocale.th => 13.5,
      AppLocale.zh || AppLocale.zhTW || AppLocale.yue => 14,
      _ => 15,
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final k = context.tokens;
    final dark = k.isDark;
    final isNow = period == WeatherPeriod.now;
    final obs = station.obs;
    final nearby = isNow && region.stn == 330;
    final old = isNow && !current;
    final ink = dark
        ? Colors.white
        : old
        ? const Color(0xFF456A7E)
        : colors.ink;
    final shadows = dark
        ? const [
            Shadow(
              color: Color(0xFF173B52),
              blurRadius: 3,
              offset: Offset(0, 1),
            ),
            Shadow(color: Color(0xFF173B52), blurRadius: 5),
          ]
        : const [
            Shadow(
              color: Color(0xA6FFFFFF),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ];
    final valueLabel = isNow
        ? '${reading(obs?.ta)}℃ · ${t(current ? '실측' : '관측 지연·결측')}${nearby ? ' · ${t('인근 관측')}' : ''}'
        : daily != null
        ? '${t('최저')} ${reading(daily!.tmin, 0)}℃ · ${t('최고')} ${reading(daily!.tmax, 0)}℃'
        : t('예보 없음');
    final (name, nameReading) = weatherNameParts(t(region.name));
    final side = place?.anchor.$1 ?? 0;
    final cross = mobile || side == 0
        ? CrossAxisAlignment.center
        : side == 1
        ? CrossAxisAlignment.start
        : CrossAxisAlignment.end;
    final align = mobile || side == 0
        ? TextAlign.center
        : side == 1
        ? TextAlign.left
        : TextAlign.right;
    final nameStyle = TextStyle(
      fontSize: _nameSize(context.appLocale),
      fontWeight: FontWeight.w600,
      height: mobile ? 1.2 : 1.3,
      color: ink,
      shadows: shadows,
    );
    final nameText = Text.rich(
      TextSpan(
        children: [
          TextSpan(text: name),
          if (nameReading.isNotEmpty)
            TextSpan(
              text: '​$nameReading',
              style: TextStyle(fontSize: nameStyle.fontSize! * .9),
            ),
        ],
      ),
      textAlign: align,
      style: nameStyle,
    );
    final tab = const [FontFeature.tabularFigures()];
    Widget value;
    if (isNow) {
      value = Text.rich(
        TextSpan(
          children: [
            TextSpan(text: reading(obs?.ta, 0)),
            const TextSpan(
              text: '°',
              style: TextStyle(fontWeight: FontWeight.w400),
            ),
          ],
        ),
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontSize: mobile ? 19 : 23,
          height: mobile ? 1.1 : 1.2,
          fontWeight: FontWeight.w700,
          letterSpacing: mobile ? -.5 : -1,
          color: ink,
          shadows: shadows,
          fontFeatures: tab,
        ),
      );
    } else if (daily != null) {
      final minC = dark ? const Color(0xFFCAE8FF) : const Color(0xFF184C86);
      final maxC = dark ? const Color(0xFFFFCFCC) : const Color(0xFFA03238);
      value = Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '${reading(daily!.tmin, 0)}°',
              style: TextStyle(color: minC, fontWeight: FontWeight.w700),
            ),
            TextSpan(text: mobile ? '/' : ' / '),
            TextSpan(
              text: '${reading(daily!.tmax, 0)}°',
              style: TextStyle(color: maxC, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontSize: mobile ? 13 : 16,
          letterSpacing: mobile ? -.2 : 0,
          color: ink,
          shadows: shadows,
          fontFeatures: tab,
        ),
      );
    } else {
      value = Text(
        loading ? '…' : t('예보 없음'),
        textAlign: align,
        style: TextStyle(
          fontSize: mobile ? 9 : 10,
          height: 1.4,
          color: ink,
          shadows: shadows,
        ),
      );
    }
    final readingBox = mobile || !isNow
        ? Column(
            crossAxisAlignment: cross,
            mainAxisSize: MainAxisSize.min,
            children: [nameText, value],
          )
        : Wrap(
            alignment: side == 1
                ? WrapAlignment.start
                : side == -1
                ? WrapAlignment.end
                : WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 4,
            children: [nameText, value],
          );
    final delay = TextStyle(
      fontSize: mobile ? 9 : 10,
      height: 1.4,
      color: ink,
      shadows: shadows,
    );
    final maxW = mobile ? math.min(mapWidth * .22, 54.0) : 112.0;
    final body = Container(
      constraints: BoxConstraints(
        minWidth: mobile ? 44 : 48,
        maxWidth: maxW,
        minHeight: mobile ? 56 : 64,
      ),
      padding: mobile
          ? const EdgeInsets.symmetric(vertical: 1)
          : const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: active ? Colors.white.withValues(alpha: .38) : null,
        borderRadius: BorderRadius.circular(mobile ? 10 : 12),
        border: Border.all(
          color: active ? const Color(0xFF2D789C) : Colors.transparent,
          width: active ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: cross,
        children: [
          LocalWeatherSymbol(kind: sky, size: mobile ? 28 : 36, color: ink),
          readingBox,
          if (nearby) Text(t('인근 관측'), style: delay, textAlign: align),
          if (old && !firstObs)
            Text(
              t(obs != null ? '관측 지연' : '관측 대기'),
              style: delay,
              textAlign: align,
            ),
        ],
      ),
    );
    return Semantics(
      button: true,
      expanded: active,
      label: '${t(region.name)} · $valueLabel · ${t(skyLabel[sky]!)}',
      excludeSemantics: true,
      onTap: onPick,
      child: Focus(
        onFocusChange: (f) {
          if (f) onFocus?.call();
        },
        onKeyEvent: (node, e) {
          if (e is KeyDownEvent &&
              (e.logicalKey == LogicalKeyboardKey.enter ||
                  e.logicalKey == LogicalKeyboardKey.space)) {
            onPick();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (e) {
            if (e.kind == PointerDeviceKind.mouse) onHover?.call();
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onPick,
            child: body,
          ),
        ),
      ),
    );
  }
}

class _WaitPill extends StatelessWidget {
  const _WaitPill({
    required this.label,
    required this.mobile,
    required this.dark,
    required this.ink,
  });
  final String label;
  final bool mobile;
  final bool dark;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('wx-wait'),
    padding: mobile
        ? const EdgeInsets.fromLTRB(9, 5, 12, 5)
        : const EdgeInsets.fromLTRB(10, 6, 14, 6),
    decoration: BoxDecoration(
      color: dark ? const Color(0xF00F2E43) : const Color(0xF0FFFFFF),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: dark ? const Color(0x598FB4C8) : const Color(0x1F16394B),
      ),
      boxShadow: [
        BoxShadow(
          color: dark ? const Color(0x59000000) : const Color(0x29183646),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('⏳', style: TextStyle(fontSize: 15, height: 1)),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: mobile ? 12 : 13,
            fontWeight: FontWeight.w600,
            height: 1.3,
            color: dark ? const Color(0xFFEEF6FA) : ink,
          ),
        ),
      ],
    ),
  );
}

class _RefreshButton extends StatelessWidget {
  const _RefreshButton({
    required this.label,
    required this.compact,
    required this.onPressed,
  });
  final String label;
  final bool compact;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: onPressed == null ? .5 : 1,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(11),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 12),
            decoration: BoxDecoration(
              border: Border.all(color: k.line),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OreumIcon('refresh', size: 16, color: k.fgMuted),
                if (!compact) ...[
                  const SizedBox(width: 6),
                  Text(label, style: TextStyle(fontSize: 12, color: k.fgMuted)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// .jeju-weather-periods — four equal buttons on a fill trough.
class _Periods extends StatelessWidget {
  const _Periods({
    required this.value,
    required this.label,
    required this.onChanged,
  });
  final WeatherPeriod value;
  final String label;
  final ValueChanged<WeatherPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final onColor = k.isDark
        ? const Color(0xFFA8D9F7)
        : const Color(0xFF245D7D);
    return Semantics(
      container: true,
      label: label,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: k.fill,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            for (final p in WeatherPeriod.values) ...[
              if (p.index > 0) const SizedBox(width: 4),
              Expanded(
                child: Semantics(
                  button: true,
                  toggled: value == p,
                  child: InkWell(
                    key: ValueKey('period-${p.name}'),
                    onTap: () => onChanged(p),
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 40),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: value == p ? k.surface : null,
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: value == p
                            ? const [
                                BoxShadow(
                                  color: Color(0x1F143246),
                                  blurRadius: 4,
                                  offset: Offset(0, 1),
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        t(p.label),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: value == p ? onColor : k.fgMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BoldLink extends StatelessWidget {
  const _BoldLink({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Align(
          widthFactor: 1,
          child: Text(
            label,
            style: OreumType.caption
                .weight(FontWeight.w600)
                .copyWith(
                  color: k.textPrimary,
                  decoration: TextDecoration.underline,
                  decorationColor: k.textPrimary,
                ),
          ),
        ),
      ),
    );
  }
}

/// 초단기예보 6시간 table (min-width 390, scrolls sideways).
class _ForecastTable extends StatelessWidget {
  const _ForecastTable({required this.hours});
  final List<KmaFcstHour> hours;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final tab = const [FontFeature.tabularFigures()];
    final head = OreumType.caption.copyWith(color: k.fgMuted);
    final cell = OreumType.caption.copyWith(color: k.fg, fontFeatures: tab);
    String sky(KmaFcstHour h) => t(
      h.pty != null && h.pty != 0
          ? ptyLabel[h.pty] ?? '–'
          : h.sky != null && h.sky != 0
          ? skyCodeLabel[h.sky] ?? '–'
          : '–',
    );
    TableRow row(List<String> cells, TextStyle style, {bool line = false}) =>
        TableRow(
          decoration: line
              ? BoxDecoration(
                  border: Border(top: BorderSide(color: k.line)),
                )
              : null,
          children: [
            for (final c in cells)
              Padding(
                padding: EdgeInsets.symmetric(vertical: line ? 8 : 4),
                child: Text(c, style: style),
              ),
          ],
        );
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: math.max(390, c.maxWidth)),
          child: SizedBox(
            width: math.max(390, c.maxWidth),
            child: Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                row([
                  for (final l in ['시각', '날씨', '기온', '1시간 강수', '풍속', '습도'])
                    t(l),
                ], head),
                for (final h in hours)
                  row(
                    [
                      '${h.time.length >= 10 ? h.time.substring(8, 10) : '--'}:00',
                      sky(h),
                      '${reading(h.t1h, 0)}℃',
                      h.rn1.isNotEmpty ? t(h.rn1) : '–',
                      '${reading(h.wsd)} m/s',
                      '${reading(h.reh, 0)}%',
                    ],
                    cell,
                    line: true,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 지역별 실측 비교 table — station names select that station.
class _CompareTable extends StatelessWidget {
  const _CompareTable({
    required this.stations,
    required this.now,
    required this.onPick,
  });
  final List<KmaAwsStation> stations;
  final int now;
  final ValueChanged<KmaAwsStation> onPick;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final tab = const [FontFeature.tabularFigures()];
    final cell = OreumType.caption.copyWith(color: k.fg, fontFeatures: tab);
    Widget pad(Widget c) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: c,
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            children: [
              for (final l in ['관측소', '기온', '습도', '풍속', '1시간 강수'])
                pad(
                  Text(
                    t(l),
                    style: OreumType.caption
                        .weight(FontWeight.w500)
                        .copyWith(color: k.fg),
                  ),
                ),
            ],
          ),
          for (final s in stations)
            TableRow(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: k.line)),
              ),
              children: [
                InkWell(
                  onTap: () => onPick(s),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 40),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          '${t(s.name)}${freshObs(s, now) ? '' : ' *'}',
                          style: OreumType.caption.copyWith(
                            color: k.textPrimary,
                            decoration: TextDecoration.underline,
                            decorationColor: k.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                pad(Text('${reading(s.obs?.ta)}℃', style: cell)),
                pad(Text('${reading(s.obs?.hm, 0)}%', style: cell)),
                pad(Text('${reading(s.obs?.ws10)} m/s', style: cell)),
                pad(Text('${reading(s.obs?.rn60)} mm', style: cell)),
              ],
            ),
        ],
      ),
    );
  }
}
