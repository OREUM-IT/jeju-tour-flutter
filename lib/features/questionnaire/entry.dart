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
/// const QuestionnaireSummaryEntry({Key? key});
///     // 검토한 설문 조건 (QuestionnaireSummary.tsx) below the course
///     // builder's summary line; nothing while the session is empty.
/// ```
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cache/memo_store.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/course_place.dart';
import '../../stores/catalogue_merge.dart';
import '../../ui/modal.dart';
import 'data/transport.dart';
import 'ui/agent_history_panel.dart';
import 'ui/questionnaire_summary.dart';
import 'ui/theme_quiz.dart';

export 'ui/theme_quiz.dart' show ThemeQuiz;

/// 검토한 설문 조건 — reads questionnaireSessionProvider (in memory only).
class QuestionnaireSummaryEntry extends StatelessWidget {
  const QuestionnaireSummaryEntry({super.key});

  @override
  Widget build(BuildContext context) => const QuestionnaireSummaryPanel();
}

/// 나의 제주 여행 테마 (ThemeQuiz.tsx in `<Modal size="md">`). Closing the
/// modal disposes the quiz, which resets its answers and aborts AI work.
Future<void> openThemeQuiz(BuildContext context) => showOreumModal<void>(
  context,
  title: context.t('나의 제주 여행 테마'),
  size: ModalSize.md,
  builder: (_) => const ThemeQuiz(),
);

/// 내 AI 추천 기록 (AgentHistoryPanel on the account page): an open
/// section for the signed-in member; nothing when signed out. Rebuilt from
/// empty on an account switch.
class AgentHistoryEntry extends ConsumerStatefulWidget {
  const AgentHistoryEntry({super.key});

  @override
  ConsumerState<AgentHistoryEntry> createState() => _AgentHistoryEntryState();
}

class _AgentHistoryEntryState extends ConsumerState<AgentHistoryEntry> {
  late final MemberAccess _member = ref.read(questionnaireMemberProvider);
  late final MemoStore<CoursePlaces> _places = ref.read(
    questionnairePlacesProvider,
  );

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _member.addListener(_changed);
    _places.addListener(_changed);
    _places.load();
  }

  @override
  void dispose() {
    _member.removeListener(_changed);
    _places.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final owner = _member.owner;
    if (owner == null || _member.loading) return const SizedBox.shrink();
    final imported = ref.watch(hubPlacesStoreProvider).value;
    final s = _places.value;
    final data = s.data;
    final places = data == null
        ? const <CoursePlace>[]
        : withImportedPlaces(data.places, data.byCat, imported).places;
    return AgentHistoryPanel(
      key: ValueKey('agent-history-$owner'),
      owner: owner,
      places: places,
      placesLoading: data == null && (s.loading || s.error == null),
      placesError: data == null ? s.error : null,
    );
  }
}
