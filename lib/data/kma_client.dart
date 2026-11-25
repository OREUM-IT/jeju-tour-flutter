import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/api/api_client.dart';
import '../core/cache/memo_store.dart';
import '../models/json.dart';
import '../models/kma.dart';

/// Public KMA readings shared by the home widget and the live-weather page
/// (client/lib/kma-client.ts): per-path cache (3 min), in-flight de-dup,
/// listeners per path, at most 80 cached paths, 35 s timeout.
class KmaClient {
  KmaClient(ApiClient api, {DateTime Function()? clock})
    : _memo = KeyedMemo<Object?>(
        (path) => api.get(path, timeout: ApiConfig.kmaTimeout),
        ttl: ttl,
        maxEntries: 80,
        clock: clock,
      );

  static const ttl = Duration(minutes: 3);

  /// WeatherLivePage REFRESH_MS — auto refresh while visible.
  static const autoRefresh = Duration(minutes: 5);

  final KeyedMemo<Object?> _memo;

  /// Raw read of any `/kma/*` path.
  Future<Object?> read(String path, {Duration? ttl, bool refresh = false}) =>
      _memo.read(path, ttl: ttl, refresh: refresh);

  /// Keeps an overview and an opened detail on the same snapshot.
  VoidCallback subscribe(String path, void Function(Object? data) listener) =>
      _memo.subscribe(path, listener);

  /// `/kma/now?lat=…&lon=…` with 5 decimals (same cache key as the web).
  static String nowPath(double lat, double lon) =>
      '/kma/now?lat=${lat.toStringAsFixed(5)}&lon=${lon.toStringAsFixed(5)}';

  Future<KmaNow> now(double lat, double lon, {bool refresh = false}) async =>
      KmaNow(asMap(await read(nowPath(lat, lon), refresh: refresh)));

  Future<KmaAws> aws({bool refresh = false}) async =>
      KmaAws(asMap(await read('/kma/aws', refresh: refresh)));

  Future<KmaWarnings> warnings({bool refresh = false}) async =>
      KmaWarnings(asMap(await read('/kma/warnings', refresh: refresh)));

  Future<KmaStatus> status({bool refresh = false}) async =>
      KmaStatus(asMap(await read('/kma/status', refresh: refresh)));
}

/// Calls [onTick] every [KmaClient.autoRefresh] while the app is in the
/// foreground (the web only refreshes a visible page), and once on resume
/// when a tick was missed.
class VisibleTicker with WidgetsBindingObserver {
  VisibleTicker(this.onTick, {this.period = KmaClient.autoRefresh}) {
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  final VoidCallback onTick;
  final Duration period;
  Timer? _timer;
  DateTime _last = DateTime.now();
  bool _visible = true;

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(period, (_) {
      if (!_visible) return;
      _last = DateTime.now();
      onTick();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
    if (_visible && DateTime.now().difference(_last) >= period) {
      _last = DateTime.now();
      onTick();
      _start();
    }
  }

  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}
