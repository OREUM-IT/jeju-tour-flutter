import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/features/course/assistant_view.dart';
import 'package:jeju_tour_flutter/features/course/course_page.dart';
import 'package:jeju_tour_flutter/features/course/engine/assistant.dart';
import 'package:jeju_tour_flutter/features/course/engine/road_queue.dart';
import 'package:jeju_tour_flutter/models/ai_limit.dart';

import 'harness.dart';

/// Assistant.tsx fallbackText — which sentence a reply without an AI answer
/// shows (AssistantReply.fallback · limit).
const _minute = '요청이 잠시 몰렸어요. 1분쯤 뒤에 다시 시도해 주세요. 관련 있어 보이는 장소만 보여 드려요.';
const _day = '오늘 쓸 수 있는 횟수를 모두 썼어요. 내일 다시 이용해 주세요. 관련 있어 보이는 장소만 보여 드려요.';
const _service = '오늘 AI 비서 사용 한도에 닿았어요. 관련 있어 보이는 장소만 보여 드려요.';
const _unavailable = 'AI 비서를 지금 쓸 수 없어요. 관련 있어 보이는 장소만 보여 드려요.';
const _error = 'AI 비서가 잠시 답하지 못했어요. 관련 있어 보이는 장소만 보여 드려요.';

Map<String, Object?> _reply(String? fallback, [Object? limit]) => {
  // The server's own Korean text — never shown when there is a fallback.
  'reply': '서버의 한국어 안내',
  'engine': 'keyword',
  'places': [
    {'id': 'p4', 'name': '성산일출봉', 'reason': ''},
  ],
  'action': {'type': 'none', 'placeIds': <String>[]},
  'fallback': ?fallback,
  'limit': ?limit,
};

String _text(String? fallback, [Object? limit]) => assistantFallbackMessage(
  AssistantReply.fromJson(_reply(fallback, limit)),
  (key) => key,
);

void main() {
  group('fallbackText', () {
    test('the reply keeps the limit kind; unknown or missing is null', () {
      AiLimitKind? kind(Object? limit) =>
          AssistantReply.fromJson(_reply('limit', limit)).limit;
      expect(kind('minute'), AiLimitKind.minute);
      expect(kind('day'), AiLimitKind.day);
      expect(kind('service'), AiLimitKind.service);
      expect(kind(null), isNull);
      expect(kind('week'), isNull);
      expect(kind(60), isNull);
    });

    test('per-minute and per-day limits say when it works again', () {
      expect(_text('limit', 'minute'), _minute);
      expect(_text('limit', 'day'), _day);
    });

    test('the service-wide limit keeps the earlier sentence', () {
      expect(_text('limit', 'service'), _service);
      expect(_text('limit'), _service, reason: '없으면 service');
      expect(_text('limit', 'week'), _service);
    });

    test('other reasons ignore the limit kind', () {
      expect(_text('unavailable'), _unavailable);
      expect(_text('unavailable', 'minute'), _unavailable);
      expect(_text('error'), _error);
      expect(_text('error', 'day'), _error);
    });

    test('notice and follow-up are two dictionary keys', () {
      final keys = <String>[];
      final text = assistantFallbackMessage(
        AssistantReply.fromJson(_reply('limit', 'minute')),
        (key) {
          keys.add(key);
          return '<${keys.length}>';
        },
      );
      expect(keys, [
        '요청이 잠시 몰렸어요. 1분쯤 뒤에 다시 시도해 주세요.',
        '관련 있어 보이는 장소만 보여 드려요.',
      ]);
      expect(text, '<1> <2>');
    });
  });

  group('panel', () {
    setUp(() {
      resetCourseLastTab();
      resetAssistantHistory();
      RoadLegs.resetShared();
    });

    testWidgets('a limited reply shows the notice of the limit that was hit', (
      tester,
    ) async {
      final answers = [
        _reply('limit', 'minute'),
        _reply('limit', 'day'),
        _reply('limit', 'service'),
        _reply('limit'),
      ];
      var asked = 0;
      final log = <http.Request>[];
      await pumpCourse(
        tester,
        width: 360,
        tab: CourseTab.course,
        prefs: draftPrefs(ids: ['p1', 'p3']),
        log: log,
        respond: (r) =>
            r.url.path.endsWith('/assistant') ? answers[asked++] : null,
      );
      await tester.tap(find.text('✨ 여행 비서'));
      await settle(tester);

      Future<void> ask(String q) async {
        await tester.enterText(find.byType(TextField).last, q);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await settle(tester);
      }

      await ask('동쪽 바다');
      expect(find.text(_minute), findsOneWidget);
      expect(find.text(_service), findsNothing);
      // 관련 있어 보이는 장소는 그대로 보여 준다.
      expect(find.textContaining('성산일출봉'), findsWidgets);

      await ask('한 번 더');
      expect(find.text(_day), findsOneWidget);
      expect(find.text(_service), findsNothing);

      // 서비스 전체 한도 · 갈래가 없는 답은 예전 안내 그대로.
      await ask('또');
      expect(find.text(_service), findsOneWidget);
      await ask('다시');
      expect(find.text(_service), findsNWidgets(2));
      expect(find.text('서버의 한국어 안내'), findsNothing);

      // The limit notice is screen text: the next request sends it back as
      // the assistant's turn, as the web does, and nothing else is requested.
      final posts = log
          .where((r) => r.url.path.endsWith('/assistant'))
          .toList();
      expect(posts, hasLength(4));
      final messages = (jsonDecode(posts.last.body) as Map)['messages'] as List;
      expect(messages[1], {'role': 'assistant', 'text': _minute});
      expect(messages[3], {'role': 'assistant', 'text': _day});
      expect(tester.takeException(), isNull);
      await unpump(tester);
    });
  });
}
