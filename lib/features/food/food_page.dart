/// 🍜 맛집 기행 (client/features/food/FoodTourPage.tsx) — 먹거리 · 코스 · 오일장 ·
/// 여행 정보 tabs over /api/course/places food·cafe, plus 취향 상담.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../core/kst.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/categories.dart';
import '../../models/course_place.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/app_screen.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/pressable.dart';
import '../../ui/selection.dart';
import '../../ui/toast.dart';
import '../home/exchange/exchange_parts.dart';
import '../home/home_parts.dart';
import '../home/places_view.dart';
import 'food_logic.dart';
import 'taste/taste_chat.dart';
import 'taste/taste_logic.dart';

enum FoodTab { places, course, market, info }

const _tabs = <(FoodTab, String, String)>[
  (FoodTab.places, '먹거리', 'food'),
  (FoodTab.course, '코스', 'route'),
  (FoodTab.market, '오일장', 'calendar'),
  (FoodTab.info, '여행 정보', 'info'),
];

/// 이 화면에서 여는 취향 상담 — 맛집 · 카페.
const chatThemes = [TasteTheme.restaurant, TasteTheme.cafe];

const _info = [
  ('제주 대표 메뉴', '흑돼지 근고기·돔베고기, 고기국수, 몸국·고사리육개장, 갈치조림·고등어쌈밥, 성게·보말 요리, 오메기떡.'),
  (
    '줄 서는 집 팁',
    '인기 식당은 원격 줄서기를 받거나 일찍 마감하는 곳이 많아요. 브레이크 타임과 라스트오더는 장소 정보에서 확인하세요.',
  ),
  ('오일장 이용', '오일장은 대개 아침 일찍 열어 오후에 파해요. 장날 아침엔 주차가 어려우니 대중교통이나 이른 시간을 권해요.'),
  (
    '데이터 출처',
    '맛집 목록은 제주관광빅데이터플랫폼 인기 장소(차량 도착 집계)와 카카오맵 영업시간을 바탕으로 해요. 메뉴 분류는 가게 이름으로 나눈 참고값이에요.',
  ),
];

class FoodTourPage extends ConsumerStatefulWidget {
  const FoodTourPage({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  ConsumerState<FoodTourPage> createState() => _FoodTourPageState();
}

class _FoodTourPageState extends ConsumerState<FoodTourPage> {
  FoodTab _tab = FoodTab.places;
  FoodMenu _menu = FoodMenu.all;
  String _zone = 'all';
  bool _moreZones = false;
  final _q = TextEditingController();
  bool _onlyOpen = false;
  String _sort = 'pop';
  int _more = 20;
  int _ci = 0;
  TasteTheme _chatTheme = TasteTheme.restaurant;
  final _scroll = ScrollController();
  final _bannerKey = GlobalKey();
  bool _bannerShown = true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_checkBanner);
  }

