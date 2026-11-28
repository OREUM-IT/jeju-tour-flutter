/// 🧭 코스 빌더 (CoursePage.tsx) — 일정 정보 / 담은 장소 / 추천 / 지도.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../app/saved_plans.dart';
import '../../core/api/api_exception.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/categories.dart';
import '../../models/course_place.dart';
import '../../stores/catalogue_merge.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../ui/app_screen.dart';
import '../../ui/buttons.dart';
import '../../ui/fab_avoid.dart';
import '../../ui/feedback.dart';
import '../../ui/pressable.dart';
import '../../ui/toast.dart';
import '../explore/entry.dart' show buildExploreMapTab;
import '../questionnaire/entry.dart' show QuestionnaireSummaryEntry;
import 'assistant_view.dart';
import 'course_ctx.dart';
import 'course_tab.dart';
import 'engine/road_queue.dart';
import 'engine/schedule.dart';
import 'recommendations.dart';
import 'widgets.dart';

/// TABS — 일정 정보 · 담은 장소 · 추천 · 지도.
const courseTabs = [
  (key: CourseTab.course, label: '일정 정보', icon: 'calendar'),
  (key: CourseTab.basket, label: '담은 장소', icon: 'list'),
  (key: CourseTab.recommend, label: '추천', icon: 'sparkles'),
  (key: CourseTab.map, label: '지도', icon: 'map'),
];

/// let lastTab — the tab kept while the page is reopened without a request.
CourseTab _lastTab = CourseTab.course;

@visibleForTesting
void resetCourseLastTab() => _lastTab = CourseTab.course;

class MapPreset {
  const MapPreset({
    this.cat,
    this.allCats = true,
    this.badge,
    this.listBadge,
    required this.nonce,
  });
  final CourseCat? cat;
  final bool allCats;
  final CourseBadge? badge;
  final ListBadge? listBadge;
  final int nonce;
}

class CoursePage extends ConsumerStatefulWidget {
  const CoursePage({super.key, this.request, this.legLoader, this.session});
  final CourseRequest? request;

  /// Test hook: a private plan store over this session (otherwise the
  /// app's [savedPlansProvider], shared with 내 여행).
  final MemberSession? session;

  /// Test hook (defaults to GET /api/course/leg).
  final LegLoader? legLoader;

  @override
  ConsumerState<CoursePage> createState() => CoursePageState();
}

class CoursePageState extends ConsumerState<CoursePage> {
  late CourseTab _tab = widget.request?.tab ?? _lastTab;
  MapPreset? _mapPreset;
  late int _appliedNonce = widget.request?.nonce ?? 0;
  final _scroll = ScrollController();
  final _fabKey = GlobalKey<AssistantFabState>();
  final _registry = FabAvoidRegistry();
  late final RoadLegs _legs;
  late final SavedPlansStore _plans;
  late final bool _ownsPlans;
  String _roadKey = '';

  CourseTab get tab => _tab;

