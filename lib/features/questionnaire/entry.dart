/// ENTRY SLOT — WP2 (맞춤 여행 설문 · AI 장소 후보 · 기록). Owned by WP2:
/// replace this file only.
///
/// Fixed signatures (keep them):
///
/// ```dart
/// Future<void> openThemeQuiz(BuildContext context);
///     // The ThemeQuiz modal (web ?theme&quiz=1). Results go into the draft
///     // through AppIntents.loadCourse.
/// const AgentHistoryEntry({Key? key});
///     // 내 AI 추천 기록 panel, embedded by the WP9 account page.
/// ```
library;

import 'package:flutter/material.dart';

import '../../app/entry_placeholder.dart';
import '../../i18n/i18n.dart';
import '../../ui/modal.dart';

Future<void> openThemeQuiz(BuildContext context) => showOreumModal<void>(
  context,
  title: context.t('맞춤 여행 설문'),
  size: ModalSize.lg,
  builder: (_) =>
      const EntryPlaceholder(title: '맞춤 여행 설문', package: 'WP2', embedded: true),
);

class AgentHistoryEntry extends StatelessWidget {
  const AgentHistoryEntry({super.key});

  @override
  Widget build(BuildContext context) =>
      const EntryPlaceholder(title: 'AI 추천 기록', package: 'WP2', embedded: true);
}
