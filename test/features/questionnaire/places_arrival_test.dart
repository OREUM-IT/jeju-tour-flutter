// The questionnaire asks the shared course catalogue to load in initState
// (ThemeQuiz.tsx usePlaces()). Mounted over a screen that listens to the same
// catalogue — the 테마 screen under the modal — it must not mark that screen
// while it is being built, and its own place-dependent parts must follow the
// catalogue as before: loading, failed with 장소 다시 불러오기, then the
// candidates.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/intents.dart';
import 'package:jeju_tour_flutter/core/cache/memo_store.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:jeju_tour_flutter/features/questionnaire/data/agent_recommendation.dart';
import 'package:jeju_tour_flutter/features/questionnaire/data/questionnaire_storage.dart';
import 'package:jeju_tour_flutter/features/questionnaire/data/transport.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/trip_questionnaire.dart';
import 'package:jeju_tour_flutter/features/questionnaire/ui/theme_quiz.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:jeju_tour_flutter/theme/app_theme.dart';
import 'package:jeju_tour_flutter/theme/tokens.dart';
import 'package:jeju_tour_flutter/ui/buttons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

const QuestionnaireAnswers plain = {
  'q01_mode': 'dates',
  'q01_start': '2027-05-11',
  'q01_end': '2027-05-13',
  'q02_companions': ['solo'],
  'q03_start': 'airport',
  'q04_mode': 'car',
  'q05_budget': 'unknown',
  'q06_pace': 'relaxed',
  'q07_themes': ['coast', 'cafe'],
  'q08_items': ['none'],
  'q09_mode': 'unknown',
  'q10_rain': 'both',
};

Finder button(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(OreumButton));

/// 선택한 장소 코스에 담기 can be pressed.
bool canLoad(WidgetTester tester) =>
    tester
        .widget<OreumButton>(find.byKey(const ValueKey('quiz-load-selected')))
        .onPressed !=
    null;

/// The candidate rows of the result screen.
Finder candidates() => find.byWidgetPredicate((w) {
  final key = w.key;
  return key is ValueKey<String> && key.value.startsWith('candidate-');
});

void main() {
  testWidgets('mounted over another listener of the catalogue: no error '
      'during the build; loading, a failure with its retry and the '
      'candidates follow the catalogue', (tester) async {
    final requests = <Completer<CoursePlaces>>[];
    final store = MemoStore<CoursePlaces>(() {
      final c = Completer<CoursePlaces>();
      requests.add(c);
      return c.future;
    }, ttl: const Duration(minutes: 10));
    addTearDown(store.dispose);

    final h = Harness(
      prefs: {
        'oreum-questionnaire-v1:guest': QuestionnaireStorage.encode(
          null,
          plain,
          'review',
          1764200000000,
        ),
      },
    );
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(h.prefs);
    final preferences = await SharedPreferences.getInstance();

    var open = false;
    late StateSetter setOpen;
    final below = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          questionnaireTransportProvider.overrideWithValue(h.transport),
          questionnaireMemberProvider.overrideWithValue(h.member),
          questionnairePlacesProvider.overrideWithValue(store),
          agentClientProvider.overrideWithValue(
            AgentClient(h.member, h.transport, pause: (_, _) async {}),
          ),
          appIntentsProvider.overrideWithValue(h.intents),
        ],
        child: MaterialApp(
          theme: buildOreumTheme(ThemeChoice.orange),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  // The screen below the modal (PlacesBuilder).
                  ValueListenableBuilder<MemoState<CoursePlaces>>(
                    valueListenable: store,
                    builder: (context, s, _) {
                      final state = s.loading
                          ? 'loading'
                          : s.error != null
                          ? 'error'
                          : '${s.data?.places.length}';
                      below.add(state);
                      return Text('below: $state');
                    },
                  ),
                  StatefulBuilder(
                    builder: (context, setState) {
                      setOpen = setState;
                      return open
                          ? ThemeQuiz(isWeb: true, onClose: () {})
                          : const SizedBox.shrink();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(requests, isEmpty);
    expect(below, ['null']);

    // The frame that mounts the questionnaire starts the request.
    setOpen(() => open = true);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(requests, hasLength(1));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(below, ['null', 'loading']);

    // To the result screen while the catalogue is still loading.
    await tapIt(tester, find.text('저장한 설문 불러오기').last);
    await tapIt(tester, find.byKey(const ValueKey('quiz-reviewed')));
    await tapIt(tester, find.byKey(const ValueKey('quiz-confirm')));
    expect(find.text('이번 여행에 어울리는 테마'), findsOneWidget);
    expect(find.text('장소를 불러오는 중…'), findsOneWidget);
    expect(candidates(), findsNothing);
    expect(canLoad(tester), isFalse);

    requests.last.completeError(StateError('offline'));
    await tester.idle();
    await tester.pump();
    expect(find.text('장소를 불러오는 중…'), findsNothing);
    expect(find.text('장소 목록을 불러오지 못했어요. 테마 결과는 그대로 볼 수 있어요.'), findsOneWidget);
    expect(canLoad(tester), isFalse);
    expect(below.last, 'error');

    // 장소 다시 불러오기: one more request, shown as loading at once.
    await tapIt(tester, button('장소 다시 불러오기'));
    expect(requests, hasLength(2));
    expect(find.text('장소를 불러오는 중…'), findsOneWidget);
    expect(below.last, 'loading');

    requests.last.complete(
      CoursePlaces(
        generated: 'test',
        count: defaultPlaces.length,
        byCat: const {},
        places: defaultPlaces,
      ),
    );
    await tester.idle();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('장소를 불러오는 중…'), findsNothing);
    expect(candidates(), findsWidgets);
    expect(canLoad(tester), isTrue);
    expect(below.last, '${defaultPlaces.length}');
    expect(requests, hasLength(2));
  });
}
