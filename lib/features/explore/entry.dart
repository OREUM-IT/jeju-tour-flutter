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
///   int nonce = 0,           // changes on every openPlaces request
/// });
/// ```
///
/// Embedded by the WP3 course builder.
library;

import 'package:flutter/widgets.dart';

import '../../app/entry_placeholder.dart';
import '../../models/course_place.dart';

Widget buildExploreMapTab({
  Key? key,
  CourseCat? cat,
  bool allCats = false,
  CourseBadge? badge,
  int nonce = 0,
}) => EntryPlaceholder(
  key: key,
  title: '지도',
  package: 'WP4',
  icon: 'map',
  embedded: true,
);
