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
/// STUB: hosts the pre-port 코스 그리기 (lib/features/routes.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/legacy.dart';
import '../../models/plan.dart';
import '../routes.dart';

class RouteEntry extends ConsumerWidget {
  const RouteEntry({super.key, this.lastPlan});
  final Plan? lastPlan;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RoutesPage(
    api: ref.watch(legacyApiProvider),
    store: ref.watch(tripStoreProvider),
  );
}
