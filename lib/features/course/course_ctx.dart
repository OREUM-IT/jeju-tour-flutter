/// CoursePage.tsx CourseCtx — what every course builder tab shares.
library;

import 'package:flutter/widgets.dart';

import '../../app/menus.dart';
import '../../i18n/i18n.dart' show t;
import '../../models/course_place.dart';
import '../../models/crowd.dart';
import '../../models/weather.dart';
import '../../stores/course_draft_store.dart';
import '../../stores/saved_plans_store.dart';
import 'engine/road_queue.dart';
import 'engine/schedule.dart';

/// The draft store with every entry point persisting a Hub place before its
/// id (CoursePage safeStore).
class CourseActions {
  CourseActions(this.store, this.retain, this.flash);
  final CourseDraftStore store;

  /// retainHubPlace — throws a message key when it cannot be stored.
  final Future<void> Function(String id) retain;
  final void Function(String msg) flash;

  CourseDraft get draft => store.draft;
  bool has(String id) => store.has(id);
  void patch(CourseDraft Function(CourseDraft d) fn) => store.patch(fn);
  void remove(String id) => store.remove(id);
  void clear() => store.clear();
  void move(int from, int to) => store.move(from, to);
  void setStay(String id, num rec, num? v) => store.setStay(id, rec, v);

  Future<bool> _keep(String id) async {
    try {
      await retain(id);
      return true;
    } catch (e) {
      flash(t(e is StateError ? e.message : '장소를 담지 못했습니다.'));
      return false;
    }
  }

  Future<void> add(String id) async {
    if (await _keep(id)) store.add(id);
  }

  /// Returns true when the place is now in the course.
  Future<bool> toggle(String id) async {
    if (!store.has(id) && !await _keep(id)) return false;
    return store.toggle(id);
  }

  Future<void> insertAfter(String id, String? after) async {
    if (await _keep(id)) store.insertAfter(id, after);
  }

  Future<void> replace(List<String> ids) async {
    for (final id in ids) {
      if (!await _keep(id)) return;
    }
    store.replace(ids);
  }
}

class CourseCtx {
  const CourseCtx({
    required this.places,
    required this.byId,
    required this.draft,
    required this.store,
    required this.plans,
    required this.schedule,
    required this.weather,
    required this.today,
    required this.flash,
    required this.legs,
    required this.goTab,
    required this.openPlace,
    required this.zoneName,
    required this.crowd,
    this.openTrips,
  });
  final List<CoursePlace> places;
  final Map<String, CoursePlace> byId;
  final CourseDraft draft;
  final CourseActions store;
  final SavedPlansStore plans;
  final Schedule? schedule;
  final WeatherData? weather;
  final String today;
  final void Function(String msg) flash;
  final RoadLegs legs;
  final void Function(CourseTab tab, {CourseCat? cat}) goTab;
  final void Function(BuildContext context, String id) openPlace;
  final String Function(String zone) zoneName;
  final CrowdForecast? crowd;
  final VoidCallback? openTrips;

  List<CoursePlace> get coursePlaces => [
    for (final id in draft.placeIds) ?byId[id],
  ];
}
