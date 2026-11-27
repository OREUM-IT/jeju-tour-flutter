import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/features/questionnaire/data/account_questionnaire.dart';
import 'package:jeju_tour_flutter/features/questionnaire/data/agent_history.dart';
import 'package:jeju_tour_flutter/features/questionnaire/data/agent_recommendation.dart';
import 'package:jeju_tour_flutter/features/questionnaire/data/questionnaire_storage.dart';
import 'package:jeju_tour_flutter/features/questionnaire/data/transport.dart';
import 'package:jeju_tour_flutter/features/questionnaire/entry.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/questionnaire_draft.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/trip_questionnaire.dart';
import 'package:jeju_tour_flutter/features/questionnaire/ui/theme_quiz.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:jeju_tour_flutter/ui/buttons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

const rev = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
final rid = 'gw-${'c' * 32}';

Map<String, Object?> answerJson({
  String action = 'recommend',
  List<String> ids = const ['sea-1'],
  List<Map<String, String>> claims = const [],
  bool notice = false,
}) => {
  'action': action,
  'placeIds': ids,
  'requirementClaims': claims,
  'confirmationNotice': notice,
  'noticeTopics': const <String>[],
};

Map<String, Object?> metaJson({
  List<String> unsupported = const [],
  List<Map<String, Object>> supported = const [],
}) => {
  'questionnaireVersion': questionnaireVersion,
  'unsupportedConditions': unsupported,
  'supportedRequirements': supported,
  'notices': const <String>[],
  'queryLength': 10,
};

Map<String, Object?> accepted(
  Map<String, Object?> answer,
  Map<String, Object?> meta,
) => {
  'success': true,
  'data': {
    'status': 'accepted',
    'schemaVersion': '1.0',
    'productionReady': false,
    'requestId': rid,
    'catalogVersion': 'sha256:${'d' * 64}',
    'policyVersion': 'recommendation-validation-v1',
    'response': {'schemaVersion': '1.0', 'requestId': rid, ...answer},
    'metadata': meta,
  },
};

