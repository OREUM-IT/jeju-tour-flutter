import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/questionnaire/data/questionnaire_storage.dart';
import 'package:jeju_tour_flutter/features/questionnaire/data/transport.dart';
import 'package:jeju_tour_flutter/features/questionnaire/entry.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/trip_questionnaire.dart';
import 'package:jeju_tour_flutter/features/questionnaire/ui/parts.dart';
import 'package:jeju_tour_flutter/models/course_draft.dart';
import 'package:jeju_tour_flutter/ui/buttons.dart';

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

const guestKey = 'oreum-questionnaire-v1:guest';
final rid = 'gw-${'a' * 32}';
final expiresAt = DateTime.now()
    .toUtc()
    .add(const Duration(minutes: 10))
    .toIso8601String();
const historyId = '11111111-2222-4333-8444-555555555555';

Map<String, Object> guestDraft(QuestionnaireAnswers a, String current) => {
  guestKey: QuestionnaireStorage.encode(null, a, current, 1764200000000),
};

Map<String, Object?> pendingBody(String status, int position) => {
  'success': true,
  'data': {
    'schemaVersion': '1.0',
    'productionReady': false,
    'status': status,
    'requestId': rid,
    'jobToken': 't' * 40,
    'expiresAt': expiresAt,
    'pollAfterSeconds': 2,
    'position': position,
  },
};

Map<String, Object?> acceptedBody({
  List<String> ids = const ['sea-2', 'cafe-1'],
  String action = 'recommend',
  List<Map<String, String>> claims = const [],
  List<Map<String, Object>> supported = const [],
  List<String> unsupported = const [],
  bool notice = false,
  String catalog = '',
}) => {
  'success': true,
  'data': {
    'status': 'accepted',
    'schemaVersion': '1.0',
    'productionReady': false,
    'requestId': rid,
    'catalogVersion': catalog.isEmpty ? 'sha256:${'b' * 64}' : catalog,
    'policyVersion': 'recommendation-validation-v1',
    'response': {
      'schemaVersion': '1.0',
      'requestId': rid,
      'action': action,
      'placeIds': ids,
      'requirementClaims': claims,
      'confirmationNotice': notice,
      'noticeTopics': const <String>[],
    },
    'metadata': {
      'questionnaireVersion': questionnaireVersion,
      'unsupportedConditions': unsupported,
      'supportedRequirements': supported,
      'notices': const <String>[],
      'queryLength': 120,
    },
    'history': {'status': 'saved', 'id': historyId},
  },
};

Finder button(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(OreumButton));

bool enabled(WidgetTester tester, String label) =>
    tester.widget<OreumButton>(button(label).first).onPressed != null;

/// Restores the device draft and walks to the result screen.
Future<void> toResult(WidgetTester tester, {bool member = false}) async {
  await tapIt(tester, find.text(member ? '이 기기 설문 불러오기' : '저장한 설문 불러오기').last);
  expect(find.text('추천 전 내 응답 확인'), findsWidgets);
  await tapIt(tester, find.byKey(const ValueKey('quiz-reviewed')));
  await tapIt(tester, find.byKey(const ValueKey('quiz-confirm')));
  expect(find.text('이번 여행에 어울리는 테마'), findsOneWidget);
}

