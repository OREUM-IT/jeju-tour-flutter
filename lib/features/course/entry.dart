/// ENTRY SLOT — WP3 (코스 만들기). Owned by WP3: replace this file only.
///
/// Fixed signature (the router builds it; keep it):
///
/// ```dart
/// const CourseEntry({Key? key, CourseRequest? request});
///     // '/course?tab=map|course|info|basket|recommend|itinerary&cat=&badge=&n='.
///     // [request] changes (new nonce) on every openCourse/openPlaces call;
///     // null when /course is opened without a tab.
///     // The 지도 tab embeds buildExploreMapTab() from features/explore/entry.dart.
/// ```
///
/// The web's CoursePage (client/features/course) — see course_page.dart.
///
/// Also exported: the schedule engine (schedule.ts buildSchedule) for the
/// community composer's course snapshot (itinerary.ts snapshotCourse).
library;

import 'package:flutter/widgets.dart';

import '../../app/menus.dart';
import 'course_page.dart';

export 'engine/schedule.dart' show DayPlan, Schedule, buildSchedule, noLegs;

class CourseEntry extends StatelessWidget {
  const CourseEntry({super.key, this.request});
  final CourseRequest? request;

  @override
  Widget build(BuildContext context) => CoursePage(request: request);
}
