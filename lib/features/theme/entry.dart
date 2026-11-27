/// ENTRY SLOT — WP1 (테마 · 나만의 테마). Owned by WP1: replace this file only.
///
/// Fixed signature (the router builds it; keep it):
///
/// ```dart
/// const ThemeEntry({Key? key, bool openQuiz = false, int createRequest = 0});
///     // '/theme' — openQuiz from '?quiz=1' (opens the WP2 questionnaire via
///     // openThemeQuiz); createRequest > 0 after signing in for 테마 만들기
///     // (ShellState.themeCreateRequest).
/// ```
///
/// Opens 한라산 (goHike), 맛집 기행 (openFood(BackTarget.theme)),
/// 자전거길 (openBike(BackTarget.theme)) and place lists (openPlaces) through
/// AppIntents.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/entry_placeholder.dart';
import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../questionnaire/entry.dart';

class ThemeEntry extends ConsumerWidget {
  const ThemeEntry({super.key, this.openQuiz = false, this.createRequest = 0});
  final bool openQuiz;
  final int createRequest;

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
      title: '테마',
      package: 'WP1',
      icon: 'theme',
      children: [
        const SizedBox(height: 24),
        ListCard(
          children: [
            for (final m in hikeMenus)
              row(
                switch (m.view) {
                  AppView.plan => 'planner',
                  AppView.cert => 'challenge',
                  AppView.route => 'route',
                  _ => 'data',
                },
                m.label,
                () => intents.go(m.view),
              ),
            row('food', '맛집 기행', () => intents.openFood(BackTarget.theme)),
            row('bike', '제주환상자전거길', () => intents.openBike(BackTarget.theme)),
            row('sparkles', '맞춤 여행 설문', () => openThemeQuiz(context)),
          ],
        ),
      ],
    );
  }
}
