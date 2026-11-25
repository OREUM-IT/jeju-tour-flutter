import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';
import '../models/crowd.dart';

/// GET /api/course/crowd — 관광지 집중률 예측, fetched once and shared
/// (client/features/course/crowd.tsx): 30 min cache, 60 s back-off after a
/// failure or a not-ok forecast, and a 60 s poll while someone listens.
class CrowdRepository extends ChangeNotifier
    implements ValueListenable<CrowdForecast?> {
  CrowdRepository(this._api, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  static const ttl = Duration(minutes: 30);
  static const backoff = Duration(seconds: 60);
  static const poll = Duration(seconds: 60);

  final ApiClient _api;
  final DateTime Function() _now;
  CrowdForecast? _cached;
  DateTime? _loadedAt;
  DateTime? _retryAt;
  Future<CrowdForecast?>? _pending;
  Timer? _timer;
  int _listeners = 0;

  @override
  CrowdForecast? get value => _cached;

  /// Returns the forecast (null when unavailable), fetching when needed.
  Future<CrowdForecast?> load() {
    final now = _now();
    if (_cached != null &&
        _loadedAt != null &&
        now.difference(_loadedAt!) < ttl) {
      return Future.value(_cached);
    }
    if (_retryAt != null && now.isBefore(_retryAt!)) {
      return Future.value(_cached);
    }
    return _pending ??= _api
        .get('/course/crowd')
        .then<CrowdForecast?>((data) {
          final f = CrowdForecast.fromJson(data);
          _loadedAt = _now();
          _retryAt = f.ok ? null : _now().add(backoff);
          _cached = f.ok ? f : null;
          notifyListeners();
          return _cached;
        })
        .catchError((Object _) {
          _retryAt = _now().add(backoff);
          _cached = null;
          notifyListeners();
          return null;
        })
        .whenComplete(() => _pending = null);
  }

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    if (_listeners++ == 0) {
      unawaited(load());
      _timer ??= Timer.periodic(poll, (_) => unawaited(load()));
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (_listeners > 0 && --_listeners == 0) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
