import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jeju_tour_flutter/features/food/entry.dart';
import 'package:jeju_tour_flutter/features/food/taste/taste_chat.dart';
import 'package:jeju_tour_flutter/features/food/taste/taste_logic.dart';

import '../home/harness.dart';

void main() {
  setUp(() {
    tasteHistories.clear();
    tastePending.clear();
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('food tour tabs render at $width px', (tester) async {
      await pumpWp1(
        tester,
        width: width,
        height: 1400,
        location: '/theme/food?from=theme',
      );
      expect(find.byType(FoodEntry), findsOneWidget);
      expectClean(tester);
      expect(find.text('제주 맛집 기행'), findsOneWidget);
      expect(find.text('취향 상담'), findsWidgets);
      expect(find.text('🍜 맛집 취향 상담'), findsOneWidget);
      expect(find.text('시장·오일장'), findsOneWidget);
      expect(find.textContaining('맛집 목록 · '), findsOneWidget);

      // A menu chip filters the list.
      await tester.tap(find.byKey(const ValueKey('menu-noodle')));
      await tester.pump();
      expectClean(tester);

      for (final tab in ['코스', '오일장', '여행 정보']) {
        await tester.tap(find.text(tab).last);
        await tester.pump();
        expectClean(tester);
      }
      expect(find.text('제주 대표 메뉴'), findsOneWidget);
      await tester.tap(find.text('오일장').last);
      await tester.pump();
      expect(find.textContaining('제주 오일장 · 7'), findsOneWidget);
      await tester.tap(find.text('코스').last);
      await tester.pump();
      expect(find.text('해장국으로 여는 원도심 먹방'), findsOneWidget);
      // The FAB shows outside 먹거리.
      expect(find.byKey(const ValueKey('taste-fab')), findsOneWidget);
      expectClean(tester);
      await unpumpWp1(tester);
    });
  }

  testWidgets('taste chat sends the conversation and links only card URLs', (
    tester,
  ) async {
    await pumpWp1(
      tester,
      width: 1280,
      height: 1400,
      location: '/theme/food?from=home',
      extra: (r) => r.url.path == '/api/taste-chat/restaurant'
          ? http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'reply':
                      '**자매국수**를 추천해요. https://youtu.be/v1 https://fake.example/x\n| 이름 | 메뉴 |\n|---|---|\n| 자매국수 | 고기국수 12,000원 |',
                  'engine': 'openai',
                  'cards': [
                    {
                      'id': 'JEJU-001',
                      'name': '자매국수',
                      'region': '제주시',
                      'address': '제주시 탑동로 23',
                      'lead': '고기국수',
                      'youtuber': '성시경',
                      'videoUrl': 'https://youtu.be/v1',
                      'reviews': 12,
                      'naverUrl': '',
                    },
                  ],
                },
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            )
          : null,
    );
    await tester.tap(find.byKey(const ValueKey('taste-open-restaurant')));
    await tester.pumpAndSettle();
    expect(
      find.text('어떤 맛집을 찾으세요? 함께 가는 사람 · 여행 지역 · 먹고 싶은 음식을 편하게 말해 주세요.'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('taste-input')),
      '  국수집 추천  ',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('taste-send')));
    await settle(tester);
    final req = requests.lastWhere(
      (r) => r.path == '/api/taste-chat/restaurant',
    );
    expect(req.method, 'POST');
    expect(req.body, {
      'messages': [
        {'role': 'user', 'text': '국수집 추천'},
      ],
      'locale': 'ko',
    });
    expect(find.text('고기국수 12,000원'), findsOneWidget);
    expect(
      find.text('https://youtu.be/v1'),
      findsOneWidget,
      reason: 'card URL → link',
    );
    expect(find.text('소개 영상'), findsOneWidget);
    expect(find.textContaining('네이버 리뷰 12건'), findsOneWidget);
    expectClean(tester);
    // The turn is kept for this run.
    expect(tasteHistories[TasteTheme.restaurant], hasLength(2));
    await tester.tap(find.bySemanticsLabel('닫기').last);
    await tester.pumpAndSettle();
    await unpumpWp1(tester);
  });

  testWidgets('a reopened taste panel keeps the pending request busy', (
    tester,
  ) async {
    await pumpWp1(
      tester,
      width: 1280,
      height: 1400,
      location: '/theme/food?from=home',
    );
    tasteHistories[TasteTheme.restaurant] = const [TasteTurn.user('국수집')];
    tastePending[TasteTheme.restaurant] = DateTime.now().subtract(
      const Duration(seconds: 10),
    );
    await tester.tap(find.byKey(const ValueKey('taste-open-restaurant')));
    await tester.pumpAndSettle();
    expect(find.text('자료를 꼼꼼히 읽고 있어요 — 30초쯤 걸릴 수 있어요'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('taste-input')), '또');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('taste-send')));
    await tester.pump();
    expect(
      requests.where((r) => r.path.startsWith('/api/taste-chat')),
      isEmpty,
    );
    tastePending.remove(TasteTheme.restaurant);
    tasteSessions.changed();
    await tester.pumpAndSettle();
    expect(find.text('자료를 꼼꼼히 읽고 있어요 — 30초쯤 걸릴 수 있어요'), findsNothing);
    await tester.tap(find.bySemanticsLabel('닫기').last);
    await tester.pumpAndSettle();
    await unpumpWp1(tester);
  });
}
