/// 글에 붙일 일정 사본 (client/features/community/itinerary.ts).
library;

import '../../core/kst.dart';
import '../../models/categories.dart';
import '../../models/course_draft.dart';
import '../../models/course_place.dart';
import '../../models/json.dart';
import '../../models/plan.dart';
import 'community_model.dart';

CommunityItinerary? _accept(CommunityItinerary v) =>
    itineraryOrNull(v.toJson());

/// snapshotCourse — a saved course as a public itinerary. Dates are never
/// invented. The web splits the days with the course schedule engine
/// (buildSchedule, WP3); without it the stops are spread over the trip's
/// days in course order (lodging closes its day).
CommunityItinerary? snapshotCourse(
  SavedPlan plan,
  List<CoursePlace> catalog, {
  String? today,
}) {
  final known = <String, CoursePlace>{};
  for (final p in [...catalog, ...?plan.places]) {
    if (p.lat.isFinite && p.lon.isFinite) known[p.id] = p;
  }
  final ordered = [
    for (final id in plan.draft.placeIds)
      if (known[id] != null) known[id]!,
  ];
  if (ordered.isEmpty) return null;
  ItineraryStop named(CoursePlace p) =>
      ItineraryStop(p.name, placeCategory(p).label);
  final start = plan.draft.startDate;
  final end = plan.draft.endDate;
  var count = 1;
  if (start != null && end != null) {
    try {
      count = (Kst.daysBetween(start, end) + 1).clamp(1, 14);
    } catch (_) {
      count = 1;
    }
  }
  final visits = ordered.where((p) => p.cat != CourseCat.stay).toList();
  final stays = ordered.where((p) => p.cat == CourseCat.stay).toList();
  final days = <ItineraryDay>[];
  if (count > 1 && visits.isNotEmpty) {
    final per = (visits.length / count).ceil();
    for (var d = 0; d < count; d++) {
      final chunk = visits.skip(d * per).take(per).map(named).toList();
      if (d < count - 1 && stays.isNotEmpty) {
        chunk.add(named(stays[d < stays.length ? d : stays.length - 1]));
      }
      final stops = chunk.take(24).toList();
      if (stops.isEmpty) continue;
      days.add(
        ItineraryDay(d + 1, start != null ? Kst.addDays(start, d) : '', stops),
      );
    }
  }
  if (days.isEmpty) {
    final stops = ordered.map(named).take(24).toList();
    days.add(ItineraryDay(1, start ?? '', stops));
  }
  final title = plan.name.trim();
  if (title.isEmpty) return null;
  return _accept(
    CommunityItinerary(
      kind: 'course',
      title: title.length > 40 ? title.substring(0, 40) : title,
      startDate: start ?? '',
      endDate: start != null && end != null ? end : '',
      days: days,
    ),
  );
}

final _iso = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// snapshotHike — the saved hike's days and step names only.
CommunityItinerary? snapshotHike(SavedProduct item) {
  String clean(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
  final fromPlan = <ItineraryDay>[];
  for (final day in item.plan?.days ?? const <PlanDay>[]) {
    final stops = <ItineraryStop>[];
    for (final step in day.steps) {
      final placeName = asString(step.place?.raw['name']);
      final name = clean(placeName.isNotEmpty ? placeName : step.title);
      if (name.isNotEmpty) {
        stops.add(
          ItineraryStop(name.length > 80 ? name.substring(0, 80) : name, ''),
        );
      }
    }
    final date = _iso.hasMatch(day.date) ? day.date : '';
    if (stops.isNotEmpty && day.day >= 1 && day.day <= 14) {
      fromPlan.add(ItineraryDay(day.day, date, stops.take(24).toList()));
    }
  }
  var days = fromPlan;
  if (days.isEmpty) {
    final start = item.request.startDate;
    final stops = [
      for (final h in asStrings(item.summary['highlights']))
        if (clean(h).isNotEmpty)
          ItineraryStop(
            clean(h).length > 80 ? clean(h).substring(0, 80) : clean(h),
            '',
          ),
    ].take(24).toList();
    days = [
      if (stops.isNotEmpty)
        ItineraryDay(1, _iso.hasMatch(start) ? start : '', stops),
    ];
  }
  final t0 = item.title.trim().isNotEmpty
      ? item.title.trim()
      : asString(item.summary['title']).trim();
  if (days.isEmpty || t0.isEmpty) return null;
  final dates = [
    for (final d in days)
      if (d.date.isNotEmpty) d.date,
  ]..sort();
  return _accept(
    CommunityItinerary(
      kind: 'hike',
      title: t0.length > 40 ? t0.substring(0, 40) : t0,
      startDate: dates.isEmpty ? '' : dates.first,
      endDate: dates.length > 1 ? dates.last : '',
      days: days,
    ),
  );
}
