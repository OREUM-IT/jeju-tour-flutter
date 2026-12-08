import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/models/ai_limit.dart';

void main() {
  test('the limit kind is one of the web\'s three values or nothing', () {
    expect(aiLimitKindOf('minute'), AiLimitKind.minute);
    expect(aiLimitKindOf('day'), AiLimitKind.day);
    expect(aiLimitKindOf('service'), AiLimitKind.service);
    for (final other in [null, '', 'hour', 'Minute', 1, true, <String>[]]) {
      expect(aiLimitKindOf(other), isNull, reason: '$other');
    }
  });

  test('AI_LIMIT_NOTICE has the per-minute and the per-day sentence only', () {
    expect(aiLimitNotice, {
      AiLimitKind.minute: '요청이 잠시 몰렸어요. 1분쯤 뒤에 다시 시도해 주세요.',
      AiLimitKind.day: '오늘 쓸 수 있는 횟수를 모두 썼어요. 내일 다시 이용해 주세요.',
    });
  });

  test('the personal notice needs fallback "limit" and minute or day', () {
    expect(
      aiPersonalLimitNotice('limit', AiLimitKind.minute),
      aiLimitNotice[AiLimitKind.minute],
    );
    expect(
      aiPersonalLimitNotice('limit', AiLimitKind.day),
      aiLimitNotice[AiLimitKind.day],
    );
    // 서비스 전체 한도 · 갈래 없음 → 화면의 예전 안내.
    expect(aiPersonalLimitNotice('limit', AiLimitKind.service), isNull);
    expect(aiPersonalLimitNotice('limit', null), isNull);
    // A limit kind next to another fallback (or none) means nothing.
    for (final fallback in ['unavailable', 'error', null]) {
      for (final kind in [...AiLimitKind.values, null]) {
        expect(aiPersonalLimitNotice(fallback, kind), isNull);
      }
    }
  });
}
