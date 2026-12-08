/// 취향 상담 — pure rules (src/shared/taste-chat.ts · client/features/taste).
library;

import '../../../models/ai_limit.dart';
import '../../../models/json.dart';

/// 취향 상담 테마 — 맛집 · 카페 · 관광명소 · 숙소.
enum TasteTheme { restaurant, cafe, attraction, stay }

/// TASTE_LIMITS — the screen sends at most this much; the server trims more.
abstract final class TasteLimits {
  /// 한 번에 보내는 대화 수 (지금 질문 포함).
  static const messages = 16;

  /// 사용자 말 한 번의 글자 수.
  static const userChars = 500;

  /// 대화 기록에 싣는 상담사 답 한 번의 글자 수.
  static const assistantChars = 1500;

  /// 대화 기록 전체 글자 수.
  static const historyChars = 9000;

  /// 화면에 보여 주는 답의 글자 수.
  static const replyChars = 6000;

  /// 답 하나에 붙는 장소 카드 수.
  static const cards = 4;
}

/// A place card of a reply — every value comes from the server's data.
class TasteChatCard {
  const TasteChatCard({
    required this.id,
    required this.name,
    this.region = '',
    this.address = '',
    this.lead = '',
    this.youtuber = '',
    this.videoUrl = '',
    this.reviews = 0,
    this.naverUrl = '',
    this.placeId,
  });
  final String id, name, region, address, lead, youtuber, videoUrl, naverUrl;
  final int reviews;
  final String? placeId;

  static TasteChatCard? tryParse(Object? json) {
    final m = asMapOrNull(json);
    if (m == null) return null;
    final id = asText(m['id']);
    if (id == null) return null;
    return TasteChatCard(
      id: id,
      name: asString(m['name']),
      region: asString(m['region']),
      address: asString(m['address']),
      lead: asString(m['lead']),
      youtuber: asString(m['youtuber']),
      videoUrl: asString(m['videoUrl']),
      reviews: asInt(m['reviews']),
      naverUrl: asString(m['naverUrl']),
      placeId: asText(m['placeId']),
    );
  }
}

/// POST /api/taste-chat/:theme → TasteChatReply.
class TasteChatReply {
  const TasteChatReply({
    required this.reply,
    this.cards = const [],
    this.engine = 'none',
    this.fallback,
    this.limit,
  });
  final String reply;
  final List<TasteChatCard> cards;

  /// openai · gemini · keyword · none.
  final String engine;

  /// unavailable · limit · error.
  final String? fallback;

  /// fallback 이 limit 일 때 어느 한도인지 (없으면 service).
  final AiLimitKind? limit;

  factory TasteChatReply.fromJson(Object? json) {
    final m = asMap(json);
    return TasteChatReply(
      reply: asString(m['reply']),
      cards: [for (final c in asList(m['cards'])) ?TasteChatCard.tryParse(c)],
      engine: asString(m['engine'], 'none'),
      fallback: asText(m['fallback']),
      limit: aiLimitKindOf(m['limit']),
    );
  }
}

/// One turn of a consultation.
class TasteTurn {
  const TasteTurn.user(this.text) : role = 'user', reply = null, error = false;
  const TasteTurn.assistant(this.text, {this.reply, this.error = false})
    : role = 'assistant';
  final String role;
  final String text;
  final TasteChatReply? reply;
  final bool error;
  bool get isUser => role == 'user';
}

/// 테마별 대화 — kept for this run while the screen is closed or left
/// (TasteChat.tsx module `histories`).
final Map<TasteTheme, List<TasteTurn>> tasteHistories = {};

/// The request messages: error turns and empty texts dropped, the last 16,
/// assistant text cut to 1500 chars with the card ids it covered.
List<JsonMap> tasteRequestMessages(List<TasteTurn> turns) {
  final kept = turns.where((m) => !m.error && m.text.isNotEmpty).toList();
  final last = kept.length > TasteLimits.messages
      ? kept.sublist(kept.length - TasteLimits.messages)
      : kept;
  return [
    for (final m in last)
      if (m.isUser)
        {'role': 'user', 'text': m.text}
      else
        {
          'role': 'assistant',
          'text': _cut(m.text, TasteLimits.assistantChars),
          if (m.reply?.cards.isNotEmpty ?? false)
            'ids': [for (final c in m.reply!.cards) c.id],
        },
  ];
}

/// String.prototype.slice by UTF-16 code units.
String _cut(String s, int n) => s.length > n ? s.substring(0, n) : s;

