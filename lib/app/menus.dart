/// Views, menus and the shared navigation value types
/// (client/components/Guide.tsx View · MENUS · HIKE_MENUS · FOOTER_VIEWS ·
/// menuOf, client/features/home/travel-info.ts, CourseRequest, CertPrefill).
///
/// Shared by the router, AppIntents and the feature entries.
library;

import '../models/course_place.dart';
import '../models/json.dart';

/// 화면 (View) — 홈·테마·코스 만들기·내 여행·커뮤니티 + 테마 안의
/// 한라산(plan·cert·route·weather)·맛집 기행·제주환상자전거길 + 보조 화면.
enum AppView {
  home,
  theme,
  course,
  saved,
  community,
  hike,
  plan,
  cert,
  route,
  weather,
  food,
  bike,
  data,
  rules,
  account;

  /// The web's view id ('home', 'plan' …).
  String get id => name;

  bool get isHikeTab => hikeTab != null;

  HikeTab? get hikeTab => switch (this) {
    plan => HikeTab.plan,
    cert => HikeTab.cert,
    route => HikeTab.route,
    weather => HikeTab.weather,
    _ => null,
  };

  static AppView? tryParse(String? id) {
    for (final v in values) {
      if (v.id == id) return v;
    }
    return null;
  }
}

/// 한라산 테마 안의 기능 (HikeTab).
enum HikeTab {
  plan,
  cert,
  route,
  weather;

  AppView get view => switch (this) {
    plan => AppView.plan,
    cert => AppView.cert,
    route => AppView.route,
    weather => AppView.weather,
  };

  static HikeTab? tryParse(String? id) {
    for (final v in values) {
      if (v.name == id) return v;
    }
    return null;
  }
}

/// menuOf — 한라산 · 맛집 기행 · 자전거길은 모두 테마에 속한다.
AppView menuOf(AppView v) =>
    v == AppView.hike || v.isHikeTab || v == AppView.food || v == AppView.bike
    ? AppView.theme
    : v;

/// A menu entry; label/short/desc are Korean keys (t() when drawn).
class MenuItem {
  const MenuItem(this.view, this.label, this.short, this.desc);
  final AppView view;
  final String label;
  final String short;
  final String desc;
}

/// MENUS — header (≥1280) and bottom nav, in this order.
const List<MenuItem> menus = [
  MenuItem(AppView.home, '홈', '홈', '제주 테마·인기 관광지·추천 코스·시티투어·오늘 날씨를 한눈에 봐요'),
  MenuItem(
    AppView.theme,
    '테마',
    '테마',
    '레저·문화·맛집·한라산 등반까지, 여행 테마를 고르고 나에게 맞는 코스를 찾아요',
  ),
  MenuItem(
    AppView.course,
    '코스 만들기',
    '코스 만들기',
    '제주 명소·맛집·숙소·올레를 담으면 날짜와 교통에 맞춰 일자별 동선과 시간표를 만들어요',
  ),
  MenuItem(
    AppView.saved,
    '내 여행',
    '내 여행',
    '코스 빌더 플랜과 한라산 등반 일정을 한곳에 모아 두고 다시 불러와요',
  ),
  MenuItem(AppView.community, '커뮤니티', '커뮤니티', '여행 후기·질문·동행·맛집·여행 팁을 여행자들과 나눠요'),
];

/// HIKE_MENUS.
const List<MenuItem> hikeMenus = [
  MenuItem(
    AppView.plan,
    '등반 플래너',
    '플래너',
    '기간·출발일을 넣으면 날씨와 이동 시간을 보고 일차별 일정을 짜요',
  ),
  MenuItem(
    AppView.cert,
    '0 to 1947 챌린지',
    '챌린지',
    '올레부터 백록담까지 위치와 사진으로 인증하면 배지를 받고 명예의 전당에 올라요',
  ),
  MenuItem(
    AppView.route,
    '코스 그리기',
    '그리기',
    '지도에 걸을 길을 직접 그리면 거리·고도·경사를 바로 계산해요',
  ),
  MenuItem(
    AppView.weather,
    '실시간 기상',
    '기상',
    '지금 위치의 기상청 실황·초단기예보와 한라산 관측소 값을 위성 지도에서 봐요',
  ),
];

/// FOOTER_VIEWS — 상단 메뉴에는 없고 화면 하단 링크로만 여는 화면.
const List<MenuItem> footerViews = [
  MenuItem(AppView.data, '데이터 출처', '데이터 출처', '플래너가 쓰는 데이터 출처를 정리해 두었어요'),
  MenuItem(
    AppView.rules,
    '규제 확인',
    '규제 확인',
    '우도 차량 운행제한·절대보전지역 규제를 근거 조문과 함께 확인해요(시범)',
  ),
];

/// 홈 여행정보 (travel-info.ts TRAVEL_INFO) — `?info=<kind>`.
enum TravelInfoKind {
  weather,
  exchange,
  duty,
  tour;

  static TravelInfoKind? tryParse(String? v) {
    for (final k in values) {
      if (k.name == v) return k;
    }
    return null;
  }
}

