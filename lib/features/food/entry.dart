/// ENTRY SLOT — WP1 (맛집 기행 · 취향 상담). Owned by WP1: replace this file only.
///
/// Fixed signature (the router builds it; keep it):
///
/// ```dart
/// const FoodEntry({Key? key, required BackTarget back});
///     // '/theme/food?from=home|theme'. ‹ returns to [back]
///     // (AppIntents.goHome() or go(AppView.theme)); the router also maps the
///     // system back button to it.
/// ```
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/entry_placeholder.dart';
import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../i18n/i18n.dart';
import '../../ui/app_screen.dart';

class FoodEntry extends ConsumerWidget {
  const FoodEntry({super.key, required this.back});
  final BackTarget back;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final intents = ref.read(appIntentsProvider);
    return AppScreen(
      children: [
        AppTopBar(
          title: context.t('맛집 기행'),
          backLabel: context.t(back == BackTarget.theme ? '테마로' : '홈으로'),
          onBack: () => back == BackTarget.theme
              ? intents.go(AppView.theme)
              : intents.goHome(),
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: EntryPlaceholder(
            title: '맛집 기행',
            package: 'WP1',
            icon: 'food',
            embedded: true,
          ),
        ),
      ],
    );
  }
}