/// The user's question: trimmed and cut to 500 chars.
String tasteQuestion(String raw) => _cut(raw.trim(), TasteLimits.userChars);

// ── 답 글 꾸미기 ────────────────────────────────────────────────────────

final _tableRow = RegExp(r'^\s*\|.*\|\s*$');
final _ruleChars = RegExp(r'^[\s:|-]+$');

/// 표의 구분 줄(|---|:--|).
bool isTableRule(String line) =>
    _ruleChars.hasMatch(line) && line.contains('--');

List<String> tableCells(String row) => row
    .trim()
    .replaceAll(RegExp(r'^\||\|$'), '')
    .split('|')
    .map((c) => c.trim())
    .toList();

/// A reply block: a table (rows of cells) or plain lines.
class ReplyBlock {
  const ReplyBlock.table(List<List<String>> this.table) : lines = null;
  ReplyBlock.lines(List<String> this.lines) : table = null;
  final List<List<String>>? table;
  final List<String>? lines;
}

/// ReplyText blocks — consecutive `| … |` rows become a table (separator rows
/// dropped), everything else is kept line by line.
List<ReplyBlock> replyBlocks(String text) {
  final out = <ReplyBlock>[];
  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final next = i + 1 < lines.length ? lines[i + 1] : '';
    if (_tableRow.hasMatch(lines[i]) && _tableRow.hasMatch(next)) {
      final rows = <List<String>>[];
      for (; i < lines.length && _tableRow.hasMatch(lines[i]); i++) {
        if (!isTableRule(lines[i])) rows.add(tableCells(lines[i]));
      }
      i--;
      out.add(ReplyBlock.table(rows));
    } else {
      final last = out.isEmpty ? null : out.last;
      if (last != null && last.lines != null) {
        last.lines!.add(lines[i]);
      } else {
        out.add(ReplyBlock.lines([lines[i]]));
      }
    }
  }
  return out;
}

enum InlineKind { text, bold, link }

class InlinePart {
  const InlinePart(this.kind, this.text);
  final InlineKind kind;
  final String text;
  @override
  String toString() => '${kind.name}:$text';
}

final _inlineSplit = RegExp(r'''(\*\*[^*\n]+\*\*|https?://[^\s<>"')\]]+)''');
final _bold = RegExp(r'^\*\*[^*\n]+\*\*$');

/// One line's **bold** and addresses — only addresses in [links] (the reply's
/// card URLs) become links; any other URL stays plain text.
List<InlinePart> inlineParts(String line, Set<String> links) {
  final out = <InlinePart>[];
  var pos = 0;
  void text(String s) {
    if (s.isNotEmpty) out.add(InlinePart(InlineKind.text, s));
  }

  for (final m in _inlineSplit.allMatches(line)) {
    text(line.substring(pos, m.start));
    final part = m[0]!;
    if (_bold.hasMatch(part)) {
      out.add(InlinePart(InlineKind.bold, part.substring(2, part.length - 2)));
    } else if (links.contains(part)) {
      out.add(InlinePart(InlineKind.link, part));
    } else {
      text(part);
    }
    pos = m.end;
  }
  text(line.substring(pos));
  return out;
}

final _heading = RegExp(r'^\s{0,3}#{1,6}\s+');

/// A `# heading` line → its text (shown bold), else null.
String? headingText(String line) {
  final m = _heading.firstMatch(line);
  return m == null ? null : line.substring(m.end);
}

/// The card URLs that may become links.
Set<String> cardLinks(List<TasteChatCard> cards) => {
  for (final c in cards) ...[
    if (c.videoUrl.isNotEmpty) c.videoUrl,
    if (c.naverUrl.isNotEmpty) c.naverUrl,
  ],
};

String mapSearchUrl(String name) =>
    'https://map.kakao.com/link/search/${Uri.encodeComponent('제주 $name')}';

const tasteFallback = <String, String>{
  'unavailable': 'AI 상담사를 지금 쓸 수 없어요. 자료에서 찾은 곳만 보여 드려요.',
  'limit': '오늘 AI 상담 한도에 닿았어요. 자료에서 찾은 곳만 보여 드려요.',
  'error': 'AI 상담사가 잠시 답하지 못했어요. 자료에서 찾은 곳만 보여 드려요.',
};

