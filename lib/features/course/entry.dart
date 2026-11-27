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
/// STUB: until WP3 lands this hosts the pre-port 코스 빌더
/// (lib/features/builder.dart) so nothing is lost.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/legacy.dart';
import '../../app/menus.dart';
import '../builder.dart';

class CourseEntry extends ConsumerWidget {
  const CourseEntry({super.key, this.request});
  final CourseRequest? request;

  @override
  Widget build(BuildContext context, WidgetRef ref) => BuilderPage(
    api: ref.watch(legacyApiProvider),
    store: ref.watch(tripStoreProvider),
  );
}
