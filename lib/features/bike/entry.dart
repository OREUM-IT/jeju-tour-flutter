/// ENTRY SLOT — WP6 (제주환상자전거길). Owned by WP6: replace this file only.
///
/// Fixed signature (the router builds it; keep it):
///
/// ```dart
/// const BikeEntry({Key? key, required BackTarget back});
///     // '/theme/bike?from=home|theme' (web ?bike). ‹ returns to [back]; the
///     // router maps the system back button to it. 고도 → goHike(HikeTab.route),
///     // 구간 → AppIntents.loadCourse.
/// ```
///
/// Hosts [BikeHub] (bike/BikeHub.tsx).
library;

import 'package:flutter/material.dart';

import '../../app/menus.dart';
import 'bike_hub.dart';

class BikeEntry extends StatelessWidget {
  const BikeEntry({super.key, required this.back});
  final BackTarget back;

  @override
  Widget build(BuildContext context) => BikeHub(back: back);
}
