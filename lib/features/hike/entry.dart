/// ENTRY SLOT — WP5 (한라산 허브 · 등반 플래너 · 탐방 기록). Owned by WP5:
/// replace this file only.
///
/// Fixed signatures (keep them):
///
/// ```dart
/// const HikeHubEntry({Key? key, required HikeTab tab, int planKey = 0});
///     // '/theme/hike/:tab' (plan|cert|route|weather). The router keeps ONE
///     // page for every tab (same page key), so this widget's State survives
///     // tab switches: keep plan and route alive (IndexedStack), rebuild cert
///     // and weather on each visit. Change tabs with
///     // `ref.read(appIntentsProvider).goHike(tab)`; ‹ 테마 = go(AppView.theme).
///     // [planKey] changes when AppIntents.loadSaved() hands the planner a
///     // saved request (ReloadRequest.take()).
///     // The cert tab is CertEntry (WP6), route is RouteEntry (WP6), weather is
///     // WeatherLiveEntry (WP7). certPrefill / lastPlan are in ShellState.
/// const HikeRecordsSectionEntry({Key? key});
///     // 탐방 예약 · 등정 인증서 records, embedded by the WP9 내 여행 page.
/// ```
///
/// WP5: the hub (hike_hub.dart), the 등반 플래너 (plan/) and the 탐방 기록
/// panel (records/).
library;

import 'package:flutter/widgets.dart';

import '../../app/menus.dart';
import 'hike_hub.dart';
import 'records/hike_record_panel.dart';

class HikeHubEntry extends StatefulWidget {
  const HikeHubEntry({super.key, required this.tab, this.planKey = 0});
  final HikeTab tab;
  final int planKey;

  @override
  State<HikeHubEntry> createState() => _HikeHubEntryState();
}

class _HikeHubEntryState extends State<HikeHubEntry> {
  /// Tabs kept alive once opened (plan, route).
  final _alive = <HikeTab>{};

  @override
  Widget build(BuildContext context) {
    final tab = widget.tab;
    if (tab == HikeTab.plan || tab == HikeTab.route) _alive.add(tab);
    return HikeHub(tab: tab, planKey: widget.planKey, alive: _alive);
  }
}

class HikeRecordsSectionEntry extends StatelessWidget {
  const HikeRecordsSectionEntry({super.key});

  @override
  Widget build(BuildContext context) => const HikeRecordsSection();
}
