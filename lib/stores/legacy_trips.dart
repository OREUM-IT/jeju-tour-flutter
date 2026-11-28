/// The pre-port app's device list (`oreum.flutter.saved.v1`: 내 일정 ·
/// 챌린지 기록 saved by the old Flutter screens). Nothing writes it any
/// more; [SavedPlansStore.importLegacy] moves its 등반 일정 (kind 'plan')
/// to 내 여행 and removes each one the server accepted. Kind 'route' stays
/// on the device.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/json.dart';
import 'saved_plans_store.dart' show LegacyTripItems;

/// One saved entry: `{id, title, kind, data, savedAt}`.
class LegacyTripItem {
  const LegacyTripItem({
    required this.id,
    required this.title,
    required this.kind,
    required this.data,
    required this.raw,
  });
  final String id;
  final String title;

  /// 'plan' | 'route' | …
  final String kind;
  final JsonMap data;

  /// The stored JSON, written back unchanged for the entries that stay.
  final JsonMap raw;
}

class LegacyTripList implements LegacyTripItems {
  LegacyTripList(this.preferences);
  final SharedPreferences preferences;
  static const key = 'oreum.flutter.saved.v1';

  /// The stored entries; empty when missing or corrupt (never throws).
  List<LegacyTripItem> get items {
    try {
      final raw = jsonDecode(preferences.getString(key) ?? '[]');
      return [
        for (final m in asMaps(raw))
          if (asString(m['id']).isNotEmpty)
            LegacyTripItem(
              id: asString(m['id']),
              title: asString(m['title']),
              kind: asString(m['kind']),
              data: asMap(m['data']),
              raw: m,
            ),
      ];
    } on FormatException {
      return const [];
    }
  }

  @override
  List<({String id, String title, JsonMap plan})> plans() => [
    for (final i in items)
      if (i.kind == 'plan' && i.data.isNotEmpty)
        (id: i.id, title: i.title, plan: Map<String, dynamic>.from(i.data)),
  ];

  @override
  Future<void> remove(String id) async {
    final rest = [
      for (final i in items)
        if (i.id != id) i.raw,
    ];
    final ok = rest.isEmpty
        ? await preferences.remove(key)
        : await preferences.setString(key, jsonEncode(rest));
    if (!ok) throw StateError('저장 공간을 확인해 주세요.');
  }
}
