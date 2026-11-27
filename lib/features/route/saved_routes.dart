/// 내 경로 — saved on this device. The web's POST/DELETE /api/routes is one
/// global, unauthenticated list (plan.json risks), so the app keeps routes
/// locally instead (SavedRoute shape).
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/prefs.dart';
import '../../models/json.dart';
import 'route_logic.dart';

class SavedRoute {
  const SavedRoute(this.raw);
  final JsonMap raw;
  int get id => asInt(raw['id']);
  String get name => asString(raw['name']);
  RpMode get mode => RpMode.parse(raw['mode']) ?? RpMode.foot;
  String get color => asString(raw['color'], '#dc2626');
  List<Pair>? get points =>
      raw['points'] is List ? asPairs(raw['points']) : null;
  List<Pair>? get track => raw['track'] is List ? asPairs(raw['track']) : null;
  num? get distanceKm =>
      asDoubleOrNull(asMapOrNull(raw['stats'])?['distanceKm']);
}

List<List<double>> pairsJson(List<Pair> xs) => [
  for (final p in xs) [p.lat, p.lon],
];

class SavedRoutesStore extends ChangeNotifier {
  SavedRoutesStore(this._prefs) {
    _load();
  }
  static const key = 'oreum-routes';
  static const max = 50;
  final SharedPreferences _prefs;
  List<SavedRoute> _items = [];
  List<SavedRoute> get items => List.unmodifiable(_items);

  void _load() {
    try {
      _items = asMaps(
        jsonDecode(_prefs.getString(key) ?? '[]'),
      ).map(SavedRoute.new).toList();
    } catch (_) {
      _items = [];
    }
  }

  Future<void> _persist() async {
    try {
      await _prefs.setString(key, jsonEncode([for (final r in _items) r.raw]));
    } catch (_) {
      // 저장 불가 — 화면 상태로만
    }
    notifyListeners();
  }

  Future<SavedRoute> save({
    required String name,
    required RpMode mode,
    required String color,
    List<Pair>? points,
    List<Pair>? track,
    JsonMap? stats,
  }) async {
    final now = DateTime.now();
    final r = SavedRoute({
      'id': now.microsecondsSinceEpoch,
      'name': name,
      'mode': mode.name,
      'color': color,
      'points': points == null ? null : pairsJson(points),
      'track': track == null ? null : pairsJson(track),
      'stats': stats,
      'createdAt': now.toUtc().toIso8601String(),
    });
    _items = [r, ..._items].take(max).toList();
    await _persist();
    return r;
  }

  Future<void> remove(int id) async {
    _items = _items.where((r) => r.id != id).toList();
    await _persist();
  }
}

final savedRoutesProvider = ChangeNotifierProvider<SavedRoutesStore>(
  (ref) => SavedRoutesStore(ref.watch(sharedPreferencesProvider)),
);
