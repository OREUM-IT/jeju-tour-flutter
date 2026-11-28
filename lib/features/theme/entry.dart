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

import '../../app/intents.dart';
import 'theme_page.dart';

class ThemeEntry extends ConsumerWidget {
  const ThemeEntry({super.key, this.openQuiz = false, this.createRequest = 0});
  final bool openQuiz;
  final int createRequest;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ThemePage(
    openQuiz: openQuiz,
    createRequest: createRequest,
    onCreateRequestHandled: () =>
        ref.read(appIntentsProvider).themeCreateHandled(),
  );
}
