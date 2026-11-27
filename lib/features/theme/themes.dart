/// 제주 테마 목록 (client/features/theme/themes.ts) — shared by the home hero
/// slider and the 테마 posters. Text fields are Korean i18n keys.
library;

import 'package:flutter/painting.dart';

import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../models/categories.dart';
import '../../models/course_place.dart';
import '../../ui/hero_slider.dart';

/// Where a theme opens.
sealed class ThemeTo {
  const ThemeTo();
}

class ThemeToCat extends ThemeTo {
  const ThemeToCat(this.cat);
  final CourseCat cat;
}

class ThemeToBadge extends ThemeTo {
  const ThemeToBadge(this.badge);
  final CourseBadge badge;
}

enum ThemeView { food, hike, bike }

class ThemeToView extends ThemeTo {
  const ThemeToView(this.view);
  final ThemeView view;
}

class JejuTheme {
  const JejuTheme({
    required this.key,
    required this.kicker,
    required this.tab,
    required this.icon,
    required this.title,
    required this.sub,
    this.img,
    this.imgs = const [],
    this.thumb,
    this.pos,
    this.tint,
    this.glyph,
    required this.cta,
    this.meta,
    required this.to,
  });
  final String key, kicker, tab, icon, title, sub, cta;
  final String? img, thumb, glyph, meta;
  final List<String> imgs;

  /// object-position of the poster photo (0..1 fractions).
  final Alignment? pos;
  final Color? tint;
  final ThemeTo to;
}

const _commons = 'https://commons.wikimedia.org/wiki/Special:FilePath/';