/// The grey notice under an assistant turn (TasteChat.tsx `notice`); '' when
/// there is none. 한 사람의 1분 · 하루 한도에 걸렸으면 찾은 곳이 없어도 그
/// 안내(언제 다시 되는지)를 보여 준다. [empty] is the theme's "nothing found"
/// sentence (TASTE_UI[theme].empty).
String tasteTurnNotice(
  TasteTurn m, {
  required String empty,
  required String Function(String) t,
}) {
  final r = m.reply;
  final hasCards = r != null && r.cards.isNotEmpty;
  final limit = aiPersonalLimitNotice(r?.fallback, r?.limit);
  if (limit != null) {
    return '${t(limit)}${hasCards ? ' ${t('자료에서 찾은 곳만 보여 드려요.')}' : ''}';
  }
  final fb = r?.fallback;
  if (fb != null) {
    return hasCards
        ? t(tasteFallback[fb] ?? tasteFallback['error']!)
        : t(empty);
  }
  return m.text.isEmpty ? t('알맞은 답을 찾지 못했어요. 조금 다르게 말해 주세요.') : '';
}

// ── 화면 설정 (client/features/taste/themes.ts) ─────────────────────────

class TasteExamples {
  const TasteExamples(this.title, this.items);
  final String title;
  final List<String> items;
}

class TasteThemeUi {
  const TasteThemeUi({
    required this.title,
    required this.sub,
    required this.short,
    required this.icon,
    required this.intro,
    required this.placeholder,
    required this.busy,
    required this.examples,
    required this.leadLabel,
    required this.empty,
    required this.notice,
  });
  final String title, sub, short, icon, intro, placeholder, busy;
  final List<TasteExamples> examples;
  final String leadLabel, empty, notice;
}

const tasteUi = <TasteTheme, TasteThemeUi>{
  TasteTheme.restaurant: TasteThemeUi(
    title: '맛집 취향 상담',
    sub: '유튜버 소개와 네이버 방문자 리뷰로, 취향에 맞는 맛집을 같이 찾아요',
    short: '맛집 상담',
    icon: '🍜',
    intro: '어떤 맛집을 찾으세요? 함께 가는 사람 · 여행 지역 · 먹고 싶은 음식을 편하게 말해 주세요.',
    placeholder: '예: 서쪽에서 혼자 먹기 좋은 국수집',
    busy: '맛집 자료를 살펴보는 중…',
    examples: [
      TasteExamples('취향으로 찾기', [
        '제주도에 왔는데 뭘 먹어야 할지 모르겠어',
        '서쪽에서 혼자 먹기 좋은 가성비 국수집 추천해 줘',
        '부모님과 함께 갈 갈치조림 맛집 알려 줘',
        '공항 근처에서 아침 식사하기 좋은 곳',
      ]),
      TasteExamples('소개 · 리뷰로 찾기', ['성시경이 소개한 곳 알려 줘', '양이 많다는 리뷰가 많은 흑돼지집']),
    ],
    leadLabel: '대표 메뉴',
    empty: '자료에서 맞는 곳을 찾지 못했어요. 음식 이름이나 지역을 넣어 다시 말해 주세요.',
    notice:
        '유튜버 소개와 수집해 둔 네이버 방문자 리뷰(맛집 70곳)를 근거로 답해요. 가격 · 영업시간은 방문 전에 확인하세요.',
  ),
  TasteTheme.cafe: TasteThemeUi(
    title: '카페 취향 상담',
    sub: '유튜버 소개와 네이버 방문자 리뷰로, 취향에 맞는 카페를 같이 찾아요',
    short: '카페 상담',
    icon: '☕',
    intro: '어떤 카페를 찾으세요? 함께 가는 사람 · 여행 지역 · 원하는 분위기나 메뉴를 편하게 말해 주세요.',
    placeholder: '예: 동쪽에서 오션뷰가 보이는 조용한 카페',
    busy: '카페 자료를 살펴보는 중…',
    examples: [
      TasteExamples('취향으로 찾기', [
        '제주에서 분위기 좋은 카페에 가고 싶어',
        '동쪽에서 오션뷰가 보이는 조용한 카페 추천해 줘',
        '혼자 책 읽기 좋은 차분한 카페 알려 줘',
        '소금빵이 맛있는 빵집 카페',
      ]),
      TasteExamples('메뉴 · 리뷰로 찾기', ['말차 라떼가 맛있는 곳', '사진이 잘 나오는 카페']),
    ],
    leadLabel: '대표 메뉴',
    empty: '자료에서 맞는 곳을 찾지 못했어요. 메뉴나 분위기, 지역을 넣어 다시 말해 주세요.',
    notice:
        '유튜버 소개와 수집해 둔 네이버 방문자 리뷰(카페 70곳)를 근거로 답해요. 가격 · 영업시간은 방문 전에 확인하세요.',
  ),
};
