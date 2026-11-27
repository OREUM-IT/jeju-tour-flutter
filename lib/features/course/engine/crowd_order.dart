import '../../../models/course_draft.dart';
import '../../../models/course_place.dart';
import '../../../models/crowd.dart';
import 'schedule.dart';

const _movable = {CourseCat.sea, CourseCat.heal, CourseCat.herit};

/// crowd-order.ts crowdOrder — explicit recommendation/tidy action only:
/// a bounded local search that swaps attractions between days when the
/// forecast says the new days are quieter (Δ < −5) without dropping stops,
/// adding late stops or lengthening the trip.
List<String> crowdOrder(
  CourseDraft draft,
  List<CoursePlace> all,
  String today,
  CrowdForecast? forecast, [
  LegLookup legOf = noLegs,
]) {
  if (forecast == null || !forecast.ok || forecast.start == null) {
    return draft.placeIds;
  }
  final byId = {for (final p in all) p.id: p};
  Schedule evaluate(List<String> ids) => buildSchedule(
    draft.copyWith(placeIds: ids),
    [for (final id in ids) ?byId[id]],
    legOf,
    today,
  );
  double? rate(String id, String date) =>
      forecastRate(forecast.start, forecast.places[id], date);
  bool movable(CoursePlace? p) => p != null && _movable.contains(p.cat);
  var ids = [...draft.placeIds];
  var best = evaluate(ids);
  final base = best;
  final baseLate = base.days.expand((d) => d.stops).where((s) => s.late).length;
  for (var pass = 0; pass < 3; pass++) {
    var improved = false;
    final slots = [
      for (final day in best.days)
        for (final s in day.stops) (id: s.place.id, date: day.date),
    ];
    for (var i = 1; i < ids.length && i < 40 && !improved; i++) {
      for (var j = i + 1; j < ids.length && j < 40 && !improved; j++) {
        if (!movable(byId[ids[i]]) || !movable(byId[ids[j]])) continue;
        final left = slots.where((s) => s.id == ids[i]).firstOrNull;
        final right = slots.where((s) => s.id == ids[j]).firstOrNull;
        if (left == null || right == null || left.date == right.date) continue;
        final candidate = [...ids];
        candidate[i] = ids[j];
        candidate[j] = ids[i];
        final next = evaluate(candidate);
        if (next.dropped.length > base.dropped.length ||
            next.count < base.count ||
            next.minutes > base.minutes + 20 ||
            next.km > base.km * 1.1 + 1) {
          continue;
        }
        final nextSlots = [
          for (final day in next.days)
            for (final s in day.stops)
              (id: s.place.id, date: day.date, late: s.late),
        ];
        if (nextSlots.where((s) => s.late).length > baseLate) continue;
        double delta = 0;
        var comparable = true;
        for (final old in slots) {
          final n = nextSlots.where((s) => s.id == old.id).firstOrNull;
          if (n == null) {
            comparable = false;
            break;
          }
          if (old.date == n.date) continue;
          if (!movable(byId[old.id])) {
            comparable = false;
            break;
          }
          final a = rate(old.id, old.date), b = rate(old.id, n.date);
          if (a == null || b == null) {
            comparable = false;
            break;
          }
          delta += b - a;
        }
        if (comparable && delta < -5) {
          ids = candidate;
          best = next;
          improved = true;
        }
      }
    }
    if (!improved) break;
  }
  return ids;
}
