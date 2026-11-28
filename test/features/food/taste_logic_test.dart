import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/food/taste/taste_logic.dart';

void main() {
  group('request messages', () {
    test('the last 16 non-error turns, assistant text cut to 1500', () {
      const card = TasteChatCard(id: 'JEJU-001', name: '자매국수');
      final turns = <TasteTurn>[
        for (var i = 0; i < 12; i++) ...[
          TasteTurn.user('q$i'),
          if (i.isEven)
            TasteTurn.assistant(
              'a$i ${'가' * 2000}',
              reply: const TasteChatReply(reply: '', cards: [card]),
            )
          else
            TasteTurn.assistant('실패', error: true),
        ],
        const TasteTurn.assistant(''),
        const TasteTurn.user('last'),
      ];
      final m = tasteRequestMessages(turns);
      expect(m, hasLength(16));
      expect(m.last, {'role': 'user', 'text': 'last'});
      expect(
        m.any((x) => x['text'] == '실패'),
        isFalse,
        reason: 'errors are dropped',
      );
      expect(
        m.any((x) => x['text'] == ''),
        isFalse,
        reason: 'empty texts are dropped',
      );
      final assistant = m.firstWhere((x) => x['role'] == 'assistant');
      expect((assistant['text'] as String).length, TasteLimits.assistantChars);
      expect(assistant['ids'], ['JEJU-001']);
      // Kept turns are the newest, in order.
      expect(m.first['text'], isNot('q0'));
    });

    test('the question is trimmed and cut to 500 chars', () {
      expect(tasteQuestion('  국수  '), '국수');
      expect(tasteQuestion('가' * 900).length, 500);
    });

    test('reply JSON parsing keeps only valid cards', () {
      final r = TasteChatReply.fromJson({
        'reply': '추천해요',
        'engine': 'keyword',
        'fallback': 'limit',
        'cards': [
          {'id': 'JEJU-002', 'name': '카페', 'reviews': 3, 'placeId': 'cur-9'},
          {'name': 'no id'},
        ],
      });
      expect(r.cards.single.placeId, 'cur-9');
      expect(r.fallback, 'limit');
      expect(r.engine, 'keyword');
    });
  });

  group('reply formatting', () {
    test('only card URLs become links; others stay text', () {
      const card = 'https://youtu.be/abc';
      final parts = inlineParts(
        '영상 $card 또는 https://evil.example/x **꼭** 보세요',
        {card},
      );
      expect(parts.where((p) => p.kind == InlineKind.link).map((p) => p.text), [
        card,
      ]);
      expect(parts.where((p) => p.kind == InlineKind.bold).map((p) => p.text), [
        '꼭',
      ]);
      expect(
        parts.where((p) => p.kind == InlineKind.text).map((p) => p.text).join(),
        contains('https://evil.example/x'),
      );
    });

    test('card links come from video and Naver URLs', () {
      const c = TasteChatCard(
        id: 'a',
        name: 'n',
        videoUrl: 'https://v',
        naverUrl: '',
      );
      expect(cardLinks([c]), {'https://v'});
    });

    test('tables, rules and headings', () {
      final blocks = replyBlocks(
        '# 추천\n소개 글\n| 이름 | 메뉴 |\n|---|:--|\n| 자매국수 | 고기국수 |\n끝',
      );
      expect(blocks, hasLength(3));
      expect(blocks[0].lines, ['# 추천', '소개 글']);
      expect(blocks[1].table, [
        ['이름', '메뉴'],
        ['자매국수', '고기국수'],
      ]);
      expect(blocks[2].lines, ['끝']);
      expect(headingText('## 제목'), '제목');
      expect(headingText('본문'), isNull);
      // A single | row is not a table.
      expect(replyBlocks('| 하나 |').single.lines, ['| 하나 |']);
      expect(isTableRule('|---|---|'), isTrue);
      expect(isTableRule('| - |'), isFalse);
    });

    test('a long rule-like line stays fast', () {
      final sw = Stopwatch()..start();
      replyBlocks('|${'-' * 20000}x|\n|${'-' * 20000}|');
      expect(sw.elapsedMilliseconds, lessThan(1000));
    });
  });
}
