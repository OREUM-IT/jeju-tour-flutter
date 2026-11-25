import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/categories.dart' show zoneKeys;
import '../models/course_place.dart';
import '../models/json.dart';
import 'charging_corrections.dart';

/// Fix applied to every restored place (charging repairs by default).
typedef HubPlaceRefresh = CoursePlace Function(CoursePlace place);

CoursePlace _keep(CoursePlace p) => p;

/// shared/hub-facts.ts hubFactUrl — only reviewed operator evidence links.
String? hubFactUrl(Object? value) {
  if (value is! String || value.length > 600) return null;
  final url = Uri.tryParse(value);
  if (url == null || url.scheme != 'https' || url.userInfo.isNotEmpty) {
    return null;
  }
  const hosts = {
    'plug.kepco.co.kr',
    'evc.kepco.co.kr',
    'www.data.go.kr',
    'jejudatahub.net',
  };
  if (!hosts.contains(url.host) || url.hasPort) return null;
  return url.toString();
}

final _placeId = RegExp(
  r'^hub-(oreum|camping|lodging|charging|fuel)-[a-f0-9]{24}$',
);
final _recordId = RegExp(r'^hub-[a-z]+-[a-f0-9]{24}$');

String _cut(String s, int n) => s.length > n ? s.substring(0, n) : s;

/// shared/hub-places.ts parseHubPlacesWith — validates stored Hub places
/// (max 2000, Jeju bounds, known zone/category). A Google-geocoded place
/// stored without coordinates comes back with NaN lat/lon ("pending").
List<CoursePlace> parseHubPlaces(
  Object? raw, [
  HubPlaceRefresh refresh = _keep,
]) {
  if (raw is! List) return const [];
  final out = <String, CoursePlace>{};
  for (final item in raw.take(2000)) {
    if (item is! Map) continue;
    final p = asMap(item);
    final google = p['coordinateSource'] == 'google';
    final pending = google && p['lat'] == null && p['lon'] == null;
    final id = p['id'], name = p['name'], lat = p['lat'], lon = p['lon'];
    final cat = p['cat'], zone = p['zone'];
    if (id is! String || !_placeId.hasMatch(id)) continue;
    if (name is! String || name.trim().isEmpty || name.length > 400) continue;
    if (!pending) {
      if (lat is! num || !lat.isFinite || lat < 33 || lat > 34) continue;
      if (lon is! num || !lon.isFinite || lon < 126 || lon > 127) continue;
    }
    if (!['heal', 'activity', 'stay'].contains(cat)) continue;
    if (!zoneKeys.contains(zone)) continue;
    final c = enumByName(CourseCat.values, cat)!;
    PlaceHub? hub;
    final h = asMapOrNull(p['hub']);
    final hk = enumByName(HubKind.values, h?['kind']);
    if (h != null &&
        hk != null &&
        h['recordId'] is String &&
        _recordId.hasMatch(h['recordId'] as String)) {
      hub = PlaceHub(
        kind: hk,
        recordId: h['recordId'] as String,
        address: _cut('${h['address'] ?? ''}', 400),
        asOf: _cut('${h['asOf'] ?? ''}', 40),
        facts: asMaps(h['facts'])
            .where((f) => f['label'] is String && f['value'] is String)
            .take(16)
            .map(
              (f) => HubFact(
                f['label'] as String,
                f['value'] as String,
                hubFactUrl(f['url']),
              ),
            )
            .toList(),
      );
    }
    final stay = p['stay'];
    final kid = p['kid'];
    final place = CoursePlace(
      id: id,
      name: name,
      lat: pending ? double.nan : (lat as num).toDouble(),
      lon: pending ? double.nan : (lon as num).toDouble(),
      cat: c,
      zone: zone as String,
      kind: p['kind'] is String ? _cut(p['kind'] as String, 100) : null,
      hub: hub,
      coordinateSource: google ? 'google' : null,
      stay: c == CourseCat.stay
          ? 0
          : stay is num && stay >= 15 && stay <= 600
          ? stay.round()
          : 60,
      indoor: c == CourseCat.stay,
      nature: c == CourseCat.heal,
      phone: p['phone'] is String ? _cut(p['phone'] as String, 40) : null,
      kid: kid is String && RegExp(r'^\d+$').hasMatch(kid) ? kid : null,
      info: p['info'] is String ? _cut(p['info'] as String, 1200) : null,
    );
    out[id] = refresh(place);
  }
  return out.values.toList();
}

/// serializeHubPlaces — Google geocodes are stored without coordinates.
String serializeHubPlaces(List<CoursePlace> places) => jsonEncode([
  for (final p in places)
    if (p.isGoogle) {...p.toJson(), 'lat': null, 'lon': null} else p.toJson(),
]);

