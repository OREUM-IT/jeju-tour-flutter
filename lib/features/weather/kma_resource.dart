import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/kma_client.dart';

/// useKmaResource — one KMA path: first read after [delay] (3 min cache),
/// a forced read every 5 minutes while the app is in the foreground, the
/// shared snapshot from other readers of the same path, and [reload].
/// Changing [path] keeps nothing from the previous path.
class KmaResource<T> extends ChangeNotifier {
  KmaResource(
    this._client,
    this._parse, {
    String? path,
    this.delay = Duration.zero,
    bool autoRefresh = true,
  }) : _autoRefresh = autoRefresh {
    _setPath(path);
  }

  final KmaClient _client;
  final T Function(Object? raw) _parse;
  final Duration delay;
  final bool _autoRefresh;

  String? _path;
  T? _data;
  bool _error = false;
  bool _loading = false;
  bool _busy = false;
  bool _disposed = false;
  int _generation = 0;
  Timer? _start;
  VisibleTicker? _ticker;
  VoidCallback? _unsubscribe;

  String? get path => _path;
  T? get data => _data;
  bool get error => _error;

  /// True while a read runs, and before the first read of a new path.
  bool get loading => _loading;

  set path(String? value) {
    if (value == _path) return;
    _setPath(value);
    _notify();
  }

  void _setPath(String? value) {
    _generation++;
    _start?.cancel();
    _ticker?.dispose();
    _ticker = null;
    _unsubscribe?.call();
    _unsubscribe = null;
    _path = value;
    _data = null;
    _error = false;
    _busy = false;
    _loading = value != null;
    if (value == null) return;
    final gen = _generation;
    _unsubscribe = _client.subscribe(value, (raw) {
      if (gen != _generation || _disposed) return;
      _data = _parse(raw);
      _error = false;
      _loading = false;
      _notify();
    });
    _schedule(false);
    if (_autoRefresh) {
      _ticker = VisibleTicker(() => _load(true, gen));
    }
  }

  void _schedule(bool force) {
    final gen = _generation;
    _start?.cancel();
    if (delay == Duration.zero) {
      scheduleMicrotask(() => _load(force, gen));
    } else {
      _start = Timer(delay, () => _load(force, gen));
    }
  }

  Future<void> _load(bool force, int gen) async {
    final p = _path;
    if (_busy || p == null || gen != _generation || _disposed) return;
    _busy = true;
    _loading = true;
    _error = false;
    _notify();
    try {
      final raw = await _client.read(p, refresh: force);
      if (gen != _generation || _disposed) return;
      _data = _parse(raw);
      _loading = false;
    } catch (_) {
      if (gen != _generation || _disposed) return;
      _error = true;
      _loading = false;
    } finally {
      if (gen == _generation) _busy = false;
    }
    _notify();
  }

  /// Forced re-read (새로고침).
  void reload() {
    if (_path == null) return;
    _schedule(true);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _start?.cancel();
    _ticker?.dispose();
    _unsubscribe?.call();
    super.dispose();
  }
}
