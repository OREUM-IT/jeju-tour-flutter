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
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/entry_placeholder.dart';
import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../i18n/i18n.dart';
import '../../ui/app_screen.dart';

class BikeEntry extends ConsumerWidget {
  const BikeEntry({super.key, required this.back});
  final BackTarget back;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final intents = ref.read(appIntentsProvider);
    return AppScreen(
      children: [
        AppTopBar(
          title: context.t('제주환상자전거길'),
          backLabel: context.t(back == BackTarget.theme ? '테마로' : '홈으로'),
          onBack: () => back == BackTarget.theme
              ? intents.go(AppView.theme)
              : intents.goHome(),
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: EntryPlaceholder(
            title: '제주환상자전거길',
            package: 'WP6',
            icon: 'bike',
            embedded: true,
          ),
        ),
      ],
    );
  }
}