/// reconcileHubPlaces — keeps this run's resolved Google location when
/// another writer stored the same identity/address without coordinates.
List<CoursePlace> reconcileHubPlaces(
  List<CoursePlace> current,
  List<CoursePlace> incoming,
) {
  final byId = {for (final p in current) p.id: p};
  return [
    for (final p in incoming)
      if (p.isGoogle && !p.lat.isFinite)
        (() {
          final old = byId[p.id];
          return old != null &&
                  old.isGoogle &&
                  old.located &&
                  p.hub?.address == old.hub?.address
              ? p.copyWith(lat: old.lat, lon: old.lon)
              : p;
        })()
      else
        p,
  ];
}

/// Stores Hub places the traveller imported (prefs 'oreum-hub-places-v1'),
/// shared by drafts, saved plans and bookmarks.
class HubPlacesStore extends ChangeNotifier
    implements ValueListenable<List<CoursePlace>> {
  HubPlacesStore(this._prefs, {HubPlaceRefresh? refresh})
    : _refresh = refresh ?? ChargingCorrections.instance.refresh {
    _value = _read();
    // Like the web: load the repair table only when a charging place is
    // stored, then fix the values already read (storage is not rewritten).
    final charging = _value.any((p) => p.hub?.kind == HubKind.charging);
    if (refresh == null && charging && !ChargingCorrections.instance.loaded) {
      ChargingCorrections.instance.load().then((_) {
        if (!_disposed) refreshLoaded();
      }, onError: (_) {});
    }
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  static const key = 'oreum-hub-places-v1';
  static const maxPlaces = 2000;
  static const tooMany = '저장 가능한 공공자료 장소 수를 초과했습니다.';
  static const storageFull = '브라우저 저장 공간이 부족해 장소를 저장하지 못했습니다.';
  static const noLocation = '장소 위치를 확인하지 못했습니다.';

  final SharedPreferences _prefs;
  final HubPlaceRefresh _refresh;
  late List<CoursePlace> _value;

  @override
  List<CoursePlace> get value => _value;

  List<CoursePlace> _read() {
    try {
      final s = _prefs.getString(key);
      return parseHubPlaces(s == null ? null : jsonDecode(s), _refresh);
    } catch (_) {
      return const [];
    }
  }

  /// Parses a stored/cloud list with this store's refresh rule.
  List<CoursePlace> parse(Object? raw) => parseHubPlaces(raw, _refresh);

  /// Re-applies the refresh (after [ChargingCorrections.load]) without writing.
  void refreshLoaded() {
    _value = _value.map(_refresh).toList();
    notifyListeners();
  }

  Future<void> _persist(List<CoursePlace> next) async {
    bool ok;
    try {
      ok = await _prefs.setString(key, serializeHubPlaces(next));
    } catch (_) {
      ok = false;
    }
    if (!ok) throw StateError(storageFull);
    _value = next;
    notifyListeners();
  }

  /// retainHubPlace — save the place BEFORE adding its id to a draft.
  Future<void> retain(CoursePlace place) async {
    // Validated with its coordinates (a Google geocode keeps them in memory;
    // serializeHubPlaces drops them on disk).
    final valid = parse([place.toJson()]);
    final resolved = valid.isEmpty ? null : valid.first;
    if (resolved == null || !resolved.located) throw StateError(noLocation);
    final next = [..._value.where((p) => p.id != resolved.id), resolved];
    if (next.length > maxPlaces) throw StateError(tooMany);
    await _persist(next);
  }

  /// restoreThemePlaces — restore saved Hub identities before applying a
  /// personal theme.
  Future<void> restoreThemePlaces(List<CoursePlace> places) async {
    final incoming = parse(jsonDecode(serializeHubPlaces(places)));
    if (incoming.isEmpty) return;
    final restored = reconcileHubPlaces(_value, incoming);
    final merged = {
      for (final p in [..._value, ...restored]) p.id: p,
    };
    final next = merged.values.toList();
    if (next.length > maxPlaces) throw StateError(tooMany);
    await _persist(next);
  }

  /// Merge restored plan places (store.ts load) — new ids win.
  Future<void> mergeRestored(List<CoursePlace> places) async {
    final restored = parse(jsonDecode(serializeHubPlaces(places)));
    if (restored.isEmpty) return;
    final merged = {
      for (final p in [..._value, ...restored]) p.id: p,
    };
    try {
      await _persist(merged.values.toList());
    } catch (_) {
      _value = merged.values.toList();
      notifyListeners();
    }
  }

  /// Places that belong to [ids] (store.ts savedPlaces).
  List<CoursePlace> placesFor(Iterable<String> ids) {
    final set = ids.toSet();
    return _value.where((p) => set.contains(p.id)).toList();
  }
}