void main() {
  group('layout', () {
    for (final width in [360.0, 1280.0]) {
      testWidgets('every screen fits at $width px', (tester) async {
        // Q01
        var h = Harness();
        await h.pumpQuiz(tester, width: width);
        expect(find.text('언제, 며칠 동안 제주를 여행하시나요?'), findsOneWidget);
        expect(tester.takeException(), isNull);
        // Q07 ranked grid + a follow-up + preferences
        for (final (current, title) in [
          ('Q07', '가장 끌리는 여행 테마를 순서대로 최대 3개 골라주세요.'),
          ('F05', '음식점 추천에 꼭 반영할 조건만 골라주세요.'),
          ('preferences', '조금 더 알려주셔도 좋아요'),
        ]) {
          h = Harness(
            prefs: guestDraft({
              ...plain,
              'q08_items': ['food'],
            }, current),
          );
          await h.pumpQuiz(tester, width: width);
          await tapIt(tester, find.text('저장한 설문 불러오기'));
          expect(find.text(title), findsWidgets, reason: current);
          expect(tester.takeException(), isNull, reason: current);
        }
        // review + result (signed in: history panel and AI section)
        h = Harness(owner: 'u1', prefs: guestDraft(plain, 'review'));
        await h.pumpQuiz(tester, width: width);
        await toResult(tester, member: true);
        expect(find.byKey(const ValueKey('persona-radar')), findsOneWidget);
        expect(find.text('취향에 맞는 장소 후보'), findsOneWidget);
        expect(find.byKey(const ValueKey('agent-section')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('the modal opens and closes at $width px', (tester) async {
        final h = Harness();
        await h.pump(
          tester,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => openThemeQuiz(context),
              child: const Text('open'),
            ),
          ),
          width: width,
          height: 900,
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(find.text('나의 제주 여행 테마'), findsOneWidget);
        expect(tester.takeException(), isNull);
        // An answer, then close: reopening starts from empty answers.
        await tapIt(tester, find.byKey(const ValueKey('q01_mode-dates')));
        expect(
          tester
              .widget<ChoiceTile>(find.byKey(const ValueKey('q01_mode-dates')))
              .selected,
          isTrue,
        );
        // The scrim closes the modal (web: Esc / backdrop).
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        expect(find.text('나의 제주 여행 테마'), findsNothing);
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ChoiceTile>(find.byKey(const ValueKey('q01_mode-dates')))
              .selected,
          isFalse,
        );
      });
    }
  });

  group('questionnaire flow', () {
    testWidgets('steps validate before advancing and show the web message', (
      tester,
    ) async {
      final h = Harness();
      await h.pumpQuiz(tester);
      await tapIt(tester, find.byKey(const ValueKey('quiz-next')));
      expect(find.text('여행 날짜을(를) 입력해 주세요.'), findsOneWidget);
      await tapIt(tester, find.byKey(const ValueKey('q01_mode-unknown')));
      await tapIt(tester, find.byKey(const ValueKey('quiz-next')));
      expect(find.text('누구와 함께 여행하시나요?'), findsOneWidget);
      expect(find.text('핵심 질문 2 / 10 · Q02'), findsOneWidget);
    });

    testWidgets('loading selected candidates pushes ids and the trip patch', (
      tester,
    ) async {
      final h = Harness(prefs: guestDraft(plain, 'review'));
      var closed = 0;
      await h.pumpQuiz(tester, onClose: () => closed++);
      await toResult(tester);
      await tapIt(tester, button('선택한 장소 코스에 담기'));
      expect(closed, 1);
      expect(h.intents.loadedIds, isNotEmpty);
      final patched = h.intents.loadedPatch!(CourseDraft.empty);
      expect(patched.startDate, '2027-05-11');
      expect(patched.endDate, '2027-05-13');
      expect(patched.local, LocalMode.driving);
    });
  });

  group('device draft', () {
    testWidgets('save writes the exact JSON shape under the guest key', (
      tester,
    ) async {
      final h = Harness();
      await h.pumpQuiz(tester);
      await tapIt(tester, find.byKey(const ValueKey('q01_mode-dates')));
      await tapIt(tester, button('이 기기에 저장'));
      await tester.pumpAndSettle();
      final raw = h.preferences.getString(guestKey)!;
      expect(raw.length, lessThanOrEqualTo(32768));
      final m = jsonDecode(raw) as Map<String, dynamic>;
      expect(m.keys.toList(), [
        'version',
        'questionnaireVersion',
        'owner',
        'answers',
        'current',
        'savedAt',
      ]);
      expect(m['version'], 1);
      expect(m['questionnaireVersion'], 'jeju-questionnaire-doc-v1');
      expect(m['owner'], isNull);
      expect(m['answers'], {'q01_mode': 'dates'});
      expect(m['current'], 'Q01');
      expect(m['savedAt'], isA<int>());
      expect(
        raw,
        QuestionnaireStorage.encode(
          null,
          {'q01_mode': 'dates'},
          'Q01',
          m['savedAt'] as int,
        ),
      );
      expect(find.text('설문을 이 기기에 저장했어요. 다시 열어 불러올 수 있어요.'), findsOneWidget);
    });
  });

  group('account draft', () {
    testWidgets(
      'create sends revision null; a 409 forces a GET before any write',
      (tester) async {
        const rev1 = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
        const rev2 = 'aaaaaaaa-bbbb-4ccc-8ddd-ffffffffffff';
        var putStatus = 200;
        Object? serverDraft;
        Map<String, Object?> dto(String rev) => {
          'questionnaireVersion': questionnaireVersion,
          'answers': {'q01_mode': 'dates'},
          'current': 'Q01',
          'savedAt': 1764200000000,
          'revision': rev,
        };
        final h = Harness(
          owner: 'u1',
          handler: (r) {
            if (r.path == '/member/questionnaire') {
              if (r.method == 'GET') return ok(serverDraft);
              if (r.method == 'PUT') {
                if (putStatus == 409) {
                  return failRes(409, 'QUESTIONNAIRE_CONFLICT');
                }
                return ok(dto(rev1), status: 201);
              }
            }
            return Harness.defaultHandler(r);
          },
        );
        await h.pumpQuiz(tester);
        await tester.pumpAndSettle();
        expect(enabled(tester, '계정에 저장'), isTrue);
        await tapIt(tester, find.byKey(const ValueKey('q01_mode-dates')));
        await tapIt(tester, button('계정에 저장'));
        await tester.pumpAndSettle();
        final puts = h.transport.to('/member/questionnaire', 'PUT');
        expect(puts.single.body, {
          'questionnaireVersion': questionnaireVersion,
          'answers': {'q01_mode': 'dates'},
          'current': 'Q01',
          'revision': null,
        });
        expect(puts.single.headers['Authorization'], 'Bearer token-u1');
        expect(find.text('설문을 계정에 저장했어요. 다른 기기에서도 불러올 수 있어요.'), findsOneWidget);

        putStatus = 409;
        await tapIt(tester, button('계정에 저장'));
        await tester.pumpAndSettle();
        expect(
          (h.transport.to('/member/questionnaire', 'PUT').last.body
              as Map)['revision'],
          rev1,
        );
        expect(
          find.text(
            '다른 기기에서 설문이 변경됐어요. 작성 중인 답변은 그대로예요. 계정 저장 상태를 다시 확인해 주세요.',
          ),
          findsOneWidget,
        );
        // No write until the state is read again.
        expect(enabled(tester, '계정에 저장'), isFalse);
        final writes = h.transport.to('/member/questionnaire', 'PUT').length;
        await tapIt(tester, button('계정에 저장'));
        expect(h.transport.to('/member/questionnaire', 'PUT').length, writes);

        serverDraft = dto(rev2);
        putStatus = 200;
        await tapIt(tester, button('계정 저장 상태 다시 확인'));
        await tester.pumpAndSettle();
        expect(enabled(tester, '계정에 저장'), isTrue);
        await tapIt(tester, button('계정에 저장'));
        await tester.pumpAndSettle();
        final methods = [
          for (final s in h.transport.to('/member/questionnaire')) s.method,
        ];
        expect(methods, ['GET', 'PUT', 'PUT', 'GET', 'PUT']);
        expect(
          (h.transport.to('/member/questionnaire', 'PUT').last.body
              as Map)['revision'],
          rev2,
        );
      },
    );
  });

  group('AI candidates', () {
    testWidgets('submits once, polls the job, then adds the candidates', (
      tester,
    ) async {
      var polls = 0;
      final h = Harness(
        owner: 'u1',
        prefs: guestDraft(plain, 'review'),
        handler: (r) {
          if (r.path == '/agent/recommend') {
            return RawResponse.json(202, pendingBody('queued', 1));
          }
          if (r.path == '/agent/recommend/status') {
            polls++;
            return polls == 1
                ? RawResponse.json(202, pendingBody('running', 0))
                : RawResponse.json(200, acceptedBody());
          }
          return Harness.defaultHandler(r);
        },
      );
      var closed = 0;
      await h.pumpQuiz(tester, onClose: () => closed++);
      await tester.pumpAndSettle();
      await toResult(tester, member: true);
      expect(enabled(tester, 'AI 장소 후보 확인하기'), isTrue);
      await tapIt(tester, button('AI 장소 후보 확인하기'));
      await tester.pumpAndSettle();
      expect(h.transport.to('/agent/recommend').length, 1);
      expect(h.transport.to('/agent/recommend/status').length, 2);
      final submit = h.transport.to('/agent/recommend').single.body as Map;
      expect(submit.keys.toSet(), {'answers', 'operationId'});
      final status =
          h.transport.to('/agent/recommend/status').first.body as Map;
      expect(status['jobId'], rid);
      expect(status['answers'], submit['answers']);
      expect(find.byKey(const ValueKey('agent-result')), findsOneWidget);
      expect(find.text('AI가 제안한 등록 장소 후보예요.'), findsOneWidget);
      expect(
        find.text('이 결과를 내 계정의 AI 추천 기록에 저장했어요. 위의 내 AI 추천 기록에서 다시 볼 수 있어요.'),
        findsOneWidget,
      );
      expect(h.transport.to('/agent/recommend/cancel'), isEmpty);
      expect(enabled(tester, 'AI 후보 코스에 담기'), isTrue);
      await tapIt(tester, button('AI 후보 코스에 담기'));
      expect(h.intents.loadedIds, ['sea-2', 'cafe-1']);
      expect(closed, 1);
    });

    testWidgets('a 429 shows the countdown, then only a manual retry', (
      tester,
    ) async {
      var now = DateTime(2027, 5, 1, 9);
      final h = Harness(
        owner: 'u1',
        prefs: guestDraft(plain, 'review'),
        handler: (r) => r.path == '/agent/recommend'
            ? RawResponse.json(
                429,
                {'success': false, 'code': 'AGENT_BUSY', 'message': 'x'},
                headers: {'Retry-After': '3'},
              )
            : Harness.defaultHandler(r),
      );
      await h.pumpQuiz(tester, clock: () => now);
      await tester.pumpAndSettle();
      await toResult(tester, member: true);
      await tapIt(tester, button('AI 장소 후보 확인하기'));
      await tester.pump();
      expect(find.byKey(const ValueKey('agent-wait')), findsOneWidget);
      expect(find.text('3초 뒤 다시 요청할 수 있어요'), findsOneWidget);
      expect(enabled(tester, '잠시 출발 대기 중…'), isFalse);
      for (var i = 0; i < 4; i++) {
        now = now.add(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
      }
      expect(find.text('아래 버튼을 눌러 다시 요청해 주세요'), findsOneWidget);
      expect(enabled(tester, 'AI 후보 다시 요청하기'), isTrue);
      // Waiting never resubmits by itself.
      await tester.pump(const Duration(seconds: 30));
      expect(h.transport.to('/agent/recommend').length, 1);
      await tapIt(tester, button('AI 후보 다시 요청하기'));
      expect(h.transport.to('/agent/recommend').length, 2);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    for (final (name, body) in [
      ('a malformed accepted payload', acceptedBody(catalog: 'sha1:x')),
      ('an unknown place id', acceptedBody(ids: ['not-in-catalogue'])),
    ]) {
      testWidgets('$name is rejected as AGENT_INVALID_RESPONSE', (
        tester,
      ) async {
        final h = Harness(
          owner: 'u1',
          prefs: guestDraft(plain, 'review'),
          handler: (r) => r.path == '/agent/recommend'
              ? RawResponse.json(200, body)
              : Harness.defaultHandler(r),
        );
        await h.pumpQuiz(tester);
        await tester.pumpAndSettle();
        await toResult(tester, member: true);
        await tapIt(tester, button('AI 장소 후보 확인하기'));
        await tester.pumpAndSettle();
        expect(find.text('AI 결과의 장소나 조건을 확인할 수 없어 표시하지 않았어요.'), findsOneWidget);
        expect(find.byKey(const ValueKey('agent-result')), findsNothing);
        expect(h.transport.to('/agent/recommend').length, 1);
      });
    }

    testWidgets('an account switch aborts the in-flight job and clears it', (
      tester,
    ) async {
      final never = Completer<RawResponse>();
      final h = Harness(
        owner: 'u1',
        prefs: guestDraft(plain, 'review'),
        handler: (r) => switch (r.path) {
          '/agent/recommend' => RawResponse.json(202, pendingBody('queued', 2)),
          '/agent/recommend/status' => never.future,
          _ => Harness.defaultHandler(r),
        },
      );
      await h.pumpQuiz(tester);
      await tester.pumpAndSettle();
      await toResult(tester, member: true);
      await tapIt(tester, button('AI 장소 후보 확인하기'));
      await tester.pump();
      await tester.pump();
      expect(find.text('내 요청 순서를 기다리는 중…'), findsOneWidget);
      final inflight = h.transport.to('/agent/recommend/status').single;
      expect(inflight.cancel!.isCancelled, isFalse);

      h.member.owner = 'u2';
      await tester.pump();
      await tester.pump();
      expect(inflight.cancel!.isCancelled, isTrue);
      never.complete(RawResponse.json(200, acceptedBody()));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('agent-result')), findsNothing);
      expect(find.byKey(const ValueKey('agent-flight-loading')), findsNothing);
      // The questionnaire restarts for the new account.
      expect(find.text('언제, 며칠 동안 제주를 여행하시나요?'), findsOneWidget);
      // The old member's queued job is not cancelled with the new session.
      expect(h.transport.to('/agent/recommend/cancel'), isEmpty);
      expect(h.transport.to('/agent/recommend').length, 1);
    });

    testWidgets('native builds show AI as unavailable (no Origin)', (
      tester,
    ) async {
      final h = Harness(owner: 'u1', prefs: guestDraft(plain, 'review'));
      await h.pumpQuiz(tester, web: false);
      await tester.pumpAndSettle();
      await toResult(tester, member: true);
      expect(
        find.text('지금은 AI 후보 확인을 이용할 수 없어요. 로컬 테마와 장소 후보는 계속 볼 수 있어요.'),
        findsOneWidget,
      );
      expect(enabled(tester, 'AI 장소 후보 확인하기'), isFalse);
      expect(h.transport.to('/agent/status'), isEmpty);
    });

    testWidgets(
      'AI 후보 코스에 담기 stays disabled while a hard condition is pending',
      (tester) async {
        final hard = {
          ...plain,
          'q06_walk_minutes': '30',
          'q06_walk_kind': 'must',
          'q08_items': ['access'],
        };
        final h = Harness(
          owner: 'u1',
          prefs: guestDraft(hard, 'review'),
          handler: (r) => r.path == '/agent/recommend'
              ? RawResponse.json(200, acceptedBody())
              : Harness.defaultHandler(r),
        );
        await h.pumpQuiz(tester);
        await tester.pumpAndSettle();
        await toResult(tester, member: true);
        expect(find.text('필수 조건 확인 필요'), findsOneWidget);
        await tapIt(tester, button('AI 장소 후보 확인하기'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('agent-result')), findsOneWidget);
        expect(enabled(tester, 'AI 후보 코스에 담기'), isFalse);
        expect(
          find.text('필수 조건과 미검증 조건을 확인하기 전에는 AI 후보를 코스로 자동 추가하지 않아요.'),
          findsOneWidget,
        );
      },
    );
  });
}
