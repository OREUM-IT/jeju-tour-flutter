import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jeju_tour_flutter/features/food/taste/taste_chat.dart';
import 'package:jeju_tour_flutter/features/food/taste/taste_logic.dart';
import 'package:jeju_tour_flutter/models/ai_limit.dart';

import '../home/harness.dart';

/// prototype/tests/taste-chat.spec.ts — 「맛집 취향 상담: 사용 한도에 걸리면
/// 언제 다시 되는지 알려 준다 (1분 · 내 하루 · 서비스 전체)」 and the notice
/// rule of TasteChat.tsx behind it.
const _noodle = <String, Object?>{
  'id': 'JEJU-007',
  'name': '옛날국수갤러리',
  'region': '제주 서쪽',
  'address': '제주 제주시 한경면 고산로 73 1층 (고산리)',
  'lead': '초대형 국수',
  'youtuber': '쯔양',
  'videoUrl': 'https://www.youtube.com/watch?v=VIDEO007',
  'reviews': 99,
  'naverUrl': 'https://m.place.naver.com/restaurant/7/review/visitor',
};

Map<String, Object?> _limited(
  List<Object?> cards, [
  Object? limit,
  String fallback = 'limit',
]) => {
  'reply': '',
  'cards': cards,
  'engine': 'keyword',
  'retrieval': 'bm25',
  'query': '국수',
  'fallback': fallback,
  'limit': ?limit,
};

const _minuteWithCards = '요청이 잠시 몰렸어요. 1분쯤 뒤에 다시 시도해 주세요. 자료에서 찾은 곳만 보여 드려요.';
const _minute = '요청이 잠시 몰렸어요. 1분쯤 뒤에 다시 시도해 주세요.';
const _dayWithCards = '오늘 쓸 수 있는 횟수를 모두 썼어요. 내일 다시 이용해 주세요. 자료에서 찾은 곳만 보여 드려요.';
const _day = '오늘 쓸 수 있는 횟수를 모두 썼어요. 내일 다시 이용해 주세요.';
const _service = '오늘 AI 상담 한도에 닿았어요. 자료에서 찾은 곳만 보여 드려요.';
const _empty = '자료에서 맞는 곳을 찾지 못했어요. 음식 이름이나 지역을 넣어 다시 말해 주세요.';

String _notice(Map<String, Object?> reply) {
  final r = TasteChatReply.fromJson(reply);
  return tasteTurnNotice(
    TasteTurn.assistant(r.reply, reply: r),
    empty: _empty,
    t: (key) => key,
  );
}

void main() {
  setUp(() {
    tasteHistories.clear();
    tastePending.clear();
  });

  group('notice', () {
    test('the reply keeps the limit kind; unknown or missing is null', () {
      AiLimitKind? kind(Object? limit) =>
          TasteChatReply.fromJson(_limited(const [], limit)).limit;
      expect(kind('minute'), AiLimitKind.minute);
      expect(kind('day'), AiLimitKind.day);
      expect(kind('service'), AiLimitKind.service);
      expect(kind(null), isNull);
      expect(kind('week'), isNull);
    });

    test(
      'per-minute and per-day limits: the notice, with or without cards',
      () {
        expect(_notice(_limited([_noodle], 'minute')), _minuteWithCards);
        expect(_notice(_limited(const [], 'minute')), _minute);
        expect(_notice(_limited([_noodle], 'day')), _dayWithCards);
        // 찾은 곳이 없어도 「찾지 못했어요」가 아니라 한도 안내를 보여 준다.
        expect(_notice(_limited(const [], 'day')), _day);
      },
    );

    test('the service-wide limit keeps the earlier texts', () {
      expect(_notice(_limited([_noodle], 'service')), _service);
      expect(_notice(_limited(const [], 'service')), _empty);
      // 갈래가 없으면 service · 모르는 값도 예전대로.
      expect(_notice(_limited([_noodle])), _service);
      expect(_notice(_limited(const [])), _empty);
      expect(_notice(_limited([_noodle], 'week')), _service);
    });

    test('other reasons ignore the limit kind', () {
      expect(
        _notice(_limited([_noodle], 'minute', 'unavailable')),
        'AI 상담사를 지금 쓸 수 없어요. 자료에서 찾은 곳만 보여 드려요.',
      );
      expect(
        _notice(_limited([_noodle], 'day', 'error')),
        'AI 상담사가 잠시 답하지 못했어요. 자료에서 찾은 곳만 보여 드려요.',
      );
      expect(_notice(_limited(const [], 'minute', 'unavailable')), _empty);
    });

    test('without a fallback: only an empty answer gets a notice', () {
      const answered = TasteChatReply(reply: '어느 지역을 여행하고 계세요?');
      String notice(TasteTurn m) =>
          tasteTurnNotice(m, empty: _empty, t: (key) => key);
      expect(notice(const TasteTurn.assistant('어느 지역', reply: answered)), '');
      expect(
        notice(const TasteTurn.assistant('', reply: TasteChatReply(reply: ''))),
        '알맞은 답을 찾지 못했어요. 조금 다르게 말해 주세요.',
      );
      // 요청 실패 안내에는 붙지 않는다.
      expect(notice(const TasteTurn.assistant('실패', error: true)), '');
    });

    test('notice and follow-up are two dictionary keys', () {
      final keys = <String>[];
      final r = TasteChatReply.fromJson(_limited([_noodle], 'day'));
      final text = tasteTurnNotice(
        TasteTurn.assistant('', reply: r),
        empty: _empty,
        t: (key) {
          keys.add(key);
          return '<${keys.length}>';
        },
      );
      expect(keys, [_day, '자료에서 찾은 곳만 보여 드려요.']);
      expect(text, '<1> <2>');
    });
  });

  testWidgets('맛집 취향 상담: 사용 한도에 걸리면 언제 다시 되는지 알려 준다 (1분 · 내 하루 · 서비스 전체)', (
    tester,
  ) async {
    final answers = [
      _limited([_noodle], 'minute'),
      _limited(const [], 'day'),
      _limited([_noodle], 'service'),
    ];
    var asked = 0;
    await pumpWp1(
      tester,
      width: 1280,
      height: 2000,
      location: '/theme/food?from=home',
      extra: (r) => r.url.path == '/api/taste-chat/restaurant'
          ? http.Response(
              jsonEncode({'success': true, 'data': answers[asked++]}),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            )
          : null,
    );
    await tester.tap(find.byKey(const ValueKey('taste-open-restaurant')));
    await tester.pumpAndSettle();

    Future<void> ask(String q) async {
      await tester.enterText(find.byKey(const ValueKey('taste-input')), q);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('taste-send')));
      await settle(tester);
    }

    // One 「지도에서 찾기」 link per place card.
    final cards = find.text('지도에서 찾기');

    await ask('국수');
    expect(find.text(_minuteWithCards), findsOneWidget);
    expect(cards, findsOneWidget);

    // 찾은 곳이 없어도 「찾지 못했어요」가 아니라 한도 안내를 보여 준다
    await ask('국수 하나 더');
    expect(find.text(_day), findsOneWidget);
    expect(find.text(_empty), findsNothing);
    expect(cards, findsOneWidget);

    // 서비스 전체 한도는 예전 안내 그대로
    await ask('국수 또');
    expect(find.text(_service), findsOneWidget);
    expect(cards, findsNWidgets(2));

    expect(
      requests.where((r) => r.path == '/api/taste-chat/restaurant'),
      hasLength(3),
    );
    expectClean(tester);
    await tester.tap(find.bySemanticsLabel('닫기').last);
    await tester.pumpAndSettle();
    await unpumpWp1(tester);
  });
}
