/// 커뮤니티 model (src/shared/community.ts) — categories, regions, posts,
/// comments, the itinerary snapshot and the validators, in pure Dart.
library;

import '../../models/json.dart';

class CommunityCategory {
  const CommunityCategory(this.id, this.label, this.icon, this.description);
  final String id, label, icon, description;
}

/// COMMUNITY_CATEGORIES (labels/descriptions are i18n keys).
const communityCategories = [
  CommunityCategory('story', '여행 후기', 'camera', '다녀온 제주의 순간을 나눠요'),
  CommunityCategory('question', '질문·추천', 'help', '궁금한 제주, 여행자에게 물어봐요'),
  CommunityCategory('companion', '동행 찾기', 'user', '취향이 맞는 여행자를 만나요'),
  CommunityCategory('food', '맛집·카페', 'food', '다시 가고 싶은 한 끼와 커피'),
  CommunityCategory('tip', '여행 팁', 'bookmark', '직접 알아낸 알찬 여행 정보'),
];

/// COMMUNITY_REGIONS.
const communityRegions = [
  ('all', '제주 전역'),
  ('jeju', '제주시'),
  ('seogwipo', '서귀포'),
  ('east', '동부'),
  ('west', '서부'),
  ('hallasan', '한라산'),
  ('islands', '우도·추자'),
];

CommunityCategory? categoryOf(String id) {
  for (final c in communityCategories) {
    if (c.id == id) return c;
  }
  return null;
}

String regionLabel(String id) {
  for (final r in communityRegions) {
    if (r.$1 == id) return r.$2;
  }
  return '';
}

final uuidPattern = RegExp(
  r'^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$',
  caseSensitive: false,
);

class ItineraryStop {
  const ItineraryStop(this.name, this.category);
  final String name, category;
  JsonMap toJson() => {'name': name, 'category': category};
}

class ItineraryDay {
  const ItineraryDay(this.day, this.date, this.stops);
  final int day;
  final String date;
  final List<ItineraryStop> stops;
  JsonMap toJson() => {
    'day': day,
    'date': date,
    'stops': [for (final s in stops) s.toJson()],
  };
}

/// CommunityItinerary — a frozen copy of a saved trip (no coordinates,
/// account or transport details).
class CommunityItinerary {
  const CommunityItinerary({
    required this.kind,
    required this.title,
    required this.startDate,
    required this.endDate,
    required this.days,
  });
  final String kind;
  final String title, startDate, endDate;
  final List<ItineraryDay> days;
  JsonMap toJson() => {
    'kind': kind,
    'title': title,
    'startDate': startDate,
    'endDate': endDate,
    'days': [for (final d in days) d.toJson()],
  };
}

final _ctrl = RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]');
final _iso = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// communityText — trimmed, CRLF → LF, [min]..[max] code points, no
/// control characters; null otherwise.
String? communityText(Object? value, int max, [int min = 1]) {
  if (value is! String) return null;
  final text = value.trim().replaceAll(RegExp(r'\r\n?'), '\n');
  final n = text.runes.length;
  return n >= min && n <= max && !_ctrl.hasMatch(text) ? text : null;
}

String? _optional(Object? value, int max) {
  if (value == null || value == '') return '';
  return communityText(value, max, 1);
}

/// The marker for "present but invalid" ([readCommunityItinerary]).
const invalidItinerary = Object();

/// readCommunityItinerary — null when absent, [invalidItinerary] when the
/// shape is wrong, else the normalised itinerary.
Object? readCommunityItinerary(Object? value) {
  if (value == null) return null;
  if (value is! Map) return invalidItinerary;
  final v = asMap(value);
  final kind = v['kind'];
  final rawDays = v['days'];
  if ((kind != 'course' && kind != 'hike') ||
      rawDays is! List ||
      rawDays.isEmpty ||
      rawDays.length > 14) {
    return invalidItinerary;
  }
  final title = communityText(v['title'], 40, 1);
  final start = _optional(v['startDate'], 10);
  final end = _optional(v['endDate'], 10);
  if (title == null ||
      start == null ||
      end == null ||
      (start.isNotEmpty && !_iso.hasMatch(start)) ||
      (end.isNotEmpty && !_iso.hasMatch(end)) ||
      (start.isNotEmpty && end.isNotEmpty && end.compareTo(start) < 0)) {
    return invalidItinerary;
  }
  final seen = <int>{};
  final days = <ItineraryDay>[];
  var total = 0;
  for (final item in rawDays) {
    if (item is! Map) return invalidItinerary;
    final d = asMap(item);
    final date = _optional(d['date'], 10);
    final n = d['day'];
    final stops = d['stops'];
    if (n is! int ||
        n < 1 ||
        n > 14 ||
        seen.contains(n) ||
        date == null ||
        (date.isNotEmpty && !_iso.hasMatch(date)) ||
        stops is! List ||
        stops.isEmpty ||
        stops.length > 24) {
      return invalidItinerary;
    }
    final out = <ItineraryStop>[];
    for (final s in stops) {
      if (s is! Map) return invalidItinerary;
      final name = communityText(s['name'], 80, 1);
      final cat = _optional(s['category'], 24);
      if (name == null || cat == null) return invalidItinerary;
      out.add(ItineraryStop(name, cat));
    }
    seen.add(n);
    total += out.length;
    days.add(ItineraryDay(n, date, out));
  }
  if (total > 80) return invalidItinerary;
  return CommunityItinerary(
    kind: kind as String,
    title: title,
    startDate: start,
    endDate: end,
    days: days,
  );
}

