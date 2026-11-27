/// ENTRY SLOT — WP1 (홈 · 여행정보). Owned by WP1: replace this file only.
///
/// Fixed signatures (the router builds these; keep them):
///
/// ```dart
/// const HomeEntry({Key? key});
///     // '/home'. The shell remounts it with ValueKey(homeTick) on the logo / 홈 tap.
/// const TravelInfoEntry({Key? key, required TravelInfoKind kind});
///     // '/home/info/:kind' (web ?info=weather|exchange|duty|tour). ‹ calls
///     // AppIntents.closeTravelInfo(); the weather kind embeds the WP7
///     // HomeWeatherBoardEntry.
/// ```
///
/// Navigation goes through `ref.read(appIntentsProvider)` (lib/app/intents.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/entry_placeholder.dart';
import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/app_screen.dart';
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/page_scroll.dart';
import '../weather/entry.dart';

String _infoTitle(TravelInfoKind k) => switch (k) {
  TravelInfoKind.weather => '제주 날씨',
  TravelInfoKind.exchange => '환율',
  TravelInfoKind.duty => '면세점',
  TravelInfoKind.tour => '시티투어',
};

class HomeEntry extends ConsumerWidget {
  const HomeEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final intents = ref.read(appIntentsProvider);
    final k = context.tokens;
    Widget row(String icon, String label, VoidCallback onTap) => ListRow(
      onTap: onTap,
      children: [
        OreumIcon(icon, size: 20, color: k.fgMuted),
        Expanded(
          child: Text(
            context.t(label),
            style: OreumType.body.weight(FontWeight.w600).copyWith(color: k.fg),
          ),
        ),
        OreumIcon('chevron-right', size: 20, color: k.fgSubtle),
      ],
    );
    return EntryPlaceholder(
      title: '홈',
      package: 'WP1',
      icon: 'home',
      children: [
        const SizedBox(height: 24),
        ListCard(
          children: [
            row('hike', '한라산', intents.goHike),
            row('course', '코스 만들기', () => intents.goMenu(AppView.course)),
            for (final kind in TravelInfoKind.values)
              row(
                switch (kind) {
                  TravelInfoKind.weather => 'sun',
                  TravelInfoKind.exchange => 'globe',
                  TravelInfoKind.duty => 'ticket',
                  TravelInfoKind.tour => 'bus',
                },
                _infoTitle(kind),
                () => intents.openTravelInfo(kind),
              ),
          ],
        ),
      ],
    );
  }
}

class TravelInfoEntry extends ConsumerWidget {
  const TravelInfoEntry({super.key, required this.kind});
  final TravelInfoKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final intents = ref.read(appIntentsProvider);
    return PageScroll(
      padding: const EdgeInsets.only(bottom: 48),
      children: [
        AppTopBar(
          title: context.t(_infoTitle(kind)),
          backLabel: context.t('홈으로'),
          onBack: intents.closeTravelInfo,
        ),
        const SizedBox(height: 16),
        if (kind == TravelInfoKind.weather)
          const HomeWeatherBoardEntry()
        else
          EntryPlaceholder(
            title: _infoTitle(kind),
            package: 'WP1',
            embedded: true,
          ),
      ],
    );
  }
}
