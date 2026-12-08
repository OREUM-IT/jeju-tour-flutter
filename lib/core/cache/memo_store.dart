import 'dart:async';

import 'package:flutter/foundation.dart';

/// Snapshot of a [MemoStore] (the web's `{data, loading, error, at}`).
@immutable
class MemoState<T> {
  const MemoState({this.data, this.loading = false, this.error, this.at});
  final T? data;
  final bool loading;
  final Object? error;

  /// When [data] was last loaded.
  final DateTime? at;

  /// Loading with nothing to show yet (web `useStore`: `loading && !data`).
  bool get initialLoading => loading && data == null;
}

/// One shared value fetched on demand (client/features/course/usePlaces.ts
/// `makeStore`): TTL, in-flight de-duplication, forced reload, listeners.
///
/// Errors keep the last good [MemoState.data]. Listeners hear of the start
/// of a load after the code that started it has returned (see
/// `_setStarted`), of its result when it arrives.
class MemoStore<T> extends ChangeNotifier
    implements ValueListenable<MemoState<T>> {
  MemoStore(this._fetch, {required this.ttl, DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final Future<T> Function() _fetch;

  /// How long a loaded value stays fresh ([forever] = once per session).
  final Duration ttl;
  final DateTime Function() _now;

  /// TTL used for values loaded once per session.
  static const forever = Duration(days: 36500);

  MemoState<T> _state = const MemoState();
  Future<T>? _inflight;

  @override
  MemoState<T> get value => _state;
  T? get data => _state.data;

  bool get isFresh {
    final at = _state.at;
    return _state.data != null && at != null && _now().difference(at) < ttl;
  }

  bool _startNoticeDue = false;
  bool _disposed = false;

  void _set(MemoState<T> s) {
    _state = s;
    _startNoticeDue = false;
    notifyListeners();
  }

  /// Sets the "loading" state of a load that starts now and tells the
  /// listeners once the caller's synchronous work is over (a microtask).
  ///
  /// [get] and [load] are called from `initState`, from `build` and from
  /// provider bodies, that is while widgets are building; a listener in
  /// another part of the tree (a [ValueListenableBuilder], a `setState`, a
  /// provider) must not be marked in the middle of that build ("setState() or
  /// markNeedsBuild() called during build"). The web has no such case:
  /// usePlaces.ts `useStore` starts the load in an effect, after render, and
  /// React schedules what the subscribers do with `set({loading: true})`.
  ///
  /// [value] changes at once. The notice comes before the one of the loaded
  /// value or of the error (no fetch answers ahead of a microtask scheduled
  /// before it started) and is dropped when a later state was announced
  /// first ([put], [invalidate]) or the store is disposed.
  void _setStarted(MemoState<T> s) {
    _state = s;
    if (_startNoticeDue) return;
    _startNoticeDue = true;
    scheduleMicrotask(() {
      if (!_startNoticeDue || _disposed) return;
      _startNoticeDue = false;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Starts a load unless one is running or the value is still fresh
  /// (web `load(force)`; fire and forget).
  void load({bool force = false}) {
    unawaited(get(force: force).then<void>((_) {}, onError: (_) {}));
  }

  /// Returns the value, fetching when stale or [force]d. Concurrent callers
  /// share one request. Safe to call while widgets are building: the request
  /// starts and [value] turns to loading at once, the listeners are told
  /// right after the caller.
  Future<T> get({bool force = false}) {
    final inflight = _inflight;
    if (inflight != null) return inflight;
    if (!force && isFresh) return Future.value(_state.data as T);
    _setStarted(
      MemoState(
        data: _state.data,
        loading: true,
        error: _state.error,
        at: _state.at,
      ),
    );
    final job = _fetch().then(
      (data) {
        _set(MemoState(data: data, at: _now()));
        return data;
      },
      onError: (Object e, StackTrace st) {
        _set(MemoState(data: _state.data, error: e, at: _state.at));
        Error.throwWithStackTrace(e, st);
      },
    );
    _inflight = job;
    job.then<void>((_) {}, onError: (_) {}).whenComplete(() {
      if (identical(_inflight, job)) _inflight = null;
    });
    return job;
  }

  /// Replaces the cached value (e.g. after a local mutation).
  void put(T data) => _set(MemoState(data: data, at: _now()));

  /// Forgets the value; the next [get] fetches again.
  void invalidate() => _set(const MemoState());
}

/// A bounded map of [MemoStore]-like entries keyed by path
/// (client/lib/kma-client.ts: TTL per read, in-flight de-dup, listeners per
/// key, oldest entry dropped past [maxEntries]).
class KeyedMemo<T> {
  KeyedMemo(
    this._fetch, {
    required this.ttl,
    this.maxEntries = 80,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final Future<T> Function(String key) _fetch;
  final Duration ttl;
  final int maxEntries;
  final DateTime Function() _now;

  final _values = <String, ({DateTime at, T data})>{};
  final _pending = <String, Future<T>>{};
  final _listeners = <String, Set<void Function(T)>>{};

  /// Cached value for [key] regardless of age.
  T? peek(String key) => _values[key]?.data;
  int get length => _values.length;

  /// Subscribes to every fresh value for [key]; returns the unsubscribe.
  VoidCallback subscribe(String key, void Function(T data) listener) {
    final set = _listeners.putIfAbsent(key, () => {});
    set.add(listener);
    return () {
      set.remove(listener);
      if (set.isEmpty) _listeners.remove(key);
    };
  }

  Future<T> read(String key, {Duration? ttl, bool refresh = false}) {
    final inflight = _pending[key];
    if (inflight != null) return inflight;
    final cached = _values[key];
    if (!refresh &&
        cached != null &&
        _now().difference(cached.at) < (ttl ?? this.ttl)) {
      return Future.value(cached.data);
    }
    final job = _fetch(key).then((data) {
      // Same as the web Map: an existing key keeps its insertion position.
      _values[key] = (at: _now(), data: data);
      for (final l in [...?_listeners[key]]) {
        l(data);
      }
      while (_values.length > maxEntries) {
        _values.remove(_values.keys.first);
      }
      return data;
    });
    _pending[key] = job;
    job.then<void>((_) {}, onError: (_) {}).whenComplete(() {
      _pending.remove(key);
    });
    return job;
  }

  void clear() => _values.clear();
}