/// Where 맛집 기행 / 제주환상자전거길 ‹ returns to (the side that opened it).
enum BackTarget {
  home,
  theme;

  static BackTarget parse(String? v) => v == 'theme' ? theme : home;
}

/// 코스 빌더 탭 (CourseTabKey).
enum CourseTab {
  map,
  course,
  info,
  basket,
  recommend,
  itinerary;

  static CourseTab? tryParse(String? v) {
    for (final t in values) {
      if (t.name == v) return t;
    }
    return null;
  }
}

/// CourseRequest — open the course builder on [tab] (and the map preset
/// [cat]/[badge] or [listBadge]); [nonce] changes on every request so the
/// same tab can be re-requested. [cat] null with [allCats] true = 'all'.
class CourseRequest {
  const CourseRequest({
    required this.tab,
    this.cat,
    this.badge,
    this.listBadge,
    this.allCats = false,
    required this.nonce,
  });
  final CourseTab tab;
  final CourseCat? cat;
  final CourseBadge? badge;

  /// 인기 관광지 / 관심 (used when [badge] is null).
  final ListBadge? listBadge;
  final bool allCats;
  final int nonce;

  /// Query parameters of /course (tab, cat, badge, n).
  Map<String, String> toQuery() => {
    'tab': tab.name,
    if (cat != null) 'cat': cat!.name,
    if (cat == null && allCats) 'cat': 'all',
    if (badge != null)
      'badge': badge!.name
    else if (listBadge != null)
      'badge': listBadge!.name,
    'n': '$nonce',
  };

  static CourseRequest? fromQuery(Map<String, String> q) {
    final tab = CourseTab.tryParse(q['tab']);
    if (tab == null) return null;
    CourseCat? cat;
    for (final c in CourseCat.values) {
      if (c.name == q['cat']) cat = c;
    }
    CourseBadge? badge;
    for (final b in CourseBadge.values) {
      if (b.name == q['badge']) badge = b;
    }
    ListBadge? listBadge;
    for (final b in ListBadge.values) {
      if (b.name == q['badge']) listBadge = b;
    }
    return CourseRequest(
      tab: tab,
      cat: cat,
      badge: badge,
      listBadge: listBadge,
      allCats: q['cat'] == 'all',
      nonce: int.tryParse(q['n'] ?? '') ?? 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CourseRequest &&
      other.tab == tab &&
      other.cat == cat &&
      other.badge == badge &&
      other.listBadge == listBadge &&
      other.allCats == allCats &&
      other.nonce == nonce;

  @override
  int get hashCode => Object.hash(tab, cat, badge, listBadge, allCats, nonce);
}

/// 인증 미리 채우기 (features/plan/Timeline.tsx CertPrefill); [at] is the
/// request time so the same prefill can be re-sent.
class CertPrefill {
  const CertPrefill({this.route, this.targetId, this.courseId, this.at});
  final String? route;
  final String? targetId;
  final String? courseId;
  final int? at;

  CertPrefill stamped(int at) =>
      CertPrefill(route: route, targetId: targetId, courseId: courseId, at: at);
}

/// 규제 확인 deep-link parameters (`?rules=<tab>&scope=&place=&oreum=&zone=&card=`
/// and `#eco-stamps`).
class RulesQuery {
  const RulesQuery({
    this.tab,
    this.scope,
    this.place,
    this.oreum,
    this.zone,
    this.card,
    this.anchor,
  });

  /// '' | plan | report | eco | cards (null = default tab).
  final String? tab;
  final String? scope;
  final String? place;
  final String? oreum;
  final String? zone;
  final String? card;

  /// URL hash, e.g. 'eco-stamps'.
  final String? anchor;

  static const keys = ['scope', 'place', 'oreum', 'zone', 'card'];

  Map<String, String> toQuery() => {
    if (tab != null && tab!.isNotEmpty) 'tab': tab!,
    'scope': ?scope,
    'place': ?place,
    'oreum': ?oreum,
    'zone': ?zone,
    'card': ?card,
  };

  static RulesQuery fromQuery(
    Map<String, String> q, {
    String? tabKey = 'tab',
    String? anchor,
  }) => RulesQuery(
    tab: q[tabKey],
    scope: q['scope'],
    place: q['place'],
    oreum: q['oreum'],
    zone: q['zone'],
    card: q['card'],
    anchor: anchor == null || anchor.isEmpty ? null : anchor,
  );
}

/// Context for the place sheet (who opened it and for which trip day).
class PlaceSheetContext {
  const PlaceSheetContext({
    this.date,
    this.tripDays,
    this.driving,
    this.source,
    this.extra,
  });

  /// 'YYYY-MM-DD' (KST) of the trip day, for public data / ferries.
  final String? date;

  /// PlaceSheet `tripDays` — every trip day, highlighted in the crowd
  /// forecast ([] = none, as the web home and food pages pass). Null: [date]
  /// alone, or else the course draft's days.
  final List<String>? tripDays;

  /// Rental car (true) or public transport (false).
  final bool? driving;

  /// 'home' | 'theme' | 'course' | 'map' … (free text).
  final String? source;
  final JsonMap? extra;
}