final List<JejuTheme> jejuThemes = [
  JejuTheme(
    key: 'sea',
    kicker: '해양·자연경관',
    tab: '해양',
    icon: catOf[CourseCat.sea]!.icon,
    title: '바다와 일출,\n제주 동쪽 해안으로',
    sub: '성산일출봉·섭지코지·우도 — 해안 명소를 코스에 담아 보세요.',
    img: 'assets/images/seongsan-sunrise.jpg',
    imgs: const ['assets/images/seongsan-sunrise.jpg', 'assets/images/olle-16.jpg'],
    thumb: 'assets/images/thumb/seongsan-sunrise.jpg',
    cta: '해양 테마 장소 보기',
    to: const ThemeToCat(CourseCat.sea),
  ),
  JejuTheme(
    key: 'heal',
    kicker: '힐링·생태·체험',
    tab: '힐링',
    icon: catOf[CourseCat.heal]!.icon,
    title: '오름과 숲길에서\n천천히 쉬어가기',
    sub: '오름·곶자왈·수목원 — 걷고 쉬는 힐링 장소를 모았어요.',
    img: 'assets/images/wonmul-oreum.jpg',
    imgs: const ['assets/images/wonmul-oreum.jpg', 'assets/images/olle-14.jpg'],
    thumb: 'assets/images/thumb/wonmul-oreum.jpg',
    cta: '힐링 테마 장소 보기',
    to: const ThemeToCat(CourseCat.heal),
  ),
  JejuTheme(
    key: 'food',
    kicker: '테마 · 맛집 기행',
    tab: '맛집 기행',
    icon: '🍜',
    title: '흑돼지, 고기국수,\n시장 골목 맛집 기행',
    sub: '메뉴로 고르는 맛집, 권역별 먹방 코스, 오늘 서는 오일장까지 — 제주를 맛으로 여행해요.',
    img: 'assets/images/food-gogi-guksu.jpg',
    imgs: const [
      'assets/images/food-gogi-guksu.jpg',
      'assets/images/food-olle-market.jpg',
    ],
    thumb: 'assets/images/thumb/food-gogi-guksu.jpg',
    tint: catOf[CourseCat.food]!.color,
    glyph: 'food',
    cta: '맛집 기행 테마 열기',
    meta: '메뉴별 맛집 · 먹방 코스 · 오일장',
    to: const ThemeToView(ThemeView.food),
  ),
  JejuTheme(
    key: 'leisure',
    kicker: '레저·스포츠',
    tab: '레저',
    icon: catOf[CourseCat.leisure]!.icon,
    title: '파도를 타고,\n제주를 달리다',
    sub: '카트·승마·레일바이크·서핑·카약 — 직접 즐기는 제주를 코스에 담아요.',
    img: 'assets/images/olle-16.jpg',
    thumb: 'assets/images/olle-16.jpg',
    tint: catOf[CourseCat.leisure]!.color,
    cta: '레저·스포츠 장소 보기',
    to: const ThemeToCat(CourseCat.leisure),
  ),
  JejuTheme(
    key: 'herit',
    kicker: '문화·역사',
    tab: '문화',
    icon: catOf[CourseCat.herit]!.icon,
    title: '돌담길과 민속마을,\n제주의 이야기',
    sub: '민속마을·제주목 관아·해녀박물관 — 제주의 역사와 생활문화를 만나요.',
    img: 'assets/images/olle-20.jpg',
    imgs: const [
      'assets/images/olle-20.jpg',
      '${_commons}Seongeup_Historic_Village.jpg?width=960',
      '${_commons}Gwandeokjeong_Pavilion_2.JPG?width=960',
    ],
    thumb: 'assets/images/thumb/olle-20.jpg',
    pos: const Alignment(-0.5, 0),
    cta: '문화 테마 장소 보기',
    to: const ThemeToCat(CourseCat.herit),
  ),
  const JejuTheme(
    key: 'drama',
    kicker: '테마 · 제주 드라마 배경',
    tab: '드라마 배경',
    icon: '🎬',
    title: '폭싹 속았수다,\n우리들의 블루스 속 제주',
    sub: '두 드라마의 촬영지 11곳과 테마 동선 74곳 — 장면을 따라 코스를 짜 보세요.',
    img: '${_commons}Seongsan%20Ilchulbong%2001.jpg?width=960',
    imgs: [
      '${_commons}Seongsan%20Ilchulbong%2001.jpg?width=960',
      '$_commons%EA%B9%80%EB%85%95%EC%84%B1%EC%84%B8%EA%B8%B0%ED%95%B4%EB%B3%80.JPG?width=960',
      '${_commons}Hyeopjae.jpg?width=960',
    ],
    cta: '드라마 배경 테마 열기',
    meta: '촬영지 · 장면 따라 걷기',
    to: ThemeToBadge(CourseBadge.drama),
  ),
  const JejuTheme(
    key: 'hike',
    kicker: '테마 · 등반·챌린지',
    tab: '한라산',
    icon: '🏔️',
    title: '바다 0m에서\n백록담 1,947m까지',
    sub: '날씨에 맞춘 완봉 일정과 0 to 1947 챌린지 — 등산도 제주 여행의 한 테마예요.',
    img: 'assets/images/hallasan-green.jpg',
    imgs: [
      'assets/images/hallasan-green.jpg',
      'assets/images/baengnokdam.jpg',
    ],
    thumb: 'assets/images/thumb/hallasan-green.jpg',
    cta: '한라산 테마 열기',
    meta: '등반·챌린지 · 플래너 · 기상',
    to: ThemeToView(ThemeView.hike),
  ),
  JejuTheme(
    key: 'bike',
    kicker: '테마 · 자전거',
    tab: '자전거',
    icon: '🚴',
    title: '바다를 끼고 한 바퀴,\n제주환상자전거길 234km',
    sub: '인증센터 10곳 스탬프, 구간별 거리·오르막, 화장실·급수대·대여소까지 — 라이더를 위한 제주 일주.',
    img: 'assets/images/olle-16.jpg',
    imgs: const [
      'assets/images/olle-16.jpg',
      '${_commons}Seongsan%20Ilchulbong%20from%20the%20road.jpg?width=960',
      'assets/images/olle-20.jpg',
    ],
    thumb: 'assets/images/thumb/olle-16-road.jpg',
    pos: const Alignment(0, 0.4),
    tint: catOf[CourseCat.sea]!.ink,
    glyph: 'bike',
    cta: '자전거길 열기',
    meta: '10구간 · 인증센터 10곳',
    to: const ThemeToView(ThemeView.bike),
  ),
];

/// 포스터가 이미 맡은 장소 분류 — 「분류로 찾기」는 나머지 분류만 보인다.
final Set<CourseCat> themeCats = {
  for (final th in jejuThemes)
    if (th.to case ThemeToCat(:final cat)) cat,
};

/// openTheme — categories/labels open the course builder map; 맛집 기행 ·
/// 한라산 · 자전거길 open their theme screens (‹ returns to [from]).
void openTheme(JejuTheme th, AppIntents intents, BackTarget from) {
  switch (th.to) {
    case ThemeToCat(:final cat):
      intents.openPlaces(cat: cat);
    case ThemeToBadge(:final badge):
      intents.openPlaces(allCats: true, badge: badge);
    case ThemeToView(view: ThemeView.food):
      intents.openFood(from);
    case ThemeToView(view: ThemeView.bike):
      intents.openBike(from);
    case ThemeToView(view: ThemeView.hike):
      intents.goHike();
  }
}

/// Home hero slides.
List<HeroSlide> heroSlides(AppIntents intents) => [
  for (final th in jejuThemes)
    HeroSlide(
      key: th.key,
      kicker: th.kicker,
      title: th.title,
      sub: th.sub,
      tab: th.tab,
      icon: th.icon,
      image: th.img,
      images: th.imgs,
      tint: th.tint,
      cta: th.cta,
      onPressed: () => openTheme(th, intents, BackTarget.home),
    ),
];