  @override
  void initState() {
    super.initState();
    final r = widget.request;
    if (r != null) {
      _mapPreset = MapPreset(
        cat: r.cat,
        allCats: r.cat == null,
        badge: r.badge,
        listBadge: r.listBadge,
        nonce: r.nonce,
      );
    }
    _legs = RoadLegs(
      loader: widget.legLoader ?? apiLegLoader(ref.read(apiClientProvider)),
    );
    _legs.addListener(_onLegs);
    final hook = widget.session;
    _ownsPlans = hook != null;
    _plans = hook == null
        ? ref.read(savedPlansProvider)
        : SavedPlansStore.session(
            ref.read(apiClientProvider),
            hook,
            hubPlaces: ref.read(hubPlacesStoreProvider),
          );
    _plans.addListener(_onLegs);
    ref.read(placesRepositoryProvider).store.addListener(_onLegs);
    ref.read(weatherRepositoryProvider).store.addListener(_onLegs);
    // Loads notify listeners: start them after this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(placesRepositoryProvider).load();
      ref.read(weatherRepositoryProvider).load();
      ref.read(hubCatalogueRepositoryProvider).load().ignore();
    });
    _scroll.addListener(() => _fabKey.currentState?.check());
  }

  void _onLegs() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant CoursePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final r = widget.request;
    if (r == null || r.nonce == _appliedNonce) return;
    _appliedNonce = r.nonce;
    _lastTab = r.tab;
    _tab = r.tab;
    _mapPreset = MapPreset(
      cat: r.cat,
      allCats: r.cat == null,
      badge: r.badge,
      listBadge: r.listBadge,
      nonce: r.nonce,
    );
    _toTop();
  }

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _legs.removeListener(_onLegs);
    _legs.dispose();
    _plans.removeListener(_onLegs);
    if (_ownsPlans) _plans.dispose();
    try {
      ref.read(placesRepositoryProvider).store.removeListener(_onLegs);
      ref.read(weatherRepositoryProvider).store.removeListener(_onLegs);
    } catch (_) {}
    _scroll.dispose();
    super.dispose();
  }

  void goTab(CourseTab k, {CourseCat? cat}) {
    setState(() {
      if (cat != null) {
        _mapPreset = MapPreset(
          cat: cat,
          allCats: false,
          nonce: DateTime.now().millisecondsSinceEpoch,
        );
      }
      _lastTab = k;
      _tab = k;
    });
    _toTop();
  }

  void _flash(String msg) {
    if (!mounted) return;
    final bar =
        _tab == CourseTab.map ||
        _tab == CourseTab.recommend ||
        _tab == CourseTab.info;
    OreumToast.show(
      context,
      msg,
      aboveBasket: bar,
      visibleFor: const Duration(milliseconds: 3500),
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final i18n = I18nScope.of(context);
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final placesStore = ref.watch(placesRepositoryProvider).store;
    final res = placesStore.value;
    final hub = ref.watch(hubCatalogueRepositoryProvider).value;
    final imported = ref.watch(hubPlacesStoreProvider).value;
    final weather = ref.watch(weatherRepositoryProvider).store.value.data;
    final store = ref.watch(courseDraftProvider);
    final crowd = ref.watch(crowdRepositoryProvider).value;
    final today = ref.watch(kstClockProvider.select((c) => c.today));
    final draft = store.draft;

    final base = res.data;
    var places = <CoursePlace>[];
    if (base != null) {
      final merged = withImportedPlaces(
        base.places,
        base.byCat,
        imported,
      ).places;
      places = mergeCourseCatalogue(merged, [
        for (final c in hub.catalogues.values) ...c.places,
        ...hub.resolved.values,
      ]);
      if (i18n.locale != AppLocale.ko) {
        places = [
          for (final p in places)
            p.id.startsWith('hub-')
                ? p.copyWith(nameKo: p.name)
                : p.copyWith(
                    name: t(p.name),
                    nameKo: p.name,
                    info: p.info != null ? t(p.info!) : null,
                  ),
        ];
      }
    }
    final byId = {for (final p in places) p.id: p};
    final coursePlaces = [for (final id in draft.placeIds) ?byId[id]];
    final schedule = places.isEmpty
        ? null
        : buildSchedule(draft, coursePlaces, _legs.legOf, today);
    if (schedule != null) {
      final next = roadPairs(schedule, coursePlaces, _legs.settled);
      final key =
          '${next.pairs.map((p) => p.key).join('|')}#${next.poll}#${coursePlaces.isNotEmpty}';
      if (key != _roadKey) {
        _roadKey = key;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _legs.update(
            next.pairs,
            enabled: coursePlaces.isNotEmpty,
            poll: next.poll,
          );
        });
      }
    }

    Future<void> retain(String id) async {
      final p = byId[id];
      if (p != null && p.id.startsWith('hub-')) {
        await ref
            .read(hubPlacesStoreProvider)
            .retain(p.copyWith(name: p.nameKo ?? p.name));
      }
    }

    final ctx = CourseCtx(
      places: places,
      byId: byId,
      draft: draft,
      store: CourseActions(store, retain, _flash),
      plans: _plans,
      schedule: schedule,
      weather: weather,
      today: today,
      flash: _flash,
      legs: _legs,
      goTab: goTab,
      openPlace: (c, id) => ref
          .read(appIntentsProvider)
          .openPlaceSheet(
            c,
            id,
            PlaceSheetContext(
              source: 'course',
              date: draft.startDate ?? today,
              tripDays: draft.placeIds.isNotEmpty
                  ? tripDates(draft, today)
                  : const [],
              driving: draft.local.name != 'transit',
            ),
          ),
      zoneName: (z) => t(zoneNames[z] ?? z),
      crowd: crowd,
      openTrips: () => ref.read(appIntentsProvider).go(AppView.saved),
    );
    final count = draft.placeIds.length;
    final showBar =
        base != null &&
        (_tab == CourseTab.map ||
            _tab == CourseTab.recommend ||
            _tab == CourseTab.info);
    final w = MediaQuery.sizeOf(context).width;
    final desktop = Breakpoints.desktopMenu(w);

    Widget content;
    if (res.initialLoading || (base == null && res.error == null)) {
      content = Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 40),
        decoration: panelBox(context, color: k.fillWeak),
        child: Row(
          children: [
            const _LoadingSpinner(),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                t('장소를 불러오는 중…'),
                style: label(context, color: k.fgSubtle),
              ),
            ),
          ],
        ),
      );
    } else if (base == null) {
      final e = res.error;
      content = Padding(
        padding: const EdgeInsets.all(16),
        child: InlineNotice(
          '${t('장소 목록을 불러오지 못했습니다')}: ${t(e is ApiException ? e.message : '요청 실패')}',
          kind: NoticeKind.error,
          action: TextLink(
            t('다시 시도'),
            small: true,
            onPressed: () => placesStore.load(force: true),
          ),
        ),
      );
    } else {
      content = switch (_tab) {
        // Only WP4's own map box is a FabAvoid area (CourseMapTab.tsx:165),
        // registered under the FabAvoidScope below — not the whole tab.
        // The tab is a shrink-wrapped Column inside this page scroll.
        CourseTab.map => buildExploreMapTab(
          cat: _mapPreset?.cat,
          allCats: _mapPreset?.allCats ?? true,
          badge: _mapPreset?.badge,
          listBadge: _mapPreset?.listBadge,
          nonce: _mapPreset?.nonce ?? 0,
        ),
        CourseTab.course => CourseTabView(
          ctx: ctx,
          mode: CourseTabMode.settings,
        ),
        CourseTab.basket => CourseTabView(ctx: ctx, mode: CourseTabMode.basket),
        CourseTab.itinerary => CourseTabView(
          ctx: ctx,
          mode: CourseTabMode.result,
        ),
        CourseTab.recommend ||
        CourseTab.info => CourseRecommendations(ctx: ctx),
      };
    }

    // Re-measure the FAB after every layout change (tab, basket bar, map).
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _fabKey.currentState?.check(),
    );
    final tabValue = _tab == CourseTab.itinerary
        ? CourseTab.basket
        : _tab == CourseTab.info
        ? CourseTab.recommend
        : _tab;
    final page = AppScreen(
      controller: _scroll,
      children: [
        AppTopBar(
          title: t('코스 만들기'),
          backLabel: t('뒤로'),
          onBack: () => ref.read(appIntentsProvider).goHome(),
        ),
        AppSummary(
          '${t('제주')} · ${t('지도 장소 {n}곳', {'n': places.isEmpty ? '…' : places.length})}'
          '${count > 0 ? ' · ${t('담은 장소 {n}곳', {'n': count})}' : ''}',
        ),
        // CoursePage.tsx:141 — the reviewed questionnaire conditions.
        const QuestionnaireSummaryEntry(),
        Pad(
          top: 16,
          bottom: 16,
          child: Semantics(
            label: t('일정 만들기 순서'),
            container: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  t('장소를 담으면, 여행 일정이 됩니다.'),
                  style: body(
                    context,
                    w: FontWeight.w700,
                  ).copyWith(fontSize: 17),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final (i, s) in [
                      (CourseTab.course, '1. 일정 정보'),
                      (CourseTab.recommend, '2. 장소 담기'),
                      (CourseTab.basket, '3. 생성·저장'),
                    ].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: Pressable(
                          onTap: () => goTab(s.$1),
                          borderRadius: BorderRadius.circular(12),
                          builder: (_, st) => Container(
                            constraints: const BoxConstraints(minHeight: 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            alignment: Alignment.centerLeft,
                            decoration: BoxDecoration(
                              color: st.hovered ? k.line : k.fill,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              t(s.$2),
                              style: caption(
                                context,
                                color: k.fg,
                                w: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  t('날짜와 이동 수단을 정하고, 가고 싶은 곳을 담아 일정을 생성하세요.'),
                  style: caption(context),
                ),
              ],
            ),
          ),
        ),
        AppTabBar<CourseTab>(
          label: t('코스 빌더 화면'),
          value: tabValue,
          onChanged: (k) => goTab(k),
          badgeLabel: (n) => t('담은 장소 {n}곳', {'n': n}),
          tabs: [
            for (final x in courseTabs)
              AppTab(
                key: x.key,
                label: t(x.label),
                icon: x.icon,
                badge: x.key == CourseTab.basket ? count : null,
              ),
          ],
        ),
        content,
        SizedBox(height: showBar ? 112 : 32),
      ],
    );

    return FabAvoidScope(
      registry: _registry,
      child: NotificationListener<ScrollNotification>(
        onNotification: (_) {
          _fabKey.currentState?.check();
          return false;
        },
        child: Stack(
          children: [
            Positioned.fill(child: page),
            if (showBar)
              Positioned(
                left: 12,
                right: 12,
                bottom: desktop ? 20 : 16,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 456),
                    child: FabAvoid(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: k.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: k.line),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                t('담은 장소 {n}곳', {'n': count}),
                                style: label(context, w: FontWeight.w600),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: OreumButton(
                                block: true,
                                onPressed: () => goTab(CourseTab.basket),
                                child: Text(
                                  t(count > 0 ? '담은 장소·일정 생성' : '담은 장소 보기'),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (base != null)
              Positioned(
                right: desktop ? 32 : 16,
                bottom: desktop ? 32 : 32,
                child: AssistantFab(
                  key: _fabKey,
                  ctx: ctx,
                  registry: _registry,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The loading spinner, stopped after 30 s so a stalled request does not
/// animate forever (the request's own timeout then shows the error).
class _LoadingSpinner extends StatefulWidget {
  const _LoadingSpinner();
  @override
  State<_LoadingSpinner> createState() => _LoadingSpinnerState();
}

class _LoadingSpinnerState extends State<_LoadingSpinner> {
  bool _still = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(seconds: 30), () {
      if (mounted) setState(() => _still = true);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _still
      ? MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: const Spinner(),
        )
      : const Spinner();
}
