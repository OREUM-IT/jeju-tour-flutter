/// 🏠 홈 (client/features/home/HomePage.tsx) — 테마 슬라이드 · 코스 만들기 ·
/// 테마로 찾기 · 제주 여행정보 · 지금 인기 관광지 · 추천 코스 · 담은 장소 띠.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/categories.dart';
import '../../models/course_place.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/hero_slider.dart';
import '../../ui/icons/cat_icons.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/page_scroll.dart';
import '../../ui/pressable.dart';
import '../../ui/selection.dart';
import '../../ui/toast.dart';
import '../questionnaire/entry.dart';
import '../theme/themes.dart';
import 'home_logic.dart';
import 'home_parts.dart';
import 'places_view.dart';
import 'run_env.dart';

/// 홈의 여행정보 — 사진 왼쪽, 이름, 화살표.
const homeInfo = <(TravelInfoKind, String, String)>[
  (TravelInfoKind.weather, '제주 날씨', 'assets/images/thumb/home-weather.jpg'),
  (TravelInfoKind.exchange, '환율·환전소', 'assets/images/thumb/home-exchange.jpg'),
  (TravelInfoKind.duty, '제주 면세점', 'assets/images/thumb/home-duty-free.jpg'),
  (TravelInfoKind.tour, '제주 시티투어', 'assets/images/thumb/home-city-tour.jpg'),
];

