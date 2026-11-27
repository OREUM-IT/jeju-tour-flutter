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
/// STUB: hosts the pre-port 등반 플래너 (lib/features/planner.dart) on the
/// plan tab until WP5 lands.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/entry_placeholder.dart';
import '../../app/intents.dart';
import '../../app/legacy.dart';
import '../../app/menus.dart';
import '../../app/shell_state.dart';
import '../../i18n/i18n.dart';
import '../../theme/breakpoints.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/inputs.dart';
import '../../ui/selection.dart';
import '../challenge/entry.dart';
import '../planner.dart';
import '../route/entry.dart';
import '../weather/entry.dart';

class HikeHubEntry extends ConsumerStatefulWidget {
  const HikeHubEntry({super.key, required this.tab, this.planKey = 0});
  final HikeTab tab;
  final int planKey;

  @override
  ConsumerState<HikeHubEntry> createState() => _HikeHubEntryState();
}

class _HikeHubEntryState extends ConsumerState<HikeHubEntry> {
  /// Tabs kept alive once opened.
  final _mounted = <HikeTab>{};

  @override
  Widget build(BuildContext context) {
    final intents = ref.read(appIntentsProvider);
    final shell = ref.watch(shellStateProvider);
    final api = ref.watch(legacyApiProvider);
    final store = ref.watch(tripStoreProvider);
    final tab = widget.tab;
    if (tab == HikeTab.plan || tab == HikeTab.route) _mounted.add(tab);
    final screen = context.screen;
    Widget pane(HikeTab t) => switch (t) {
      HikeTab.plan =>
        _mounted.contains(t)
            ? PlannerPage(
                key: ValueKey('plan-${widget.planKey}'),
                api: api,
                store: store,
              )
            : const SizedBox.shrink(),
      HikeTab.route =>
        _mounted.contains(t)
            ? RouteEntry(lastPlan: shell.lastPlan)
            : const SizedBox.shrink(),
      HikeTab.cert =>
        tab == t
            ? CertEntry(prefill: shell.certPrefill)
            : const SizedBox.shrink(),
      HikeTab.weather =>
        tab == t ? const WeatherLiveEntry() : const SizedBox.shrink(),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: Breakpoints.contentMax),
            child: Padding(
              padding: EdgeInsets.fromLTRB(screen.gutter, 12, screen.gutter, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OreumTextButton(
                      onPressed: () => intents.go(AppView.theme),
                      label: context.t('테마로'),
                      icon: null,
                    ),
                  ),
                  PageHeader(title: context.t('한라산')),
                  const SizedBox(height: 12),
                  Segmented<HikeTab>(
                    value: tab,
                    options: [
                      for (final m in hikeMenus)
                        SelectOption(
                          m.view.hikeTab!,
                          context.t(screen.sm ? m.label : m.short),
                        ),
                    ],
                    onChanged: intents.goHike,
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: HikeTab.values.indexOf(tab),
            sizing: StackFit.expand,
            children: [for (final t in HikeTab.values) pane(t)],
          ),
        ),
      ],
    );
  }
}

class HikeRecordsSectionEntry extends StatelessWidget {
  const HikeRecordsSectionEntry({super.key});

  @override
  Widget build(BuildContext context) => const EntryPlaceholder(
    title: '탐방 예약 · 등정 인증서',
    package: 'WP5',
    icon: 'ticket',
    embedded: true,
  );
}