void main() {
  group('device storage', () {
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    test('keys are guest or member-scoped and never cross', () async {
      expect(questionnaireKeyFor(null), 'oreum-questionnaire-v1:guest');
      expect(questionnaireKeyFor('u 1'), 'oreum-questionnaire-v1:member:u%201');
      final s = QuestionnaireStorage(
        prefs,
        clock: () => DateTime.utc(2026, 11, 27),
      );
      final d = await s.save('u1', {'q01_mode': 'dates'}, 'result');
      expect(d.current, 'review');
      expect(s.read('u1').status, DraftReadStatus.saved);
      expect(s.read('u2').status, DraftReadStatus.missing);
      expect(s.read(null).status, DraftReadStatus.missing);
      // A draft stored under another owner's key is rejected.
      await prefs.setString(
        questionnaireKeyFor('u2'),
        prefs.getString(questionnaireKeyFor('u1'))!,
      );
      expect(s.read('u2').status, DraftReadStatus.invalid);
      await s.delete('u1');
      expect(s.read('u1').status, DraftReadStatus.missing);
    });

    test('over 32768 characters is refused, never truncated', () async {
      final s = QuestionnaireStorage(prefs);
      final big = <String, Object>{
        for (final f in allFields.values)
          if (f.type == FieldType.text) f.id: '\u0001' * (f.maxLength ?? 500),
      };
      expect(parseQuestionnaireAnswers(big), isNotNull);
      await expectLater(
        s.save(null, big, 'Q01'),
        throwsA(
          isA<QuestionnaireStorageError>().having(
            (e) => e.message,
            'message',
            '설문 내용이 너무 길어 저장하지 못했어요.',
          ),
        ),
      );
      expect(prefs.getString(questionnaireKeyFor(null)), isNull);
      await expectLater(
        s.save(null, {'q04_mode': 'bogus'}, 'Q01'),
        throwsA(isA<QuestionnaireStorageError>()),
      );
      await prefs.setString(questionnaireKeyFor(null), 'x' * 32769);
      expect(s.read(null).status, DraftReadStatus.invalid);
      await prefs.setString(questionnaireKeyFor(null), '{bad');
      expect(s.read(null).status, DraftReadStatus.invalid);
      expect(
        QuestionnaireStorage(null).read(null).status,
        DraftReadStatus.unavailable,
      );
    });
  });

  group('account questionnaire', () {
    Map<String, Object?> dto([String r = rev]) => {
      'questionnaireVersion': questionnaireVersion,
      'answers': {'q01_mode': 'dates'},
      'current': 'result',
      'savedAt': 1764200000000,
      'revision': r,
    };

    test(
      'create sends revision null; update sends the last revision',
      () async {
        final t = FakeTransport((r) => ok(dto(), status: 201));
        final c = AccountQuestionnaireClient(FakeMember('u1'), t);
        final d = await c.save('u1', {'q01_mode': 'dates'}, 'Q01', null);
        expect(d.revision, rev);
        expect(d.current, 'review');
        expect(t.sent.single.method, 'PUT');
        expect(t.sent.single.path, '/member/questionnaire');
        expect(t.sent.single.body, {
          'questionnaireVersion': questionnaireVersion,
          'answers': {'q01_mode': 'dates'},
          'current': 'Q01',
          'revision': null,
        });
        await c.save('u1', {'q01_mode': 'dates'}, 'Q01', rev);
        expect((t.sent.last.body as Map)['revision'], rev);
      },
    );

    test('status codes map to the web messages', () async {
      for (final (status, code) in [
        (409, 'QUESTIONNAIRE_CONFLICT'),
        (401, 'LOGIN_REQUIRED'),
        (503, 'QUESTIONNAIRE_UNAVAILABLE'),
        (422, 'QUESTIONNAIRE_INVALID'),
        (500, 'QUESTIONNAIRE_UNCONFIRMED'),
      ]) {
        final c = AccountQuestionnaireClient(
          FakeMember('u1'),
          FakeTransport((_) => failRes(status)),
        );
        await expectLater(
          c.save('u1', {}, 'Q01', null),
          throwsA(
            isA<AccountQuestionnaireError>().having(
              (e) => e.code,
              'code',
              code,
            ),
          ),
        );
      }
      expect(
        const AccountQuestionnaireError('QUESTIONNAIRE_CONFLICT').message,
        '다른 기기에서 설문이 변경됐어요. 작성 중인 답변은 그대로예요. 계정 저장 상태를 다시 확인해 주세요.',
      );
    });

    test('malformed responses and other owners are rejected', () async {
      final bad = AccountQuestionnaireClient(
        FakeMember('u1'),
        FakeTransport((_) => ok({...dto(), 'extra': 1})),
      );
      await expectLater(
        bad.get('u1'),
        throwsA(
          isA<AccountQuestionnaireError>().having(
            (e) => e.code,
            'code',
            'QUESTIONNAIRE_INVALID_RESPONSE',
          ),
        ),
      );
      final huge = AccountQuestionnaireClient(
        FakeMember('u1'),
        FakeTransport(
          (_) => RawResponse.json(200, {
            'success': true,
            'data': null,
            'pad': 'x' * 70000,
          }),
        ),
      );
      await expectLater(
        huge.get('u1'),
        throwsA(isA<AccountQuestionnaireError>()),
      );
      final other = AccountQuestionnaireClient(
        FakeMember('u2'),
        FakeTransport((_) => ok(null)),
      );
      await expectLater(
        other.get('u1'),
        throwsA(
          isA<AccountQuestionnaireError>().having(
            (e) => e.code,
            'code',
            'LOGIN_REQUIRED',
          ),
        ),
      );
      final del = AccountQuestionnaireClient(
        FakeMember('u1'),
        FakeTransport((_) => ok(dto())),
      );
      await expectLater(
        del.delete('u1', rev),
        throwsA(isA<AccountQuestionnaireError>()),
      );
      await expectLater(
        del.delete('u1', 'not-a-uuid'),
        throwsA(isA<AccountQuestionnaireError>()),
      );
    });

    test(
      'an account switch mid-request makes the operation obsolete',
      () async {
        final member = FakeMember('u1');
        final gate = Completer<RawResponse>();
        final c = AccountQuestionnaireClient(
          member,
          FakeTransport((_) => gate.future),
        );
        final f = c.get('u1');
        await Future<void>.delayed(Duration.zero);
        member.owner = 'u2';
        await expectLater(f, throwsA(isA<ObsoleteOperation>()));
      },
    );
  });

  group('agent parsing', () {
    test(
      'a well-formed accepted payload parses; malformed ones are rejected',
      () {
        final r = parseAccepted(accepted(answerJson(), metaJson()));
        expect(r.requestId, rid);
        expect(r.response.placeIds, ['sea-1']);
        expect(r.history, isNull);
        for (final broken
            in <Map<String, Object?> Function(Map<String, Object?>)>[
              (b) => {...b, 'success': false},
              (b) => {
                'success': true,
                'data': {...(b['data'] as Map), 'productionReady': true},
              },
              (b) => {
                'success': true,
                'data': {...(b['data'] as Map), 'requestId': 'gw-1'},
              },
              (b) => {
                'success': true,
                'data': {...(b['data'] as Map), 'policyVersion': 'x'},
              },
            ]) {
          expect(
            () => parseAccepted(broken(accepted(answerJson(), metaJson()))),
            throwsA(
              isA<AgentRequestError>().having(
                (e) => e.code,
                'code',
                'AGENT_INVALID_RESPONSE',
              ),
            ),
          );
        }
        for (final a in [
          answerJson(action: 'cannot_confirm'),
          answerJson(action: 'impossible'),
          answerJson(ids: ['a', 'a']),
          answerJson(ids: ['1', '2', '3', '4', '5', '6']),
          answerJson(
            claims: [
              {
                'placeId': 'other',
                'requirement': 'wheelchair',
                'verdict': 'pass',
              },
            ],
          ),
          answerJson(
            claims: [
              {'placeId': 'sea-1', 'requirement': 'parking', 'verdict': 'pass'},
            ],
          ),
          {
            ...answerJson(),
            'noticeTopics': ['made_up'],
          },
        ]) {
          expect(
            () => parseAccepted(accepted(a, metaJson())),
            throwsA(isA<AgentRequestError>()),
            reason: '$a',
          );
        }
        expect(
          () => parseAccepted(
            accepted(answerJson(), {...metaJson(), 'queryLength': 0}),
          ),
          throwsA(isA<AgentRequestError>()),
        );
      },
    );

    test('unknown place ids reject the whole result', () {
      final r = parseAccepted(
        accepted(answerJson(ids: ['sea-1', 'gone']), metaJson()),
      );
      expect(
        () => resolveAgentPlaces(r, [testPlace('sea-1')]),
        throwsA(isA<AgentRequestError>()),
      );
      expect(
        resolveAgentPlaces(r, [
          testPlace('gone'),
          testPlace('sea-1'),
        ]).map((p) => p.id),
        ['sea-1', 'gone'],
      );
    });
  });

  group('canAddAgent', () {
    final places = [testPlace('sea-1'), testPlace('sea-2')];
    bool can({
      String action = 'recommend',
      List<Map<String, String>> claims = const [],
      List<Map<String, Object>> supported = const [],
      List<String> unsupported = const [],
      bool notice = false,
      List<CoursePlace>? shown,
      int omitted = 0,
      bool ready = true,
      int pending = 0,
    }) {
      final r = parseAccepted(
        accepted(
          answerJson(
            action: action,
            ids: [for (final p in places) p.id],
            claims: claims,
            notice: notice,
          ),
          metaJson(unsupported: unsupported, supported: supported),
        ),
      );
      return canAddAgent(
        response: r.response,
        metadata: r.metadata,
        places: shown ?? places,
        omittedCount: omitted,
        placesReady: ready,
        pendingCount: pending,
      );
    }

    Map<String, String> claim(String id, String req, String verdict) => {
      'placeId': id,
      'requirement': req,
      'verdict': verdict,
    };
    const wheel = {'type': 'wheelchair', 'value': true};

    test('every condition must hold', () {
      expect(can(), isTrue);
      expect(can(action: 'cannot_confirm', notice: true), isFalse);
      expect(can(notice: true), isFalse);
      expect(can(unsupported: ['계단 없는 숙소']), isFalse);
      expect(can(omitted: 1), isFalse);
      expect(can(shown: const []), isFalse);
      expect(can(ready: false), isFalse);
      expect(can(pending: 1), isFalse);
      expect(can(claims: [claim('sea-1', 'wheelchair', 'unknown')]), isFalse);
      // A supported requirement needs a pass claim for every place.
      expect(
        can(supported: [wheel], claims: [claim('sea-1', 'wheelchair', 'pass')]),
        isFalse,
      );
      expect(
        can(
          supported: [wheel],
          claims: [
            claim('sea-1', 'wheelchair', 'pass'),
            claim('sea-2', 'wheelchair', 'pass'),
          ],
        ),
        isTrue,
      );
      expect(
        can(
          supported: [wheel],
          claims: [
            claim('sea-1', 'wheelchair', 'pass'),
            claim('sea-2', 'wheelchair', 'fail'),
          ],
        ),
        isFalse,
      );
    });
  });

  group('agent client', () {
    test('429 reads Retry-After (bounded) and never resubmits', () async {
      for (final (header, seconds) in [
        ('7', 7),
        ('0', 1),
        ('9999', 600),
        ('soon', 15),
        (null, 15),
      ]) {
        final t = FakeTransport(
          (_) => RawResponse.json(
            429,
            {'success': false, 'message': 'x'},
            headers: {'Retry-After': ?header},
          ),
        );
        final c = AgentClient(FakeMember('u1'), t, pause: (_, _) async {});
        await expectLater(
          c.request(
            answers: const {},
            operationId: 'op',
            userId: 'u1',
            cancel: CancelToken(),
          ),
          throwsA(
            isA<AgentRequestError>()
                .having((e) => e.code, 'code', 'AGENT_BUSY')
                .having((e) => e.retryAfterSeconds, 'retry', seconds),
          ),
        );
        expect(t.sent.length, 1);
      }
    });

    test('server codes, 403 origin rejection and gateway failures', () async {
      for (final (res, code) in [
        (failRes(401), 'LOGIN_REQUIRED'),
        (failRes(429, 'AGENT_QUEUE_FULL'), 'AGENT_QUEUE_FULL'),
        (failRes(403, 'ORIGIN_REJECTED'), 'AGENT_UPSTREAM_UNAVAILABLE'),
        (failRes(503), 'AGENT_UNAVAILABLE'),
        (failRes(504), 'AGENT_TIMEOUT_NO_RETRY'),
        (failRes(502), 'AGENT_UPSTREAM_UNAVAILABLE'),
      ]) {
        final c = AgentClient(
          FakeMember('u1'),
          FakeTransport((_) => res),
          pause: (_, _) async {},
        );
        await expectLater(
          c.request(
            answers: const {},
            operationId: 'op',
            userId: 'u1',
            cancel: CancelToken(),
          ),
          throwsA(isA<AgentRequestError>().having((e) => e.code, 'code', code)),
        );
      }
    });

    test(
      'a pending job that changes identity is rejected and cancelled',
      () async {
        var n = 0;
        final exp = DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 5))
            .toIso8601String();
        Map<String, Object?> pend(String token) => {
          'success': true,
          'data': {
            'schemaVersion': '1.0',
            'productionReady': false,
            'status': 'queued',
            'requestId': rid,
            'jobToken': token,
            'expiresAt': exp,
            'pollAfterSeconds': 2,
            'position': 1,
          },
        };
        final t = FakeTransport((r) {
          if (r.path == '/agent/recommend/cancel') {
            return ok({'cancelled': true});
          }
          n++;
          return RawResponse.json(202, pend(n == 1 ? 'a' * 40 : 'b' * 40));
        });
        final c = AgentClient(FakeMember('u1'), t, pause: (_, _) async {});
        await expectLater(
          c.request(
            answers: const {'q01_mode': 'dates'},
            operationId: 'op',
            userId: 'u1',
            cancel: CancelToken(),
          ),
          throwsA(
            isA<AgentRequestError>().having(
              (e) => e.code,
              'code',
              'AGENT_INVALID_RESPONSE',
            ),
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(t.to('/agent/recommend').length, 1);
        expect(t.to('/agent/recommend/cancel').single.body, {
          'jobId': rid,
          'jobToken': 'a' * 40,
        });
      },
    );

    test(
      'a job past the 12-minute window expires without a new submission',
      () async {
        var now = DateTime(2027);
        final exp = DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 11))
            .toIso8601String();
        final t = FakeTransport(
          (r) => r.path == '/agent/recommend/cancel'
              ? ok(null)
              : RawResponse.json(202, {
                  'success': true,
                  'data': {
                    'schemaVersion': '1.0',
                    'productionReady': false,
                    'status': 'running',
                    'requestId': rid,
                    'jobToken': 'a' * 40,
                    'expiresAt': exp,
                    'pollAfterSeconds': 2,
                    'position': 0,
                  },
                }),
        );
        final c = AgentClient(
          FakeMember('u1'),
          t,
          clock: () => now,
          pause: (d, _) async => now = now.add(const Duration(minutes: 13)),
        );
        await expectLater(
          c.request(
            answers: const {},
            operationId: 'op',
            userId: 'u1',
            cancel: CancelToken(),
          ),
          throwsA(
            isA<AgentRequestError>().having(
              (e) => e.code,
              'code',
              'AGENT_JOB_EXPIRED',
            ),
          ),
        );
        expect(t.to('/agent/recommend').length, 1);
        expect(t.to('/agent/recommend/status'), isEmpty);
      },
    );

    test(
      'availability is a status read only; native without the flag is off',
      () async {
        final t = FakeTransport(
          (_) => ok({'enabled': true, 'configured': true}),
        );
        final c = AgentClient(FakeMember('u1'), t);
        expect(await c.available(CancelToken(), web: true), isTrue);
        expect(
          await c.available(CancelToken(), web: false),
          AgentClient.nativeAllowed,
        );
        t.handler = (_) => ok({'enabled': true, 'configured': false});
        expect(await c.available(CancelToken(), web: true), isFalse);
        expect(
          t.sent.every((s) => s.method == 'GET' && s.path == '/agent/status'),
          isTrue,
        );
      },
    );
  });

  group('agent history', () {
    Map<String, Object?> item(String id, {bool readable = true}) => readable
        ? {
            'id': id,
            'savedAt': 1764200000000,
            'readable': true,
            'questionnaireVersion': questionnaireVersion,
            'answers': {
              'q07_themes': ['coast'],
            },
            'response': answerJson(ids: ['sea-1', 'gone']),
            'metadata': metaJson(),
          }
        : {'id': id, 'savedAt': 1764200000000, 'readable': false};
    const id1 = '11111111-2222-4333-8444-555555555555';
    const id2 = '11111111-2222-4333-8444-666666666666';

    test(
      'list validates every record; delete handles 404 as missing',
      () async {
        final t = FakeTransport(
          (r) => r.method == 'GET'
              ? ok([item(id1), item(id2, readable: false)])
              : (r.body as Map)['id'] == id2
              ? failRes(404)
              : ok(null),
        );
        final c = AgentHistoryClient(FakeMember('u1'), t);
        final items = await c.list('u1');
        expect(items.map((i) => i.readable), [true, false]);
        expect(await c.delete('u1', id1), 'deleted');
        expect(await c.delete('u1', id2), 'missing');
        expect(t.sent.last.body, {'id': id2});
        t.handler = (_) => ok([item(id1), item(id1)]);
        await expectLater(c.list('u1'), throwsA(isA<AgentHistoryError>()));
        t.handler = (_) => ok([
          {...item(id1), 'extra': 1},
        ]);
        await expectLater(c.list('u1'), throwsA(isA<AgentHistoryError>()));
      },
    );

    for (final width in [360.0, 1280.0]) {
      testWidgets(
        'AgentHistoryEntry renders, expands and deletes at $width px',
        (tester) async {
          final h = Harness(
            owner: 'u1',
            handler: (r) => r.path == '/member/agent-recommendations'
                ? r.method == 'GET'
                      ? ok([item(id1), item(id2, readable: false)])
                      : ok(null)
                : Harness.defaultHandler(r),
          );
          await h.pump(
            tester,
            const SingleChildScrollView(child: AgentHistoryEntry()),
            width: width,
          );
          await tester.pumpAndSettle();
          expect(find.text('AI 추천 기록'), findsOneWidget);
          expect(find.textContaining('AI 장소 후보 · 장소 sea-1'), findsOneWidget);
          expect(
            find.text('이 기록은 지금 화면에서 표시할 수 없어요. 삭제할 수 있어요.'),
            findsOneWidget,
          );
          await tapIt(tester, find.text('결과 자세히 보기'));
          expect(
            find.text('지금 장소 목록에서 찾을 수 없는 1곳은 표시하지 않았어요.'),
            findsOneWidget,
          );
          expect(find.text('관심 테마 1순위 ‘바다·해안 풍경’과 맞아요'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tapIt(tester, find.widgetWithText(OreumButton, '삭제').first);
          expect(
            find.text('이 AI 추천 기록을 삭제할까요? 삭제하면 되돌릴 수 없어요.'),
            findsOneWidget,
          );
          await tapIt(tester, find.widgetWithText(OreumButton, '삭제하기'));
          await tester.pumpAndSettle();
          expect(
            h.transport
                .to('/member/agent-recommendations', 'DELETE')
                .single
                .body,
            {'id': id1},
          );
          expect(find.text('AI 추천 기록을 삭제했어요.'), findsOneWidget);
          expect(find.textContaining('AI 장소 후보 · '), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('signed out, the entry shows nothing and sends nothing', (
      tester,
    ) async {
      final h = Harness();
      await h.pump(tester, const AgentHistoryEntry());
      expect(find.text('AI 추천 기록'), findsNothing);
      expect(h.transport.sent, isEmpty);
      expect(
        jsonEncode(h.transport.sent.map((s) => s.toString()).toList()),
        '[]',
      );
    });
  });
}
