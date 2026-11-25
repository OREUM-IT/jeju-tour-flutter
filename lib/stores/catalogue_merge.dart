import '../models/course_place.dart';
import 'charging_corrections.dart';
import 'hub_places_store.dart' show HubPlaceRefresh;

/// shared/course-catalogue.ts mergeCourseCatalogue — adds Hub catalogue
/// places to the base catalogue. An existing entry keeps its fields, except
/// that a fresh Hub record's coordinates/zone/info always win (an older saved
/// course must not mask them) and its `hub` block is refreshed.
List<CoursePlace> mergeCourseCatalogue(
  List<CoursePlace> base,
  List<CoursePlace> extras, {
  HubPlaceRefresh? refresh,
}) {
  final fix = refresh ?? ChargingCorrections.instance.refresh;
  final map = <String, CoursePlace>{for (final p in base) p.id: fix(p)};
  for (final input in extras) {
    final p = fix(input);
    final existing = map[p.id];
    if (existing == null) {
      map[p.id] = p;
      continue;
    }
    final hubGeometry = p.id == p.hub?.recordId && p.id.startsWith('hub-');
    final merged = <String, dynamic>{
      ...p.toJson(),
      ...existing.toJson(),
      if (hubGeometry) ...{
        'lat': p.lat.isFinite ? p.lat : null,
        'lon': p.lon.isFinite ? p.lon : null,
        'zone': p.zone,
        'info': p.info,
      },
      'hub': (p.hub ?? existing.hub)?.toJson(),
    };
    map[p.id] = CoursePlace.tryParse(merged) ?? existing;
  }
  return map.values.toList();
}

/// usePlaces.ts — located imported places first, then the base catalogue
/// (first id wins); byCat counts the new ids.
({List<CoursePlace> places, Map<String, int> byCat}) withImportedPlaces(
  List<CoursePlace> base,
  Map<String, int> byCat,
  List<CoursePlace> imported,
) {
  final located = imported.where((p) => p.located).toList();
  final out = <String, CoursePlace>{};
  for (final p in [...located, ...base]) {
    out.putIfAbsent(p.id, () => p);
  }
  final counts = {...byCat};
  final known = {for (final p in base) p.id};
  for (final p in located) {
    if (!known.contains(p.id)) {
      counts[p.cat.name] = (counts[p.cat.name] ?? 0) + 1;
    }
  }
  return (places: out.values.toList(), byCat: counts);
}