  @override
  void dispose() {
    _q.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// 상담 띠가 화면에 절반 이상 보이는 동안은 떠 있는 버튼을 숨긴다.
  void _checkBanner() {
    var shown = false;
    final box = _bannerKey.currentContext?.findRenderObject() as RenderBox?;
    if (_tab == FoodTab.places && box != null && box.attached) {
      final top = box.localToGlobal(Offset.zero).dy;
      final h = box.size.height;
      final screenH = MediaQuery.sizeOf(context).height;
      final visible = (top + h).clamp(0, screenH) - top.clamp(0, screenH);
      shown = visible >= h * .5;
    }
    if (shown != _bannerShown) setState(() => _bannerShown = shown);
  }

  void _toggle(CoursePlace p) {
    final on = ref.read(courseDraftProvider).toggle(p.id);
    final name = context.t(p.name);
    OreumToast.show(
      context,
      on
          ? context.t('코스에 담았어요: {name}', {'name': name})
          : context.t('코스에서 뺐어요: {name}', {'name': name}),
      visibleFor: const Duration(milliseconds: 2500),
    );
  }

  void _openSheet(String id) => ref
      .read(appIntentsProvider)
      .openPlaceSheet(
        context,
        id,
        PlaceSheetContext(
          source: 'food',
          date: ref.read(kstClockProvider).today,
          tripDays: const [],
        ),
      );

  void _openChat(Map<String, CoursePlace> byId, [TasteTheme? theme]) {
    if (theme != null) setState(() => _chatTheme = theme);
    final draft = ref.read(courseDraftProvider);
    showTasteChat(
      context,
      theme: theme ?? _chatTheme,
      themes: chatThemes,
      onTheme: (th) => setState(() => _chatTheme = th),
      place: TastePlaceActions(
        has: byId.containsKey,
        inCourse: (id) => draft.has(id),
        onOpen: _openSheet,
        onToggle: (id) {
          final p = byId[id];
          if (p != null) _toggle(p);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(kstClockProvider).value;
    final draft = ref.watch(courseDraftProvider).draft;
    return PlacesBuilder(
      builder: (context, res) {
        final foods = [
          for (final p in res.places)
            if (p.cat == CourseCat.food || p.cat == CourseCat.cafe) p,
        ];
        final byId = res.byId;
        final byName = <String, CoursePlace>{};
        for (final p in foods) {
          byName[p.name] = p;
        }
        final openMap = {for (final p in foods) p.id: openNow(p, now)};
        final courses = buildFoodCourses(byName);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _checkBanner();
        });
        return Stack(
          children: [
            NotificationListener<ScrollMetricsNotification>(
              onNotification: (_) {
                _checkBanner();
                return false;
              },
              child: AppScreen(
                controller: _scroll,
                children: [
                  AppTopBar(
                    title: context.t('제주 맛집 기행'),
                    backLabel: context.t('뒤로'),
                    onBack: widget.onBack,
                  ),
                  AppSummary(
                    '${context.t('제주')} · ${context.t('맛집 {n}곳', {'n': res.data == null ? '…' : res.byCat['food'] ?? 0})}'
                    ' · ${context.t('카페 {n}곳', {'n': res.data == null ? '…' : res.byCat['cafe'] ?? 0})}'
                    ' · ${context.t('기행 코스 {n}개', {'n': courses.isEmpty ? foodCourses.length : courses.length})}',
                  ),
                  AppTabBar<FoodTab>(
                    label: context.t('맛집 기행 메뉴'),
                    value: _tab,
                    onChanged: (v) {
                      setState(() => _tab = v);
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => _checkBanner(),
                      );
                    },
                    tabs: [
                      for (final (key, label, icon) in _tabs)
                        AppTab(key: key, label: context.t(label), icon: icon),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      context.screen.sm ? 20 : 16,
                      20,
                      context.screen.sm ? 20 : 16,
                      0,
                    ),
                    child: switch (_tab) {
                      FoodTab.places => _places(
                        context,
                        res,
                        foods,
                        openMap,
                        now,
                        draft.placeIds,
                        byId,
                      ),
                      FoodTab.course => _course(
                        context,
                        res,
                        courses,
                        openMap,
                        draft.placeIds,
                      ),
                      FoodTab.market => _market(
                        context,
                        byName,
                        openMap,
                        now,
                        draft.placeIds,
                      ),
                      FoodTab.info => _infoTab(context),
                    },
                  ),
                ],
              ),
            ),
            if (!_bannerShown || _tab != FoodTab.places)
              Positioned(
                right: context.screen.lg ? 32 : 16,
                bottom: context.screen.lg ? 32 : 16,
                child: TasteChatFab(onPressed: () => _openChat(byId)),
              ),
          ],
        );
      },
    );
  }

  Widget _row(
    BuildContext context,
    CoursePlace p,
    int n,
    Map<String, bool?> openMap,
    List<String> inCourse, {
    List<Widget> extra = const [],
  }) {
    final k = context.tokens;
    final t = context.t;
    final open = openMap[p.id];
    final on = inCourse.contains(p.id);
    final name = t(p.name);
    final firstBadge = p.badges.where((b) => b != CourseBadge.bfj).take(1);
    final pills = <Widget>[
      ...extra,
      if (open == true) OreumBadge(t('영업 중'), tone: BadgeTone.green),
      for (final b in firstBadge) OreumTag(t(badgeLabel[b]!)),
      if (p.cat == CourseCat.food &&
          menuOfPlace(p) != FoodMenu.market &&
          (p.pop ?? 0) > 8000)
        OreumTag(t('줄 서는 집')),
    ];
    final sub =
        '${menuIcon(p)} ${t(kindLabel(p))}'
        '${p.stay > 0 ? ' · ${t('체류')} ${durLabel(p.stay, context.appLocale)}' : ''}'
        ' · ${t(zoneNames[p.zone] ?? p.zone)}';
    return Row(
      key: ValueKey('food-row-${p.id}'),
      children: [
        Expanded(
          child: Pressable(
            onTap: () => _openSheet(p.id),
            focusInset: true,
            semanticLabel: name,
            builder: (_, s) => Container(
              color: s.pressed ? k.fill : (s.hovered ? k.fillWeak : null),
              padding: EdgeInsets.fromLTRB(
                context.screen.sm ? 16 : 12,
                12,
                8,
                12,
              ),
              child: Row(
                children: [
                  Rank(n),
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
                        Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OreumType.caption.copyWith(color: k.fgSubtle),
                        ),
                        if (pills.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              children: pills,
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
          label: '$name ${on ? t('코스에서 빼기') : t('코스에 담기')}',
          onPressed: () => _toggle(p),
        ),
      ],
    );
  }

  Widget _status(String text, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: OreumType.label.copyWith(color: color),
    ),
  );

  Widget _places(
    BuildContext context,
    PlacesView res,
    List<CoursePlace> foods,
    Map<String, bool?> openMap,
    KstNow now,
    List<String> inCourse,
    Map<String, CoursePlace> byId,
  ) {
    final k = context.tokens;
    final t = context.t;
    final locale = context.appLocale;
    final word = _q.text.trim().toLowerCase();
    final base = [
      for (final p in foods)
        if ((_zone == 'all' || p.zone == _zone) &&
            (!_onlyOpen || openMap[p.id] == true) &&
            (word.isEmpty ||
                p.name.toLowerCase().contains(word) ||
                t(p.name).toLowerCase().contains(word)))
          p,
    ];
    final counts = <FoodMenu, int>{FoodMenu.all: base.length};
    for (final p in base) {
      final m = menuOfPlace(p);
      if (m != FoodMenu.all) counts[m] = (counts[m] ?? 0) + 1;
    }
    final list = [
      for (final p in base)
        if (_menu == FoodMenu.all || menuOfPlace(p) == _menu) p,
    ];
    final indexed = {for (var i = 0; i < list.length; i++) list[i].id: i};
    list.sort(
      _sort == 'pop'
          ? (a, b) {
              final c = (b.pop ?? 0).compareTo(a.pop ?? 0);
              return c != 0 ? c : indexed[a.id]!.compareTo(indexed[b.id]!);
            }
          : (a, b) => nameCompare(t(a.name), t(b.name), locale),
    );
    final zoneKeys = zoneNames.keys.toList();
    final shownZones = _moreZones
        ? zoneKeys
        : {...zoneKeys.take(3), if (_zone != 'all') _zone}.toList();
    final sm = context.screen.sm;
    final menuChips = [
      for (final m in foodMenus)
        OreumChip(
          key: ValueKey('menu-${m.key.name}'),
          label: t(m.label),
          leading: m.icon.isEmpty ? null : Text(m.icon),
          active: _menu == m.key,
          count: res.data != null && m.key != FoodMenu.all
              ? '${counts[m.key] ?? 0}'
              : null,
          onPressed: () => setState(() {
            _menu = m.key;
            _more = 20;
          }),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TasteChatBanner(
          key: _bannerKey,
          themes: chatThemes,
          onOpen: (th) => _openChat(byId, th),
        ),
        const SizedBox(height: 24),
        Text(
          '${t('메뉴')} · ${t('{n}개 장소', {'n': list.length})}',
          style: OreumType.label.weight(FontWeight.w700).copyWith(color: k.fg),
        ),
        const SizedBox(height: 12),
        if (sm)
          Wrap(spacing: 8, runSpacing: 8, children: menuChips)
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < menuChips.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  menuChips[i],
                ],
              ],
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OreumChip(
              label: t('전체 권역'),
              active: _zone == 'all',
              onPressed: () => setState(() => _zone = 'all'),
            ),
            for (final z in shownZones)
              OreumChip(
                label: t(zoneNames[z]!),
                active: _zone == z,
                onPressed: () => setState(() {
                  _zone = z;
                  _more = 20;
                }),
              ),
            Pressable(
              onTap: () => setState(() => _moreZones = !_moreZones),
              borderRadius: BorderRadius.circular(8),
              builder: (_, s) => Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _moreZones ? t('접기') : t('더보기'),
                      style: OreumType.label
                          .weight(FontWeight.w500)
                          .copyWith(color: s.hovered ? k.fg : k.fgMuted),
                    ),
                    const SizedBox(width: 4),
                    Transform.rotate(
                      angle: _moreZones ? 3.14159 : 0,
                      child: OreumIcon(
                        'chevron-down',
                        size: 16,
                        color: k.fgMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 32),
        Section(
          title: '${t('맛집 목록')} · ${list.length}',
          action: OreumTextButton(
            onPressed: () => ref
                .read(appIntentsProvider)
                .openPlaces(
                  cat: _menu == FoodMenu.cafe ? CourseCat.cafe : CourseCat.food,
                ),
            label: t('지도로 보기'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SearchField(
                controller: _q,
                hint: t('가게 이름으로 찾기'),
                semanticLabel: t('가게 이름으로 찾기'),
                onChanged: (_) => setState(() => _more = 20),
              ),
              const SizedBox(height: 12),
              Segmented<String>(
                label: null,
                value: _sort,
                options: [
                  SelectOption('pop', t('인기순')),
                  SelectOption('name', t('이름순')),
                ],
                onChanged: (v) => setState(() => _sort = v),
              ),
              const SizedBox(height: 12),
              Pressable(
                key: const ValueKey('only-open'),
                onTap: () => setState(() => _onlyOpen = !_onlyOpen),
                toggled: _onlyOpen,
                builder: (_, _) => ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: Checkbox(
                          value: _onlyOpen,
                          onChanged: (v) =>
                              setState(() => _onlyOpen = v ?? false),
                          activeColor: k.primary,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: '${t('지금 영업 중인 곳만')} '),
                              TextSpan(
                                text: '(${Kst.hhmm(now.min)})',
                                style: TextStyle(color: k.fgSubtle),
                              ),
                            ],
                          ),
                          style: OreumType.label.copyWith(color: k.fgMuted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (res.loading && res.data == null)
                _status(t('장소를 불러오는 중…'), k.fgSubtle),
              if (res.error != null)
                _status(
                  '${t('장소 목록을 불러오지 못했습니다')}: ${t(res.error!)}',
                  k.danger,
                ),
              if (res.data != null && res.error == null && list.isEmpty)
                _status(t('조건에 맞는 곳이 없어요. 권역이나 메뉴를 바꿔 보세요.'), k.fgSubtle),
              if (list.isNotEmpty) ...[
                const SizedBox(height: 8),
                ListCard(
                  children: [
                    for (var i = 0; i < list.length && i < _more; i++)
                      _row(context, list[i], i + 1, openMap, inCourse),
                  ],
                ),
              ],
              if (list.length > _more)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: OreumButton(
                    variant: ButtonVariant.secondary,
                    size: ButtonSize.lg,
                    block: true,
                    onPressed: () => setState(() => _more += 20),
                    child: Text(t('더 보기(남은 {n}곳)', {'n': list.length - _more})),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _course(
    BuildContext context,
    PlacesView res,
    List<BuiltFoodCourse> courses,
    Map<String, bool?> openMap,
    List<String> inCourse,
  ) {
    final k = context.tokens;
    final t = context.t;
    final ci = courses.isEmpty ? 0 : _ci.clamp(0, courses.length - 1);
    final course = courses.isEmpty ? null : courses[ci];
    final intents = ref.read(appIntentsProvider);
    Widget dl(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t(label),
            style: OreumType.caption
                .weight(FontWeight.w600)
                .copyWith(color: k.fg),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: OreumType.caption.copyWith(color: k.fgMuted),
            ),
          ),
        ],
      ),
    );
    return Section(
      title: t('맛집 기행 코스'),
      meta: t('{n}개 코스', {'n': courses.length}),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < courses.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  OreumChip(
                    label: t(courses[i].def.kind.split(' · ').first),
                    active: i == ci,
                    onPressed: () => setState(() => _ci = i),
                  ),
                ],
              ],
            ),
          ),
          if (res.loading && res.data == null)
            _status(t('장소를 불러오는 중…'), k.fgSubtle),
          if (course != null) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OreumIconButton(
                  icon: 'chevron-left',
                  label: t('이전'),
                  onPressed: ci == 0
                      ? null
                      : () => setState(() => _ci = ci - 1),
                ),
                Text(
                  '${ci + 1} / ${courses.length}',
                  style: OreumType.label.copyWith(color: k.fgMuted),
                ),
                OreumIconButton(
                  icon: 'chevron-right',
                  label: t('다음'),
                  onPressed: ci >= courses.length - 1
                      ? null
                      : () => setState(() => _ci = ci + 1),
                ),
              ],
            ),
            Container(
              padding: EdgeInsets.all(context.screen.sm ? 20 : 16),
              decoration: BoxDecoration(
                color: k.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: k.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Kicker(t(course.def.kind)),
                  const SizedBox(height: 4),
                  Text(
                    t(course.def.title),
                    style: OreumType.bodyLg
                        .weight(FontWeight.w700)
                        .copyWith(color: k.fg),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    course.stops.map((p) => t(p.name)).join(' → '),
                    style: OreumType.label.copyWith(
                      color: k.fgMuted,
                      height: 1.625,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final g in course.def.tags) OreumTag(t(g))],
                  ),
                  const SizedBox(height: 8),
                  dl(
                    '권역',
                    {
                      for (final p in course.stops)
                        t(zoneNames[p.zone] ?? p.zone),
                    }.join(' · '),
                  ),
                  dl('추천 시간', course.def.when),
                  dl('소개', t(course.def.desc)),
                  const SizedBox(height: 16),
                  OreumButton.icon(
                    key: const ValueKey('food-course-load'),
                    size: ButtonSize.lg,
                    block: true,
                    icon: 'plus',
                    onPressed: () => intents.loadCourse([
                      for (final p in course.stops) p.id,
                    ]),
                    child: Text(t('코스빌더에 넣기')),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t('{n}곳을 동선 순서로 코스 빌더에 담아요', {'n': course.stops.length}),
                    style: OreumType.caption.copyWith(color: k.fgSubtle),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Text(
              '${t('코스 속 장소')} · ${course.stops.length}',
              style: OreumType.body
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
            const SizedBox(height: 12),
            ListCard(
              children: [
                for (var i = 0; i < course.stops.length; i++)
                  _row(context, course.stops[i], i + 1, openMap, inCourse),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _market(
    BuildContext context,
    Map<String, CoursePlace> byName,
    Map<String, bool?> openMap,
    KstNow now,
    List<String> inCourse,
  ) {
    final k = context.tokens;
    final t = context.t;
    final today = now.date;
    final markets =
        [
          for (var i = 0; i < fiveDay.length; i++)
            (
              i: i,
              name: fiveDay[i].name,
              days: fiveDay[i].days,
              place: byName[fiveDay[i].name],
              inDays: nextMarketDay(fiveDay[i].days, today, fiveDay[i].name),
            ),
        ]..sort((a, b) {
          final c = a.inDays.compareTo(b.inDays);
          return c != 0 ? c : a.i.compareTo(b.i);
        });
    final todayCount = markets.where((m) => m.inDays == 0).length;
    List<Widget> pills(
      ({int i, String name, List<int> days, CoursePlace? place, int inDays}) m,
    ) {
      final notice = marketNotice(m.name);
      return [
        if (m.inDays == 0)
          OreumBadge(t('오늘 장날'), tone: BadgeTone.blue)
        else
          WrapTag(t('{n}일 뒤', {'n': m.inDays})),
        WrapTag(t('이번 달 {d}일', {'d': marketDates(m.days, today, m.name)})),
        if (notice != null)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              Text(
                t(notice.text),
                style: OreumType.micro.copyWith(color: k.fgSubtle),
              ),
              ExternalLink(url: notice.url, label: t('운영 안내')),
            ],
          ),
      ];
    }

    return Section(
      title: '${t('제주 오일장')} · ${markets.length}',
      desc:
          '${todayCount > 0 ? t('오늘 {n}곳에 장이 서요.', {'n': todayCount}) : t('오늘 서는 장은 없어요.')} '
          '${t('날짜 끝자리로 열리며 시장 사정·명절에 따라 바뀔 수 있어요.')}',
      child: ListCard(
        children: [
          for (var i = 0; i < markets.length; i++)
            if (markets[i].place case final p?)
              _row(
                context,
                p,
                i + 1,
                openMap,
                inCourse,
                extra: pills(markets[i]),
              )
            else
              Padding(
                key: ValueKey('market-${markets[i].name}'),
                padding: EdgeInsets.fromLTRB(
                  context.screen.sm ? 16 : 12,
                  12,
                  8,
                  12,
                ),
                child: Row(
                  children: [
                    Rank(i + 1),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t(markets[i].name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: OreumType.body
                                .weight(FontWeight.w600)
                                .copyWith(color: k.fg),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: pills(markets[i]),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _infoTab(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    return Section(
      title: t('맛집 기행 여행 정보'),
      child: ListCard(
        children: [
          for (final (title, body) in _info)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t(title),
                    style: OreumType.body
                        .weight(FontWeight.w700)
                        .copyWith(color: k.fg),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t(body),
                    style: OreumType.label.copyWith(color: k.fgMuted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