/// Toast of a 담기 / 빼기 (HomePage toggle).
String toggleMessage(BuildContext context, CoursePlace p, bool on) {
  final name = context.t(p.name);
  if (!on) return context.t('코스에서 뺐어요: {name}', {'name': name});
  return p.cat == CourseCat.stay
      ? context.t('숙소로 지정했어요: {name}', {'name': name})
      : context.t('코스에 담았어요: {name}', {'name': name});
}

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  String _zone = 'all';

  void _toggle(CoursePlace p) {
    final store = ref.read(courseDraftProvider);
    final on = store.toggle(p.id);
    OreumToast.show(
      context,
      toggleMessage(context, p, on),
      aboveBasket: store.draft.placeIds.isNotEmpty,
      visibleFor: const Duration(seconds: 3),
    );
  }

  @override
  Widget build(BuildContext context) {
    final intents = ref.read(appIntentsProvider);
    final draft = ref.watch(courseDraftProvider).draft;
    final screen = context.screen;
    final g = screen.gutter;
    final basket = draft.placeIds.length;
    return Stack(
      children: [
        PlacesBuilder(
          builder: (context, res) {
            Widget pad(Widget w) => Padding(
              padding: EdgeInsets.symmetric(horizontal: g),
              child: w,
            );
            final gap = SizedBox(height: screen.lg ? 56 : 40);
            return PageScroll(
              gutters: false,
              padding: EdgeInsets.only(
                top: screen.md ? 24 : 0,
                bottom: 64 + (basket > 0 ? 80 : 0),
              ),
              children: [
                pad0(
                  screen.md,
                  g,
                  // Endless auto-advance would never let widget tests settle.
                  TickerMode(
                    enabled: !isFlutterTestRun,
                    child: HeroSlider(slides: heroSlides(intents)),
                  ),
                ),
                SizedBox(height: screen.md ? 40 : 32),
                pad(_courseCta(context)),
                gap,
                pad(_themes(context, res, intents)),
                gap,
                pad(_info(context, intents)),
                gap,
                pad(_popular(context, res, intents, draft.placeIds)),
                gap,
                pad(_courses(context, res, intents)),
              ],
            );
          },
        ),
        if (basket > 0)
          Positioned(
            left: 12,
            right: 12,
            bottom: screen.xl ? 20 : 12,
            child: BasketBar(
              count: basket,
              onPressed: () => intents.openCourse(CourseTab.basket),
            ),
          ),
      ],
    );
  }

  /// The hero is full-bleed below 768 and inside the gutters from 768.
  static Widget pad0(bool md, double g, Widget w) => md
      ? Padding(
          padding: EdgeInsets.symmetric(horizontal: g),
          child: w,
        )
      : w;

  Widget _courseCta(BuildContext context) {
    final intents = ref.read(appIntentsProvider);
    return Section(
      title: context.t('제주 여행 코스 만들기'),
      child: SimpleGrid(
        columns: context.screen.md ? 2 : 1,
        children: [
          CtaBanner(
            title: context.t('코스 빌더 열기'),
            sub: context.t(
              '일정 정보 입력 → 장소 담기 → 일정 생성. 가고 싶은 곳으로 나만의 제주 여행을 만들어요.',
            ),
            onPressed: () => intents.go(AppView.course),
          ),
          SoftBanner(
            title: context.t('맞춤 여행 설문'),
            sub: context.t('일정과 여행 조건, 관심 테마를 고르고 내 여행을 준비해요.'),
            onPressed: () => openThemeQuiz(context),
          ),
        ],
      ),
    );
  }

  Widget _themes(BuildContext context, PlacesView res, AppIntents intents) {
    final k = context.tokens;
    String count(int? n) => context.t('{n}곳', {'n': n ?? '…'});
    final md = context.screen.md;
    Widget circle(String icon, {bool strong = false}) => HomeCircle(
      background: strong ? k.surface : k.fill,
      child: OreumIcon(icon, size: 18, color: strong ? k.primary : k.fgMuted),
    );
    final tiles = <Widget>[
      for (final c in cats)
        ThemeTile(
          onPressed: () => intents.openPlaces(cat: c.key),
          label: context.t(c.label),
          sub: count(res.data == null ? null : res.byCat[c.key.name] ?? 0),
          icon: HomeCircle(child: CatGlyph(c.key, size: 18)),
        ),
      ThemeTile(
        onPressed: () =>
            intents.openPlaces(allCats: true, badge: CourseBadge.drama),
        label: context.t('드라마 배경'),
        sub: context.t('촬영지 · 장면 따라 걷기'),
        icon: circle('camera'),
      ),
      ThemeTile(
        onPressed: () => intents.openFood(BackTarget.home),
        label: context.t('맛집 기행'),
        sub: context.t('메뉴별 맛집 · 먹방 코스 · 오일장'),
        icon: circle('food'),
      ),
      ThemeTile(
        onPressed: () => intents.openBike(BackTarget.home),
        label: context.t('제주환상자전거길'),
        sub: context.t('10구간 · 인증센터 10곳'),
        icon: circle('bike'),
      ),
      ThemeTile(
        strong: true,
        onPressed: () => intents.goHike(),
        label: context.t('한라산 등산'),
        sub: context.t('플래너 · 챌린지 · 기상'),
        icon: circle('mountain', strong: true),
      ),
    ];
    return Section(
      title: context.t('테마로 찾기'),
      meta: count(res.count),
      desc: context.t('테마를 누르면 그 장소들이 지도와 목록으로 열려요'),
      action: OreumTextButton(
        onPressed: () => intents.openPlaces(allCats: true),
        label: context.t('전체 보기'),
      ),
      child: SimpleGrid(
        columns: md ? 4 : 2,
        gap: md ? 12 : 10,
        spans: [
          for (var i = 0; i < tiles.length; i++) i >= tiles.length - 2 ? 2 : 1,
        ],
        children: tiles,
      ),
    );
  }

  Widget _info(BuildContext context, AppIntents intents) {
    final sm = context.screen.sm;
    final cards = <Widget>[
      for (final (kind, label, image) in homeInfo)
        InfoCard(
          image: image,
          label: context.t(label),
          onPressed: () => intents.openTravelInfo(kind),
        ),
      InfoCard(
        image: 'assets/images/thumb/home-challenge.jpg',
        label: context.t('0 to 1947 챌린지'),
        sub: context.t('한라산 테마 · 단계별 인증과 배지'),
        onPressed: () => intents.goCertify(),
      ),
    ];
    return Section(
      title: context.t('제주 여행정보'),
      child: SimpleGrid(
        columns: sm ? 2 : 1,
        spans: const [1, 1, 1, 1, 2],
        children: cards,
      ),
    );
  }

  Widget _popular(
    BuildContext context,
    PlacesView res,
    AppIntents intents,
    List<String> inCourse,
  ) {
    final k = context.tokens;
    final md = context.screen.md;
    final popular = popularPlaces(res.places, _zone);
    final counts = popularZoneCounts(res.places);
    final chips = [
      for (final (key, label) in [
        ('all', context.t('전체')),
        for (final e in zoneNames.entries) (e.key, context.t(e.value)),
      ])
        OreumChip(
          label: label,
          active: _zone == key,
          onPressed: () => setState(() => _zone = key),
          count: counts['all']! > 0 ? '${counts[key] ?? 0}' : null,
        ),
    ];
    final rows = popular.isEmpty ? 1 : (popular.length / 2).ceil();
    Widget item(int i) {
      final p = popular[i];
      final on = inCourse.contains(p.id);
      return _PopularRow(
        rank: i + 1,
        place: p,
        on: on,
        onOpen: () => intents.openPlaceSheet(
          context,
          p.id,
          PlaceSheetContext(
            source: 'home',
            date: ref.read(kstClockProvider).today,
          ),
        ),
        onToggle: () => _toggle(p),
      );
    }

    Widget list() {
      if (!md) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < popular.length; i++) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: k.line),
              item(i),
            ],
          ],
        );
      }
      Widget col(int from, int to) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = from; i < to; i++) ...[
            if (i > from) Divider(height: 1, thickness: 1, color: k.line),
            item(i),
          ],
        ],
      );
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: col(0, rows.clamp(0, popular.length))),
            VerticalDivider(width: 1, thickness: 1, color: k.line),
            Expanded(child: col(rows.clamp(0, popular.length), popular.length)),
          ],
        ),
      );
    }

    return Section(
      title: context.t('지금 인기 관광지'),
      desc: context.t('관광객 차량 도착 집계 순이에요. 「+」로 바로 코스에 담아요.'),
      // 'pop' (인기) has no CourseBadge yet — opens every category instead.
      action: OreumTextButton(
        onPressed: () => intents.openPlaces(allCats: true),
        label: context.t('인기 100곳 모두 보기'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (md)
            Wrap(spacing: 8, runSpacing: 8, children: chips)
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < chips.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    chips[i],
                  ],
                ],
              ),
            ),
          if (res.loading && res.data == null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                context.t('장소를 불러오는 중…'),
                style: OreumType.label.copyWith(color: k.fgSubtle),
              ),
            ),
          if (res.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                '${context.t('장소 목록을 불러오지 못했습니다')}: ${context.t(res.error!)}',
                style: OreumType.label.copyWith(color: k.danger),
              ),
            ),
          if (popular.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 12),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: k.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: k.line),
              ),
              child: list(),
            ),
        ],
      ),
    );
  }

  Widget _courses(BuildContext context, PlacesView res, AppIntents intents) {
    final k = context.tokens;
    final screen = context.screen;
    final courses = buildZoneCourses(res.places);
    final columns = screen.lg ? 3 : (screen.md ? 2 : 1);
    final hallaSpan = screen.lg
        ? const [3, 2, 1][courses.length % 3]
        : screen.md
        ? const [2, 1][courses.length % 2]
        : 1;
    final cards = <Widget>[
      for (final c in courses)
        _CourseCard(
          kicker: c.def.tags.map(context.t).join(' · '),
          meta: context.t('{n}곳', {'n': c.stops.length}),
          title: context.t(c.def.title),
          route: c.stops.map((p) => context.t(p.name)).join(' → '),
          zones: {for (final p in c.stops) p.zone}.toList(),
          onLoad: () => intents.loadCourse([for (final p in c.stops) p.id]),
        ),
      Container(
        padding: EdgeInsets.all(screen.sm ? 20 : 16),
        decoration: BoxDecoration(
          color: k.primaryWeak,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${context.t('한라산')} · ${context.t('등산')}'.toUpperCase(),
                    style: UiText.kicker(k).copyWith(color: k.primaryStrong),
                  ),
                ),
                OreumIcon('mountain', size: 20, color: k.primaryStrong),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              context.t('한라산 완봉 2박 3일'),
              style: OreumType.bodyLg
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
            const SizedBox(height: 8),
            Text(
              context.t('날씨를 보고 백록담 가는 날을 잡고, 하산 뒤 맛집·숙소까지 등반 플래너가 짜 줘요.'),
              style: OreumType.label.copyWith(color: k.fgMuted, height: 1.625),
            ),
            const SizedBox(height: 16),
            // flex flex-wrap gap-2 with two `grow` buttons: side by side
            // filling the line, stacked full width when they do not fit.
            GrowWrap(
              gap: 8,
              children: [
                OreumButton(
                  size: ButtonSize.lg,
                  onPressed: () => intents.goHike(HikeTab.plan),
                  child: Text(context.t('등반 플래너 열기')),
                ),
                OreumButton(
                  size: ButtonSize.lg,
                  variant: ButtonVariant.outline,
                  onPressed: () => intents.goHike(HikeTab.cert),
                  child: Text(context.t('0 to 1947 챌린지')),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
    return Section(
      title: context.t('추천 코스'),
      desc: context.t(
        '마음에 드는 코스를 담고, 「담은 장소」에서 일정을 생성하세요. 날짜와 이동 수단은 「일정 정보」에서 바꿀 수 있어요.',
      ),
      child: SimpleGrid(
        columns: columns,
        spans: [for (final _ in courses) 1, hallaSpan],
        children: cards,
      ),
    );
  }
}

class _PopularRow extends StatelessWidget {
  const _PopularRow({
    required this.rank,
    required this.place,
    required this.on,
    required this.onOpen,
    required this.onToggle,
  });
  final int rank;
  final CoursePlace place;
  final bool on;
  final VoidCallback onOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final p = place;
    final c = catOf[p.cat]!;
    final sm = context.screen.sm;
    final name = context.t(p.name);
    return Row(
      children: [
        Expanded(
          child: Pressable(
            onTap: onOpen,
            focusInset: true,
            semanticLabel: name,
            builder: (_, s) => Container(
              color: s.pressed
                  ? k.fill
                  : s.hovered
                  ? k.fillWeak
                  : Colors.transparent,
              padding: EdgeInsets.fromLTRB(sm ? 16 : 12, 12, 8, 12),
              child: Row(
                children: [
                  Rank(rank),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OreumType.body
                              .weight(FontWeight.w600)
                              .copyWith(color: k.fg),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CatGlyph(p.cat, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  context.t(c.label),
                                  style: OreumType.caption.copyWith(
                                    color: k.fgSubtle,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '·',
                              style: OreumType.caption.copyWith(
                                color: k.fgSubtle,
                              ),
                            ),
                            Text(
                              context.t(zoneNames[p.zone] ?? p.zone),
                              style: OreumType.caption.copyWith(
                                color: k.fgSubtle,
                              ),
                            ),
                          ],
                        ),
                        if (p.badges.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              children: [
                                for (final b in p.badges.take(2))
                                  OreumTag(context.t(badgeLabel[b]!)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AddSquare(
          on: on,
          label: '$name ${on ? context.t('코스에서 빼기') : context.t('코스에 담기')}',
          onPressed: onToggle,
        ),
      ],
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.kicker,
    required this.meta,
    required this.title,
    required this.route,
    required this.zones,
    required this.onLoad,
  });
  final String kicker, meta, title, route;
  final List<String> zones;
  final VoidCallback onLoad;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: EdgeInsets.all(context.screen.sm ? 20 : 16),
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Kicker(kicker)),
              const SizedBox(width: 8),
              Text(meta, style: UiText.meta(k)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: OreumType.bodyLg
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Text(
              route,
              style: OreumType.label.copyWith(color: k.fgMuted, height: 1.625),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final z in zones) OreumTag(context.t(zoneNames[z] ?? z)),
            ],
          ),
          const SizedBox(height: 16),
          OreumButton.icon(
            size: ButtonSize.lg,
            block: true,
            icon: 'plus',
            onPressed: onLoad,
            child: Text(context.t('코스빌더에 넣기')),
          ),
        ],
      ),
    );
  }
}

/// `flex flex-wrap gap-2` with `grow` children: on one line when their
/// natural widths fit, the spare width shared equally; otherwise each child
/// on its own full-width line. Supports intrinsic sizing (it sits inside the
/// course grid's IntrinsicHeight rows), which LayoutBuilder cannot.
class GrowWrap extends MultiChildRenderObjectWidget {
  const GrowWrap({super.key, this.gap = 8, required super.children});
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGrowWrap(gap);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderGrowWrap).gap = gap;
}

class _GrowWrapData extends ContainerBoxParentData<RenderBox> {}

class _RenderGrowWrap extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _GrowWrapData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _GrowWrapData> {
  _RenderGrowWrap(this._gap);

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _GrowWrapData) child.parentData = _GrowWrapData();
  }

  List<RenderBox> get _kids {
    final out = <RenderBox>[];
    var c = firstChild;
    while (c != null) {
      out.add(c);
      c = childAfter(c);
    }
    return out;
  }

  double _natural(RenderBox c) => c.getMaxIntrinsicWidth(double.infinity);

  /// Child widths when they share one line, or null when they wrap.
  List<double>? _oneLine(double maxWidth) {
    final kids = _kids;
    if (kids.isEmpty) return const [];
    final widths = [for (final c in kids) _natural(c)];
    final used =
        widths.fold<double>(0, (a, b) => a + b) + _gap * (kids.length - 1);
    if (used > maxWidth) return null;
    final extra = maxWidth.isFinite ? (maxWidth - used) / kids.length : 0.0;
    return [for (final w in widths) w + extra];
  }

  @override
  double computeMinIntrinsicWidth(double height) => _kids.fold<double>(
    0,
    (a, c) =>
        a > c.getMinIntrinsicWidth(height) ? a : c.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) {
    final kids = _kids;
    return kids.fold<double>(0, (a, c) => a + _natural(c)) +
        _gap * (kids.isEmpty ? 0 : kids.length - 1);
  }

  double _height(double width) {
    final kids = _kids;
    final line = _oneLine(width);
    if (line != null) {
      var h = 0.0;
      for (var i = 0; i < kids.length; i++) {
        final ch = kids[i].getMaxIntrinsicHeight(line[i]);
        if (ch > h) h = ch;
      }
      return h;
    }
    var h = 0.0;
    for (final c in kids) {
      h += c.getMaxIntrinsicHeight(width);
    }
    return h + _gap * (kids.length - 1);
  }

  @override
  double computeMinIntrinsicHeight(double width) => _height(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _height(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final w = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : computeMaxIntrinsicWidth(double.infinity);
    return constraints.constrain(Size(w, _height(w)));
  }

  @override
  void performLayout() {
    final kids = _kids;
    final width = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : computeMaxIntrinsicWidth(double.infinity);
    final line = _oneLine(width);
    var h = 0.0;
    if (line != null) {
      var x = 0.0;
      for (var i = 0; i < kids.length; i++) {
        kids[i].layout(
          BoxConstraints.tightFor(width: line[i]),
          parentUsesSize: true,
        );
        if (kids[i].size.height > h) h = kids[i].size.height;
      }
      for (var i = 0; i < kids.length; i++) {
        final c = kids[i];
        (c.parentData! as _GrowWrapData).offset = Offset(
          x,
          (h - c.size.height) / 2,
        );
        x += line[i] + _gap;
      }
    } else {
      for (var i = 0; i < kids.length; i++) {
        final c = kids[i];
        if (i > 0) h += _gap;
        c.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
        (c.parentData! as _GrowWrapData).offset = Offset(0, h);
        h += c.size.height;
      }
    }
    size = constraints.constrain(Size(width, h));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
