/// ENTRY SLOT — WP6 (코스 그리기). Owned by WP6: replace this file only.
///
/// Fixed signature (keep it):
///
/// ```dart
/// const RouteEntry({Key? key, Plan? lastPlan});
///     // The 한라산 › 코스 그리기 tab (built and kept alive by HikeHubEntry).
///     // [lastPlan] is the planner's latest result for 「일정 동선 불러오기」
///     // (ShellState.lastPlan, set through AppIntents.setLastPlan).
/// ```
///
/// Hosts [RoutePlannerPage] (route/RoutePlannerPage.tsx).
library;

import 'package:flutter/material.dart';

import '../../models/plan.dart';
import 'route_page.dart';

class RouteEntry extends StatelessWidget {
  const RouteEntry({super.key, this.lastPlan});
  final Plan? lastPlan;

  @override
  Widget build(BuildContext context) => RoutePlannerPage(lastPlan: lastPlan);
}
