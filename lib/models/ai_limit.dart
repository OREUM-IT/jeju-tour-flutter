/// AI 사용 한도의 갈래와 그 안내 (src/shared/types.ts AiLimitKind ·
/// src/shared/ai-limit-text.ts) — 여행 비서와 취향 상담이 같은 문구를 쓴다.
library;

import 'json.dart';

/// AiLimitKind — minute: 1분 한도(잠시 뒤 다시) · day: 이 사람의 하루 한도 ·
/// service: 서비스 전체 하루 한도.
enum AiLimitKind { minute, day, service }

/// The reply's `limit` field; null when it is missing or not one of the
/// web's three values (the screens then show what they showed before).
AiLimitKind? aiLimitKindOf(Object? json) =>
    enumByName(AiLimitKind.values, json);

/// AI_LIMIT_NOTICE — keys of the web dictionaries. The service-wide day
/// limit has no entry: each screen keeps its own sentence for it.
const aiLimitNotice = <AiLimitKind, String>{
  AiLimitKind.minute: '요청이 잠시 몰렸어요. 1분쯤 뒤에 다시 시도해 주세요.',
  AiLimitKind.day: '오늘 쓸 수 있는 횟수를 모두 썼어요. 내일 다시 이용해 주세요.',
};

/// The notice for a reply that hit this person's per-minute or per-day limit
/// (`fallback === 'limit' && (limit === 'minute' || limit === 'day')` in
/// Assistant.tsx fallbackText and TasteChat.tsx); null for every other reply.
String? aiPersonalLimitNotice(String? fallback, AiLimitKind? limit) =>
    fallback == 'limit' ? aiLimitNotice[limit] : null;
