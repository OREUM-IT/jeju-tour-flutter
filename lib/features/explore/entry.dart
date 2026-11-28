/// ENTRY SLOT — WP4 (코스 빌더의 지도 · 장소 탭). Owned by WP4: replace this
/// file only.
///
/// Fixed signature (keep it):
///
/// ```dart
/// Widget buildExploreMapTab({
///   Key? key,
///   CourseCat? cat,          // preset category (null + allCats = 'all')
///   bool allCats = false,
///   CourseBadge? badge,      // preset label
///   ListBadge? listBadge,    // or 인기 관광지 / 관심 (when badge is null)
///   int nonce = 0,           // changes on every openPlaces request
/// });
/// ```
///
/// Embedded by the WP3 course builder. The tab is a shrink-wrapped Column:
/// put it inside the builder's page scroll view.
///
/// WP4 exports for the builder (optional): [exploreCourseOverlayProvider]
/// — publish the schedule as a [MapCourse] (days, stops, legs split into
/// road / access / straight) so the map draws real road legs; while it is
/// null the map draws the draft in order with dashed (unverified) lines.
/// [exploreLegsStatusProvider] — the road-leg status line (pending, paused,
/// retry).
library;

import 'package:flutter/widgets.dart';

import '../../models/course_place.dart';
import 'map_tab.dart';

export 'course_map.dart'
    show
        CourseMap,
        MapCourse,
        MapCourseDay,
        MapCourseStop,
        MapLine,
        MapLineKind;
export 'map_tab.dart'
    show exploreCourseOverlayProvider, exploreLegsStatusProvider;

Widget buildExploreMapTab({
  Key? key,
  CourseCat? cat,
  bool allCats = false,
  CourseBadge? badge,
  ListBadge? listBadge,
  int nonce = 0,
}) => ExploreMapTab(
  key: key,
  cat: cat,
  allCats: allCats,
  badge: badge,
  listBadge: listBadge,
  nonce: nonce,
);
