/// 도로 구간 요청 (client/features/course/road-queue.ts · useRoadLegs.ts).
///
/// One shared bounded queue (2 concurrent requests, deduplicated by key) so
/// tab switches and route edits cannot multiply requests. "Depart now" legs
/// stay fresh for 60 s, predicted legs for 30 min. Today's legs are polled
/// every 60 s only while the app is in the foreground.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../core/api/api_client.dart';
import '../../../models/course_place.dart';
import 'course_leg.dart';
import 'schedule.dart';

enum RoadState { queued, loading, ready, failed }

class _Entry<T> {
  _Entry(this.state, this.load, this.at, this.value);
  RoadState state;
  Future<T> Function() load;
  DateTime at;
  T? value;
}

/// road-queue.ts RoadQueue.
class RoadQueue<T> extends ChangeNotifier {
  RoadQueue({
    this.concurrency = 2,
    this.maxAge = const Duration(days: 36500),
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final int concurrency;
  final Duration maxAge;
  final DateTime Function() _now;
  final _entries = <String, _Entry<T>>{};
  final _queue = <String>[];
  int _active = 0;
  int _version = 0;

  int get version => _version;
  int get active => _active;
  T? value(String key) => _entries[key]?.value;
  RoadState? state(String key) => _entries[key]?.state;

  void _notify() {
    _version++;
    notifyListeners();
  }

  /// [age] overrides [maxAge] for this key (predicted legs keep longer).
  void ensure(
    String key,
    Future<T> Function() load, {
    bool retry = false,
    Duration? age,
  }) {
    final entry = _entries[key];
    if (entry != null &&
        (entry.state == RoadState.queued || entry.state == RoadState.loading)) {
      return;
    }
    if (entry != null &&
        !retry &&
        _now().difference(entry.at) < (age ?? maxAge)) {
      return;
    }
    _entries[key] = _Entry(RoadState.queued, load, _now(), entry?.value);
    _queue.add(key);
    _notify();
    _pump();
  }

  void _pump() {
    while (_active < concurrency && _queue.isNotEmpty) {
      final key = _queue.removeAt(0);
      final entry = _entries[key]!;
      entry.state = RoadState.loading;
      _active++;
      _notify();
      Future<T>.sync(entry.load)
          .then(
            (v) {
              entry
                ..value = v
                ..state = RoadState.ready
                ..at = _now();
            },
            onError: (Object _) {
              entry
                ..state = RoadState.failed
                ..value = null
                ..at = _now();
            },
          )
          .whenComplete(() {
            _active--;
            _notify();
            _pump();
          });
    }
  }
}

/// Fetches a road leg (GET /api/course/leg).
typedef LegLoader = Future<CourseLeg> Function(RoadPair pair);

/// GET /api/course/leg?from=lat,lon&to=lat,lon[&depart=]&geometry=traffic-v3.
LegLoader apiLegLoader(ApiClient api) => (pair) async {
  final a = pair.a, b = pair.b;
  final q = StringBuffer(
    '/course/leg?from=${a.lat.toStringAsFixed(6)},${a.lon.toStringAsFixed(6)}'
    '&to=${b.lat.toStringAsFixed(6)},${b.lon.toStringAsFixed(6)}',
  );
  if (pair.depart != null) q.write('&depart=${pair.depart}');
  q.write('&geometry=traffic-v3');
  return CourseLeg.fromJson(await api.get(q.toString()));
};

/// useRoadLegs — the course builder's view of the shared queue.
class RoadLegs extends ChangeNotifier with WidgetsBindingObserver {
  RoadLegs({
    required LegLoader loader,
    RoadQueue<CourseLeg>? queue,
    this.pollEvery = const Duration(seconds: 60),
    bool observeLifecycle = true,
  }) : _loader = loader,
       queue = queue ?? shared {
    this.queue.addListener(_onQueue);
    if (observeLifecycle) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
  }

  static const liveAge = Duration(seconds: 60);

  /// The app-wide queue (module state on the web).
  static RoadQueue<CourseLeg> shared = RoadQueue<CourseLeg>(maxAge: liveAge);

  /// Tests start from an empty shared queue.
  @visibleForTesting
  static void resetShared() => shared = RoadQueue<CourseLeg>(maxAge: liveAge);
  static final _pairsOf = Expando<Map<String, Set<String>>>();

  /// Predicted legs are not re-fetched for 30 min (like the server cache).
  static const predictedAge = Duration(minutes: 30);

  final LegLoader _loader;
  final RoadQueue<CourseLeg> queue;
  final Duration pollEvery;
  bool _observing = false;

  /// leg → every departure key requested so far (to reuse a nearby value
  /// until the exact departure arrives).
  Map<String, Set<String>> get _byPair => _pairsOf[queue] ??= {};
  List<RoadPair> _pairs = const [];
  String _keys = '';
  bool _enabled = false;
  bool _poll = false;
  Timer? _timer;
  bool _foreground = true;
  bool _disposed = false;

  bool get foreground => _foreground;
  int get version => queue.version;

  void _onQueue() {
    if (!_disposed) notifyListeners();
  }

  /// Updates the requested pairs (useRoadLegs(pairs, enabled, poll)).
  void update(List<RoadPair> pairs, {required bool enabled, bool poll = true}) {
    final keys = pairs.map((p) => p.key).join('|');
    final changed = keys != _keys || enabled != _enabled;
    final pollChanged = changed || poll != _poll;
    _pairs = pairs;
    _keys = keys;
    _enabled = enabled;
    _poll = poll;
    if (changed) _request();
    if (pollChanged) _schedulePoll();
  }

  void _schedulePoll() {
    _timer?.cancel();
    _timer = null;
    if (!_poll || !_enabled) return;
    _timer = Timer.periodic(pollEvery, (_) => refresh());
  }

  /// Re-requests "depart now" Kakao legs while foregrounded.
  void refresh() {
    if (!_foreground || !_enabled) return;
    final live = _pairs.any(
      (p) =>
          p.depart == null &&
          queue.value(roadKey(p.a, p.b))?.provider == 'kakao',
    );
    if (live) _request();
  }

  void _request({bool retry = false}) {
    if (!_enabled) return;
    for (final p in _pairs) {
      if (straightKm(p.a, p.b) < 0.05) continue;
      final key = p.key, pk = legKey(p.a, p.b);
      (_byPair[pk] ??= <String>{}).add(key);
      queue.ensure(
        key,
        () => _loader(p),
        retry: retry,
        age: p.depart != null ? predictedAge : null,
      );
    }
  }

  void retry() => _request(retry: true);

  /// legOf — exact departure value, else the latest value of the same leg.
  CourseLeg? legOf(LatLon a, LatLon b, String? depart) {
    final exact = queue.value(roadKey(a, b, depart));
    if (exact != null) return exact;
    final known = (_byPair[legKey(a, b)] ?? const <String>{}).toList();
    for (var i = known.length - 1; i >= 0; i--) {
      final v = queue.value(known[i]);
      if (v != null) return v;
    }
    return null;
  }

  /// Received (or failed) — nothing more to wait for.
  bool settled(LatLon a, LatLon b, String? depart) {
    final s = queue.state(roadKey(a, b, depart));
    return s == RoadState.ready || s == RoadState.failed;
  }

  List<RoadState?> get _states =>
      {for (final p in _pairs) p.key}.map(queue.state).toList();

  int get pending => _states
      .where((s) => s == RoadState.queued || s == RoadState.loading)
      .length;
  bool get paused => _states.contains(RoadState.failed);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && _poll) refresh();
  }

  /// Test hook for the lifecycle.
  @visibleForTesting
  void setForeground(bool v) => didChangeAppLifecycleState(
    v ? AppLifecycleState.resumed : AppLifecycleState.paused,
  );

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    queue.removeListener(_onQueue);
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
