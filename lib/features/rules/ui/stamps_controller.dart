/// 에코 스탬프 state (client/features/rules/EcoStamps.tsx logic): device book
/// in prefs `oreum-eco-stamps` when signed out; account book through
/// /api/member/eco-stamps when signed in, with optimistic toggles, a per-key
/// pending set, an owner guard against stale responses, and an explicit
/// import that clears the device copy only after a successful POST.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/eco_stamps.dart';
import '../engine/stamps_api.dart';

/// The device copy (localStorage → SharedPreferences, same key and JSON).
class DeviceStamps {
  DeviceStamps(this._prefs);
  final SharedPreferences? _prefs;

  StampBook load() {
    try {
      return parseBook(_prefs?.getString(stampStorageKey));
    } catch (_) {
      return {};
    }
  }

  void save(StampBook book) {
    try {
      if (book.isNotEmpty) {
        _prefs?.setString(stampStorageKey, jsonEncode(book));
      } else {
        _prefs?.remove(stampStorageKey);
      }
    } catch (_) {
      // 저장할 수 없으면 이 화면에서만 유지한다.
    }
  }
}

enum StampStatus { loading, ready, error }

typedef StampError = ({String key, Map<String, Object?>? vars});

class StampsController extends ChangeNotifier {
  StampsController({
    required this.device,
    required this.api,
    required this.today,
  });

  final DeviceStamps device;
  final StampsApi? api;
  String today;

  StampBook book = {};

  /// The device stamps — the screen's book when signed out; only offered for
  /// import when signed in.
  StampBook deviceBook = {};
  StampStatus status = StampStatus.loading;
  StampError? error;
  final Set<String> pending = {};
  bool busy = false;

  String? _owner;
  bool _authLoading = true;
  int _gen = 0;
  bool _disposed = false;

  String? get owner => _owner;
  bool get ready => status == StampStatus.ready;
  int get count => book.length;
  int get deviceCount => deviceBook.length;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// On user / auth-loading change (and retry).
  Future<void> setUser(
    String? userId, {
    required bool authLoading,
    bool force = false,
  }) async {
    if (!force && userId == _owner && authLoading == _authLoading && _gen > 0) {
      return;
    }
    final gen = ++_gen;
    _owner = userId;
    _authLoading = authLoading;
    final local = device.load();
    deviceBook = local;
    error = null;
    pending.clear();
    if (authLoading) {
      status = StampStatus.loading;
      _notify();
      return;
    }
    if (userId == null || api == null) {
      book = local;
      status = StampStatus.ready;
      _notify();
      return;
    }
    book = {};
    status = StampStatus.loading;
    _notify();
    try {
      final b = await api!.fetch(userId);
      if (gen != _gen || _owner != userId) return;
      book = b;
      status = StampStatus.ready;
    } catch (e) {
      if (gen != _gen || _owner != userId) return;
      status = StampStatus.error;
      error = stampErrorKey(e);
    }
    _notify();
  }

  Future<void> retry() =>
      setUser(_owner, authLoading: _authLoading, force: true);

  Future<void> toggle(String key) async {
    final me = _owner;
    if (me == null || api == null) {
      book = toggleStamp(book, key, today);
      device.save(book);
      deviceBook = {...book};
      _notify();
      return;
    }
    if (!ready || pending.contains(key)) return;
    final had = book[key];
    book = toggleStamp(book, key, today);
    error = null;
    pending.add(key);
    _notify();
    try {
      if (had != null) {
        await api!.delete(me, key);
      } else {
        final date = await api!.put(me, key, today);
        // 서버가 남긴 날(이미 있던 키면 처음 찍은 날)로 맞춘다.
        if (_owner == me && date != null && book.containsKey(key)) {
          book = {...book, key: date};
        }
      }
    } catch (e) {
      if (_owner != me) return;
      final n = {...book};
      if (had != null) {
        n[key] = had;
      } else {
        n.remove(key);
      }
      book = n;
      error = stampErrorKey(e);
    } finally {
      if (_owner == me) pending.remove(key);
      _notify();
    }
  }

  /// 스탬프 모두 지우기 (the screen confirms first).
  Future<void> clear() async {
    final me = _owner;
    if (me == null || api == null) {
      book = {};
      device.save({});
      deviceBook = {};
      _notify();
      return;
    }
    busy = true;
    error = null;
    _notify();
    try {
      await api!.clear(me);
      if (_owner == me) book = {};
    } catch (e) {
      if (_owner == me) error = stampErrorKey(e);
    } finally {
      if (_owner == me) busy = false;
      _notify();
    }
  }

  /// 이 기기의 스탬프를 계정으로 — 성공한 뒤에만 이 기기에서 지운다.
  Future<void> importDevice() async {
    final me = _owner;
    if (me == null || api == null || deviceBook.isEmpty) return;
    busy = true;
    error = null;
    _notify();
    try {
      final r = await api!.import(me, deviceBook);
      if (_owner != me) return;
      book = r.stamps;
      device.save({});
      deviceBook = {};
      if (r.limited > 0) {
        error = (
          key: '스탬프는 {n}개까지 모을 수 있어 일부는 옮기지 못했어요.',
          vars: {'n': stampLimit},
        );
      }
    } catch (e) {
      if (_owner == me) error = stampErrorKey(e);
    } finally {
      if (_owner == me) busy = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