CommunityItinerary? itineraryOrNull(Object? raw) {
  final v = readCommunityItinerary(raw);
  return v is CommunityItinerary ? v : null;
}

/// CommunityInput after validation.
class CommunityInput {
  const CommunityInput({
    required this.title,
    required this.body,
    required this.category,
    required this.region,
    this.hasItinerary = false,
    this.itinerary,
  });
  final String title, body, category, region;
  final bool hasItinerary;
  final CommunityItinerary? itinerary;
  JsonMap toJson() => {
    'title': title,
    'body': body,
    'category': category,
    'region': region,
    if (hasItinerary) 'itinerary': itinerary?.toJson(),
  };
}

/// validateCommunityPost — null when invalid.
CommunityInput? validateCommunityPost({
  required String title,
  required String body,
  required String category,
  required String region,
  bool hasItinerary = true,
  CommunityItinerary? itinerary,
}) {
  final t = communityText(title, 120, 2);
  final b = communityText(body, 10000, 2);
  if (t == null ||
      t.contains('\n') ||
      b == null ||
      categoryOf(category) == null ||
      !communityRegions.any((r) => r.$1 == region)) {
    return null;
  }
  Object? it;
  if (hasItinerary) {
    it = readCommunityItinerary(itinerary?.toJson());
    if (identical(it, invalidItinerary)) return null;
  }
  return CommunityInput(
    title: t,
    body: b,
    category: category,
    region: region,
    hasItinerary: hasItinerary,
    itinerary: it as CommunityItinerary?,
  );
}

class CommunityAuthor {
  const CommunityAuthor({
    required this.name,
    required this.member,
    required this.number,
    required this.isOwner,
  });
  final String name;
  final bool member;
  final int? number;
  final bool isOwner;
  factory CommunityAuthor.fromJson(Object? raw) {
    final m = asMap(raw);
    return CommunityAuthor(
      name: asString(m['name']),
      member: asBool(m['member']),
      number: asIntOrNull(m['number']),
      isOwner: asBool(m['isOwner']),
    );
  }
}

class CommunityPost {
  const CommunityPost(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get title => asString(raw['title']);
  String get body => asString(raw['body']);
  String get category => asString(raw['category']);
  String get region => asString(raw['region']);
  CommunityItinerary? get itinerary => itineraryOrNull(raw['itinerary']);
  CommunityAuthor get author => CommunityAuthor.fromJson(raw['author']);
  String get createdAt => asString(raw['createdAt']);
  String get updatedAt => asString(raw['updatedAt']);
  int get revision => asInt(raw['revision']);
  int get commentCount => asInt(raw['commentCount']);
  int get likeCount => asInt(raw['likeCount']);
}

class CommunityComment {
  const CommunityComment(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get body => asString(raw['body']);
  CommunityAuthor get author => CommunityAuthor.fromJson(raw['author']);
  bool get isPostAuthor => asBool(raw['isPostAuthor']);
  String get createdAt => asString(raw['createdAt']);
  bool get deleted => asBool(raw['deleted']);
}

class CommunityList {
  const CommunityList(this.posts, this.total, this.page, this.hasMore);
  final List<CommunityPost> posts;
  final int total, page;
  final bool hasMore;
  factory CommunityList.fromJson(Object? raw) {
    final m = asMap(raw);
    return CommunityList(
      [for (final p in asMaps(m['posts'])) CommunityPost(p)],
      asInt(m['total']),
      asInt(m['page'], 1),
      asBool(m['hasMore']),
    );
  }
}

class CommunityDetail {
  const CommunityDetail({
    required this.post,
    required this.comments,
    required this.commentPage,
    required this.hasMoreComments,
    required this.liked,
  });
  final CommunityPost post;
  final List<CommunityComment> comments;
  final int commentPage;
  final bool hasMoreComments;
  final bool liked;
  factory CommunityDetail.fromJson(Object? raw) {
    final m = asMap(raw);
    return CommunityDetail(
      post: CommunityPost(asMap(m['post'])),
      comments: [for (final c in asMaps(m['comments'])) CommunityComment(c)],
      commentPage: asInt(m['commentPage'], 1),
      hasMoreComments: asBool(m['hasMoreComments']),
      liked: asBool(m['liked']),
    );
  }
}
