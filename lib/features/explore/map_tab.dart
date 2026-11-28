/// 🗺️ 지도 탭 (CourseMapTab.tsx) — top to bottom: category · badge chip rows
/// (더보기), hub-kind toggles, search with the AI 검색 button (Enter does not
/// run it), status lines, the edge-to-edge map, the small control row and
/// the folded 「지도 안내」, the 드라마 배경 panel, then 「장소 목록 · N」 with
/// borderless rows (round + button), unlocated lodging rows and 더 보기.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../app/menus.dart' show PlaceSheetContext;
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/categories.dart';
import '../../models/course_place.dart';
import '../../models/hub.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/cat_icons.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/bilingual.dart';
import '../../ui/pressable.dart';
import '../../ui/selection.dart' show RoundAdd;
import '../../ui/toast.dart';
import '../place/catalogue.dart';
import '../place/links.dart';
import '../place/place_sheet.dart';
import 'course_map.dart';
import 'drama_panel.dart';
import 'explore_filter.dart';
import 'map_clusters.dart';
import 'place_search.dart';

/// The course overlay the builder (WP3) may publish — its schedule's days
/// and legs. While null the tab draws the draft in order with unverified
/// (dashed) lines.
final exploreCourseOverlayProvider = StateProvider<MapCourse?>((_) => null);

/// Road-leg status the builder may publish (pending count, paused).
final exploreLegsStatusProvider =
    StateProvider<({int pending, bool paused, VoidCallback? retry})?>(
      (_) => null,
    );

class ExploreMapTab extends ConsumerStatefulWidget {
  const ExploreMapTab({
    super.key,
    this.cat,
    this.allCats = false,
    this.badge,
    this.nonce = 0,
    this.mapHeight,
  });
  final CourseCat? cat;
  final bool allCats;
  final CourseBadge? badge;
  final int nonce;

  /// Fixed map height (tests); otherwise 400 px, max 60% of the screen,
  /// at least 260.
  final double? mapHeight;
  @override
  ConsumerState<ExploreMapTab> createState() => ExploreMapTabState();
}

class ExploreMapTabState extends ConsumerState<ExploreMapTab> {
  CourseCat? _cat;
  BadgeFilter? _badge;
  HubKind? _hubKind;
  final _q = TextEditingController();
  int _limit = pageFirst;
  final _locating = <String>{};
  bool _aiLoading = false;
  PlaceSearchResult? _ai;
  String _aiError = '';
  int _aiSeq = 0;
  bool _showCourse = true;
  bool _guideOpen = false;
  int _fitCourseKey = 0, _fitAllKey = 0;
  String? _selected;
  Timer? _autoLocate;
  String _pendingKey = '';

  /// The places on the map right now (tests).
  List<CoursePlace> filtered = const [];

  @override
  void initState() {
    super.initState();
    _applyPreset();
    loadCatalogues(ref);
  }

  @override
  void didUpdateWidget(ExploreMapTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.nonce != widget.nonce ||
        oldWidget.cat != widget.cat ||
        oldWidget.badge != widget.badge ||
        oldWidget.allCats != widget.allCats) {
      setState(() {
        _applyPreset();
        _q.clear();
        _limit = pageFirst;
      });
    }
  }

  void _applyPreset() {
    _cat = widget.cat;
    _hubKind = null;
    _badge = widget.badge == null ? null : BadgeFilter.of(widget.badge!);
  }

  @override
  void dispose() {
    _autoLocate?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _reset() {
    _limit = pageFirst;
    _aiSeq++;
    _aiLoading = false;
    _ai = null;
    _aiError = '';
  }

  /// runAi — only from the button.
  Future<void> _runAi() async {
    final text = _q.text.trim();
    if (text.length < 2 || _aiLoading) return;
    final seq = ++_aiSeq;
    setState(() {
      _aiLoading = true;
      _ai = null;
      _aiError = '';
      _limit = pageFirst;
    });
    try {
      final res = await searchPlaces(
        ref.read(apiClientProvider),
        text,
        context.appLocale.code,
      );
      if (seq == _aiSeq && mounted) {
        setState(() {
          _aiLoading = false;
          _ai = res;
        });
      }
    } catch (e) {
      if (seq == _aiSeq && mounted) {
        setState(() {
          _aiLoading = false;
          _aiError = '$e';
        });
      }
    }
  }

  Future<void> _open(String id) async {
    setState(() => _selected = id);
    await showPlaceSheet(context, id, sheetContext: const PlaceSheetContext(source: 'map'));
    if (mounted && _selected == id) setState(() => _selected = null);
  }

  Future<void> _locate(HubRecord r, {bool add = false}) async {
    final t = context.translator;
    setState(() => _locating.add(r.id));
    try {
      final p = await ref.read(hubCatalogueRepositoryProvider).locate(r);
      if (!mounted) return;
      if (add) {
        if (!await PlaceActions(ref).add(context, p)) return;
        if (!mounted) return;
        OreumToast.show(context, t('코스에 담았어요: {name}', {'name': p.name}));
      }
      unawaited(_open(p.id));
    } catch (e) {
      if (mounted) {
        final msg = '$e';
        OreumToast.show(
          context,
          msg.isEmpty ? t('정확한 주소 위치를 확인하지 못했습니다.') : t(msg),
        );
      }
    } finally {
      if (mounted) setState(() => _locating.remove(r.id));
    }
  }

  void _scheduleAutoLocate(String key, List<HubRecord> pending) {
    if (key == _pendingKey) return;
    _pendingKey = key;
    _autoLocate?.cancel();
    if (key.isEmpty) return;
    final repo = ref.read(hubCatalogueRepositoryProvider);
    _autoLocate = Timer(const Duration(milliseconds: 400), () {
      for (final r in pending) {
        unawaited(repo.locate(r).then((_) {}, onError: (_) {}));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final cat = ref.watch(placeCatalogueProvider);
    final hub = ref.watch(hubCatalogueRepositoryProvider).value;
    final marks = ref.watch(bookmarksProvider).value;
    final draftStore = ref.watch(courseDraftProvider);
    final draft = draftStore.draft;
    final overlay = ref.watch(exploreCourseOverlayProvider);
    final legs = ref.watch(exploreLegsStatusProvider);
    final width = MediaQuery.sizeOf(context).width;
    final padH = width >= 640 ? 20.0 : 16.0;
    final pad = EdgeInsets.symmetric(horizontal: padH);
    final places = cat.places;
    if (places.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: cat.error != null
            ? InlineNotice(
                '${t('장소 목록을 불러오지 못했습니다')}: ${t('${cat.error}')}',
                action: OreumButton(
                  variant: ButtonVariant.secondary,
                  size: ButtonSize.sm,
                  onPressed: () =>
                      ref.read(placesRepositoryProvider).load(force: true),
                  child: Text(t('다시 시도')),
                ),
              )
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 40),
                decoration: BoxDecoration(
                  color: k.fillWeak,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: k.line),
                ),
                child: Row(
                  children: [
                    const Spinner(),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        t('장소를 불러오는 중…'),
                        style: OreumType.label.copyWith(color: k.fgSubtle),
                      ),
                    ),
                  ],
                ),
              ),
      );
    }
    final q = _q.text;
    final f = ExploreFilter(
      cat: _cat,
      hubKind: _hubKind,
      badge: _badge,
      q: q,
      ai: _ai,
      marks: marks,
    );
    final list = filterPlaces(places, f);
    filtered = list;
    final shown = orderShown(list, f);
    final located = locatedIdsOf(places);
    final unlocated = unlocatedRecords(
      records: [for (final c in hub.catalogues.values) ...c.unlocated],
      resolved: hub.resolved,
      locatedIds: located,
      f: f,
    );
    final pendingList = unlocated
        .where((r) => hubRecordCanLocate(r) && (hub.errors[r.id] ?? '').isEmpty)
        .toList();
    _scheduleAutoLocate(pendingLocateKey(q, unlocated, hub.errors), pendingList);
    final counts = catCounts(places);
    final courseCount = draft.placeIds.length;
    final course = overlay ?? draftCourse(draft.placeIds, cat.byId);
    final dayCount = course?.days.length ?? 0;
    final routeShown = _showCourse && courseCount > 0;
    final pinLimited = list.length > maxPins;
    final hasGuide = routeShown || pinLimited;
    final roomy = width >= 440;
    final total = list.length + unlocated.length;
    final caption = OreumType.caption.copyWith(color: k.fgMuted);
    final micro = OreumType.micro.copyWith(color: k.fgSubtle);
    final mapH =
        widget.mapHeight ??
        (MediaQuery.sizeOf(context).height * .6).clamp(260.0, 400.0);
    final actions = PlaceActions(ref);

    final catItems = [
      _Chip(
        key: 'all',
        label: t('전체'),
        count: '${places.length}',
        active: _cat == null,
        onTap: () => setState(() {
          _cat = null;
          _hubKind = null;
          _reset();
        }),
      ),
      for (final c in cats)
        _Chip(
          key: c.key.name,
          label: t(c.label),
          leading: CatGlyph(c.key, size: 16),
          count: '${counts[c.key] ?? 0}',
          active: _cat == c.key,
          onTap: () => setState(() {
            _cat = c.key;
            _hubKind = null;
            _reset();
          }),
        ),
    ];
    final badgeItems = [
      for (final b in badgeChips)
        _Chip(
          key: b.key.key,
          label: t(b.label),
          leading: b.key == BadgeFilter.marked
              ? OreumIcon('star', size: 16, color: _badge == b.key ? k.primaryStrong : k.fgMuted)
              : null,
          active: _badge == b.key,
          onTap: () => setState(() {
            _badge = _badge == b.key ? null : b.key;
            _reset();
          }),
        ),
    ];

    Widget smallLink({
      required String label,
      required String icon,
      required VoidCallback? onTap,
      Color? color,
      bool? toggled,
      Widget? leadingBox,
    }) => Pressable(
      onTap: onTap,
      toggled: toggled,
      borderRadius: BorderRadius.circular(8),
      builder: (_, s) {
        final c = color ?? (s.hovered ? k.fg : k.fgMuted);
        return Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              leadingBox ?? OreumIcon(icon, size: 16, color: c),
              const SizedBox(width: 4),
              Text(
                label,
                style: OreumType.caption
                    .weight(FontWeight.w600)
                    .copyWith(color: c),
              ),
            ],
          ),
        );
      },
    );

    final aiRes = _ai;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 분류 · 뱃지 칩 두 줄
        Padding(
          padding: pad.copyWith(top: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ChipsMore(
                items: catItems,
                first: 2,
                moreLabel: t('더보기'),
                lessLabel: t('접기'),
              ),
              const SizedBox(height: 8),
              _ChipsMore(
                items: badgeItems,
                first: roomy ? 3 : 2,
                moreLabel: t('더보기'),
                lessLabel: t('접기'),
              ),
              if (_cat == CourseCat.leisure)
                _note(caption, t('카트·승마·레일바이크·서핑·카약을 한눈에. 예약·탑승 조건과 당일 운영 여부는 방문 전에 확인하세요.')),
              if (_cat == CourseCat.herit)
                _note(caption, t('유적·민속·제주 역사 중심의 장소예요. 미술관과 테마 전시관은 예술·전시에서 찾아보세요.')),
              if (_cat == CourseCat.art)
                _note(caption, t('미술관·미디어아트·테마 전시관을 모았어요. 관람형 전시는 직접 즐기는 레저·스포츠와 나누었어요.')),
            ],
          ),
        ),
        Padding(
          padding: pad.copyWith(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                container: true,
                label: t('오름·캠핑·숙박·충전소·주유소 지도 필터'),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in hubKindLabels.entries)
                      Pressable(
                        onTap: () => setState(() {
                          _hubKind = _hubKind == e.key ? null : e.key;
                          _cat = null;
                          _badge = null;
                          _reset();
                        }),
                        toggled: _hubKind == e.key,
                        borderRadius: BorderRadius.circular(12),
                        builder: (_, _) => Container(
                          constraints: const BoxConstraints(minHeight: 40),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _hubKind == e.key ? k.primary : k.primaryWeak,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            t(e.value),
                            style: OreumType.caption
                                .weight(FontWeight.w600)
                                .copyWith(
                                  color: _hubKind == e.key
                                      ? Colors.white
                                      : k.primaryStrong,
                                ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SearchField(
                controller: _q,
                semanticLabel: t('장소 검색'),
                hint: t('이름·주소·시설 검색 (주유소 포함)'),
                // Enter keeps the normal list (web parity) — only the button
                // runs the AI search.
                onSubmitted: (_) => setState(() => _limit = pageFirst),
                onChanged: (_) => setState(_reset),
                trailing: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 120),
                    child: _AiButton(
                      loading: _aiLoading,
                      enabled: q.trim().length >= 2 && !_aiLoading,
                      onTap: _runAi,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  '${t('지도 {n}곳 · 주소 위치 확인 {m}곳', {'n': list.length, 'm': unlocated.length})}${hub.loading.isNotEmpty ? ' · ${t('공공자료 불러오는 중…')}' : ''}',
                  style: caption,
                ),
              ),
              if (hub.failed.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${t('일부 공공자료를 불러오지 못했습니다. 기존 장소는 계속 이용할 수 있습니다.')} ',
                        style: OreumType.caption.copyWith(color: k.danger),
                      ),
                      Pressable(
                        onTap: () => ref
                            .read(hubCatalogueRepositoryProvider)
                            .load(force: true),
                        builder: (_, _) => Text(
                          t('다시 시도'),
                          style: OreumType.caption.copyWith(
                            color: k.danger,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (hub.catalogues.values.any((c) => c.stale))
                Text(t('갱신이 지연된 공공자료는 마지막 확인 목록을 표시합니다.'), style: caption),
              if (unlocated.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    t('주소만 있는 숙박은 검색하거나 지도에서 보기를 누르면 위치를 확인합니다. 정상 영업이 확인되지 않는 숙박은 담을 수 없습니다.'),
                    style: caption,
                  ),
                ),
            ],
          ),
        ),
        // 지도 — 단 폭 전체, 모서리 없이
        const SizedBox(height: 12),
        CourseMap(
          height: mapH,
          places: list,
          selectedId: _selected,
          onSelect: _open,
          course: course,
          showCourse: _showCourse,
          fitCourseKey: _fitCourseKey,
          fitAllKey: _fitAllKey,
          fitResultsKey: f.fitKey,
        ),
        // 지도 아래 작은 조작 줄 + 접는 「지도 안내」
        Padding(
          padding: pad.copyWith(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  smallLink(
                    label: t('코스 {n}곳 표시', {'n': courseCount}),
                    icon: 'check',
                    toggled: _showCourse,
                    color: _showCourse ? k.fg : null,
                    onTap: () => setState(() => _showCourse = !_showCourse),
                    leadingBox: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: _showCourse ? k.primary : null,
                        borderRadius: BorderRadius.circular(4),
                        border: _showCourse
                            ? null
                            : Border.all(color: k.fgDisabled),
                      ),
                      child: _showCourse
                          ? const Center(
                              child: OreumIcon(
                                'check',
                                size: 12,
                                strokeWidth: 3,
                                color: Colors.white,
                              ),
                            )
                          : null,
                    ),
                  ),
                  Wrap(
                    children: [
                      smallLink(
                        label: t('코스에 맞춰 보기'),
                        icon: 'route',
                        color: k.textPrimary,
                        onTap: courseCount == 0
                            ? null
                            : () => setState(() => _fitCourseKey++),
                      ),
                      smallLink(
                        label: t('제주 전체'),
                        icon: 'map',
                        onTap: () => setState(() => _fitAllKey++),
                      ),
                    ],
                  ),
                ],
              ),
              Semantics(
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (routeShown && legs != null && legs.pending > 0)
                      Row(
                        children: [
                          const Spinner(size: 12),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              t('도로 구간 {n}개를 불러오는 중이에요 — 받는 대로 거리·시간을 바꿔요', {'n': legs.pending}),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: micro,
                            ),
                          ),
                        ],
                      ),
                    if (routeShown && legs != null && legs.paused)
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            t('일부 도로 경로를 불러오지 못했습니다.'),
                            style: OreumType.micro.copyWith(color: k.danger),
                          ),
                          if (legs.retry != null)
                            smallLink(
                              label: t('도로 경로 다시 불러오기'),
                              icon: 'refresh',
                              color: k.textPrimary,
                              onTap: legs.retry,
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              if (_showCourse && dayCount > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      for (var i = 0; i < dayCount; i++)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 16,
                              height: 8,
                              decoration: BoxDecoration(
                                color: DayColors.courseDay(i),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(t('{n}일차', {'n': i + 1}), style: micro),
                          ],
                        ),
                    ],
                  ),
                ),
              if (routeShown)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('${t('도로 경로')}: Kakao Mobility / ', style: micro),
                      SheetLink(
                        label: '© OpenStreetMap contributors · OSRM',
                        url: 'https://www.openstreetmap.org/copyright',
                        external: false,
                        underline: true,
                        minHeight: 20,
                        style: micro,
                      ),
                    ],
                  ),
                ),
              if (hasGuide) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: smallLink(
                    label: t('지도 안내'),
                    icon: 'info',
                    toggled: _guideOpen,
                    onTap: () => setState(() => _guideOpen = !_guideOpen),
                  ),
                ),
                if (_guideOpen) ...[
                  if (routeShown) ...[
                    Text(t('실선: 자동차 도로 · 회색 점선: 장소와 도로 사이 진입 연결 · 색 점선: 경로 미확인'), style: micro),
                    Text(t('진입 연결선은 실제 보행로나 차량 진입로를 보장하지 않습니다. 대중교통 경로는 별도 확인이 필요합니다.'), style: micro),
                  ],
                  if (pinLimited)
                    Text(
                      t('가까운 장소는 숫자 묶음으로 표시합니다. 숫자를 누르거나 확대하면 개별 장소를 고를 수 있어요.', {'n': maxPins}),
                      style: micro,
                    ),
                ],
              ],
            ],
          ),
        ),
        // 드라마 배경 테마
        if (_badge == BadgeFilter.of(CourseBadge.drama) && aiRes == null)
          Padding(
            padding: pad.copyWith(top: 24),
            child: DramaPanel(
              theme: cat.drama,
              places: places,
              inCourse: draft.placeIds.contains,
              onOpen: _open,
              onToggle: (p) => actions.toggle(context, p),
              onAddAll: (ps) async {
                for (final p in ps) {
                  if (!await actions.add(context, p)) return;
                }
                if (ps.isNotEmpty && context.mounted) {
                  OreumToast.show(
                    context,
                    t('촬영지 {n}곳을 코스에 담았어요', {'n': ps.length}),
                  );
                }
              },
            ),
          ),
        // 장소 목록
        const SizedBox(height: 24),
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  aiRes != null
                      ? t('검색 결과 · {n}', {'n': list.length})
                      : t('장소 목록 · {n}', {'n': total}),
                  style: UiText.sectionTitle(k),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                aiRes != null
                    ? t('잘 맞는 순서예요')
                    : _badge == BadgeFilter.of(CourseBadge.drama)
                    ? t('촬영지를 먼저, 이어서 테마 동선 추천 장소를 보여요')
                    : t('방문객 집계 순위가 있는 곳을 먼저 보여요'),
                style: OreumType.label.copyWith(color: k.fgMuted),
              ),
              if (_aiError.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: InlineNotice('${t('AI 검색을 하지 못했어요')} · ${t(_aiError)}'),
                ),
              if (aiRes != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _AiCard(
                    res: aiRes,
                    onClear: () => setState(() {
                      _ai = null;
                      _aiError = '';
                    }),
                  ),
                ),
            ],
          ),
        ),
        if (list.isEmpty && unlocated.isEmpty)
          Padding(
            padding: pad.copyWith(top: 16),
            child: EmptyState(
              icon: 'search',
              title: aiRes != null
                  ? t('맞는 장소를 찾지 못했어요. 조금 다르게 물어보세요')
                  : q.isNotEmpty
                  ? t('‘{q}’ 검색 결과가 없어요', {'q': q})
                  : t('이 분류에 맞는 장소가 없어요'),
            ),
          )
        else ...[
          const SizedBox(height: 8),
          for (final p in shown.take(_limit))
            _PlaceRow(
              place: p,
              padH: padH,
              selected: _selected == p.id,
              inCourse: draft.placeIds.contains(p.id),
              marked: marks.contains(p.id),
              drama: _badge == BadgeFilter.of(CourseBadge.drama),
              reason: aiRes?.reasons[p.id],
              semantic: aiRes?.semanticIds.contains(p.id) ?? false,
              onOpen: () => _open(p.id),
              onToggle: () => actions.toggle(context, p),
            ),
          for (final r in unlocated.take(
            (_limit - shown.length).clamp(0, unlocated.length).toInt(),
          ))
            _UnlocatedRow(
              r: r,
              padH: padH,
              busy: _locating.contains(r.id),
              error: hub.errors[r.id] ?? '',
              onShow: () => _locate(r),
              onAdd: () => _locate(r, add: true),
            ),
        ],
        if (total > _limit)
          Padding(
            padding: pad.copyWith(top: 8),
            child: Pressable(
              onTap: () => setState(() => _limit += pageMore),
              borderRadius: BorderRadius.circular(16),
              builder: (_, s) => Container(
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: s.hovered || s.pressed ? k.line : k.fill,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  t('더 보기(남은 {n}곳)', {'n': total - _limit}),
                  style: OreumType.label
                      .weight(FontWeight.w700)
                      .copyWith(color: k.fg),
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _note(TextStyle style, String text) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(text, style: style),
  );
}

class _AiButton extends StatelessWidget {
  const _AiButton({
    required this.loading,
    required this.enabled,
    required this.onTap,
  });
  final bool loading, enabled;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    return OreumButton(
      onPressed: enabled ? onTap : null,
      variant: ButtonVariant.outline,
      size: ButtonSize.sm,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading)
            const Spinner(size: 14)
          else
            OreumIcon('sparkles', size: 16, color: k.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              loading ? t('찾는 중…') : t('AI 검색'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _AiCard extends StatelessWidget {
  const _AiCard({required this.res, required this.onClear});
  final PlaceSearchResult res;
  final VoidCallback onClear;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final i = res.intent;
    final gemini = res.engine == 'gemini';
    final semantic = res.semanticIds.length;
    return PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconCircle(
                child: OreumIcon(
                  gemini ? 'sparkles' : 'filter',
                  size: 18,
                  color: k.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Kicker(gemini ? t('AI 추천') : t('조건 검색')),
                    if (res.summary.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          res.summary,
                          style: OreumType.label.copyWith(color: k.fg),
                        ),
                      ),
                  ],
                ),
              ),
              Pressable(
                onTap: onClear,
                borderRadius: BorderRadius.circular(8),
                builder: (_, _) => Container(
                  constraints: const BoxConstraints(minHeight: 36),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OreumIcon('x', size: 16, color: k.textPrimary),
                      const SizedBox(width: 4),
                      Text(
                        t('일반 목록으로'),
                        style: OreumType.caption
                            .weight(FontWeight.w600)
                            .copyWith(color: k.textPrimary),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in i.cats)
                OreumTag(t(catOf[c]!.label), leading: CatGlyph(c, size: 14)),
              for (final z in i.zones)
                OreumTag(
                  t(zoneNames[z] ?? z),
                  leading: OreumIcon('map-pin', size: 14, color: k.fgMuted),
                ),
              if (i.indoor == true) OreumTag(t('실내')),
              if (i.indoor == false) OreumTag(t('야외')),
              if (i.nature) OreumTag(t('자연')),
              if (i.accessible) OreumTag('♿ ${t('무장애')}'),
              for (final b in i.badges) OreumTag(t(badgeLabel[b]!)),
              for (final kw in i.keywords) OreumTag('#$kw'),
            ],
          ),
          if (!gemini)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                t('AI 를 쓸 수 없어 조건으로만 찾았어요'),
                style: OreumType.micro.copyWith(color: k.fgSubtle),
              ),
            ),
          if (semantic > 0)
            Container(
              key: const ValueKey('semantic-note'),
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: k.primaryWeak.withValues(alpha: .6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OreumIcon('sparkles', size: 14, color: k.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      t('검색어와 바로 맞는 곳이 적어, 뜻이 비슷한 곳 {n}곳을 함께 보여 드려요. ‘뜻이 비슷한 곳’ 표시가 붙은 장소예요', {'n': semantic}),
                      style: OreumType.caption.copyWith(color: k.fg),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.place,
    required this.padH,
    required this.selected,
    required this.inCourse,
    required this.marked,
    required this.drama,
    required this.reason,
    required this.semantic,
    required this.onOpen,
    required this.onToggle,
  });
  final CoursePlace place;
  final double padH;
  final bool selected, inCourse, marked, drama, semantic;
  final String? reason;
  final VoidCallback onOpen, onToggle;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final p = place;
    final c = placeCategory(p);
    final hasTags = (p.popRank != null && p.popRank != 0) || p.badges.isNotEmpty || marked;
    Widget pill(String text, {Widget? leading}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: k.primaryWeak,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading, const SizedBox(width: 4)],
          Text(
            text,
            style: OreumType.micro
                .weight(FontWeight.w600)
                .copyWith(color: k.primaryStrong),
          ),
        ],
      ),
    );
    final info = [
      t(c.label),
      if (p.cat != CourseCat.stay) t('체류 {d}', {'d': durLabel(p.stay, t.locale)}),
      if (p.info != null && p.info!.isNotEmpty) p.info!,
    ].join(' · ');
    return Container(
      color: selected ? k.primaryWeak.withValues(alpha: .5) : null,
      padding: EdgeInsets.symmetric(horizontal: padH, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              onTap: onOpen,
              semanticLabel: p.name,
              borderRadius: BorderRadius.circular(8),
              builder: (_, _) => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: CatGlyph(
                      p.cat,
                      fuel: p.hub?.kind == HubKind.fuel,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: p.name),
                              if (p.nameKo != null && p.nameKo != p.name)
                                TextSpan(
                                  text: '  ${p.nameKo}',
                                  locale: const Locale('ko', 'KR'),
                                  style: OreumType.caption.copyWith(
                                    color: k.fgSubtle,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OreumType.bodyLg
                              .weight(FontWeight.w700)
                              .copyWith(color: k.fg),
                        ),
                        Text(
                          info,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OreumType.caption.copyWith(color: k.fgMuted),
                        ),
                        if (drama && p.drama?.sceneTitle != null)
                          Text(
                            '“${t(p.drama!.sceneTitle!)}”',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: OreumType.caption
                                .weight(FontWeight.w500)
                                .copyWith(color: k.textPrimary),
                          ),
                        if (semantic)
                          Container(
                            key: const ValueKey('semantic-badge'),
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: k.primary.withValues(alpha: .3),
                              ),
                            ),
                            child: Tooltip(
                              message: t('검색어 낱말은 없지만 뜻이 비슷해 함께 보여 드리는 곳이에요'),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  OreumIcon('sparkles', size: 12, color: k.primaryStrong),
                                  const SizedBox(width: 4),
                                  Text(
                                    t('뜻이 비슷한 곳'),
                                    style: OreumType.micro
                                        .weight(FontWeight.w600)
                                        .copyWith(color: k.primaryStrong),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (reason != null && reason!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: OreumIcon('sparkles', size: 14, color: k.textPrimary),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    reason!,
                                    style: OreumType.caption.copyWith(color: k.textPrimary),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (semantic)
                          Text(
                            t('검색어 낱말은 없지만 뜻이 비슷해 함께 보여 드리는 곳이에요'),
                            style: OreumType.caption.copyWith(color: k.fgMuted),
                          ),
                        if (hasTags)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (p.popRank != null && p.popRank != 0)
                                  pill(t('인기 {n}위', {'n': p.popRank})),
                                for (final b in p.badges)
                                  pill('${b == CourseBadge.bfj ? '♿ ' : ''}${t(badgeLabel[b]!)}'),
                                if (marked)
                                  pill(
                                    t('관심'),
                                    leading: Icon(Icons.star_rounded, size: 13, color: k.warning),
                                  ),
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
          const SizedBox(width: 12),
          RoundAdd(
            on: inCourse,
            onPressed: onToggle,
            label:
                '${p.name} ${p.cat == CourseCat.stay ? (inCourse ? t('숙소 지정 해제') : t('코스 숙소로 지정')) : (inCourse ? t('코스에서 빼기') : t('코스에 담기'))}',
          ),
        ],
      ),
    );
  }
}

class _UnlocatedRow extends StatelessWidget {
  const _UnlocatedRow({
    required this.r,
    required this.padH,
    required this.busy,
    required this.error,
    required this.onShow,
    required this.onAdd,
  });
  final HubRecord r;
  final double padH;
  final bool busy;
  final String error;
  final VoidCallback onShow, onAdd;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final can = hubRecordCanLocate(r);
    Widget button(String label, VoidCallback onTap, Color bg, Color fg) => Pressable(
      onTap: can && !busy ? onTap : null,
      borderRadius: BorderRadius.circular(12),
      builder: (_, _) => Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(label, style: OreumType.caption.copyWith(color: fg)),
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: padH, vertical: 16),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 160, maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Bilingual(
                  r.name,
                  style: OreumType.bodyLg
                      .weight(FontWeight.w700)
                      .copyWith(color: k.fg),
                ),
                Bilingual(
                  r.address,
                  style: OreumType.caption.copyWith(color: k.fgMuted),
                ),
                Text(
                  t(can
                      ? '주소 위치 확인 필요'
                      : r.address.isEmpty
                      ? '등록된 좌표와 주소가 없습니다'
                      : '정상 영업 미확인'),
                  style: OreumType.micro.copyWith(color: k.fgSubtle),
                ),
                if (error.isNotEmpty)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      t(error),
                      style: OreumType.caption.copyWith(color: k.danger),
                    ),
                  ),
              ],
            ),
          ),
          button(
            t(busy ? '위치 확인 중…' : '지도에서 보기'),
            onShow,
            k.primaryWeak,
            k.primaryStrong,
          ),
          button(t('코스에 담기'), onAdd, k.fill, k.fg),
        ],
      ),
    );
  }
}

/// A chip with an optional leading glyph (the kit's ChipItem has none).
class _Chip {
  const _Chip({
    required this.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.count,
    this.leading,
  });
  final String key;
  final String label;
  final String? count;
  final bool active;
  final VoidCallback onTap;
  final Widget? leading;
}

/// ChipsMore (tn.tsx) with leading glyphs — the first [first] chips plus the
/// active/pinned ones on one scrolling line with 더보기; open, all wrap.
class _ChipsMore extends StatefulWidget {
  const _ChipsMore({
    required this.items,
    required this.moreLabel,
    required this.lessLabel,
    this.first = 2,
  });
  final List<_Chip> items;
  final int first;
  final String moreLabel, lessLabel;
  @override
  State<_ChipsMore> createState() => _ChipsMoreState();
}

class _ChipsMoreState extends State<_ChipsMore> {
  bool _open = false;
  late Set<String> _pinned = _activeNow();

  Set<String> _activeNow() =>
      widget.items.where((x) => x.active).map((x) => x.key).toSet();

  final _strip = ScrollController();
  final _stripBox = GlobalKey();
  final _activeChip = GlobalKey();

  static String _activeKey(List<_Chip> items) =>
      items.where((x) => x.active).map((x) => x.key).join('|');

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(_ChipsMore old) {
    super.didUpdateWidget(old);
    final add = _activeNow().difference(_pinned);
    if (add.isNotEmpty) _pinned = {..._pinned, ...add};
    if (_activeKey(old.items) != _activeKey(widget.items)) _reveal();
  }

  @override
  void dispose() {
    _strip.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      if (_open) _pinned = _activeNow();
      _open = !_open;
    });
    _reveal();
  }

  /// tn.tsx: a chip chosen from outside (홈 테마 …) that sits past the
  /// strip's right edge is brought into view by sliding the strip only.
  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _open || !_strip.hasClients) return;
      final on = _activeChip.currentContext?.findRenderObject();
      final box = _stripBox.currentContext?.findRenderObject();
      if (on is! RenderBox || box is! RenderBox) return;
      if (!on.attached || !box.attached) return;
      final left = on.localToGlobal(Offset.zero).dx;
      final right = left + on.size.width;
      final bl = box.localToGlobal(Offset.zero).dx;
      final br = bl + box.size.width;
      final pos = _strip.position;
      double? to;
      if (right > br - 24) {
        to = pos.pixels + right - br + 32;
      } else if (left < bl) {
        to = pos.pixels - (bl - left + 8);
      }
      if (to != null) {
        _strip.jumpTo(to.clamp(pos.minScrollExtent, pos.maxScrollExtent));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    Widget chip(_Chip x) => OreumChipPlus(
      key: ValueKey(x.key),
      label: x.label,
      count: x.count,
      active: x.active,
      leading: x.leading,
      onPressed: x.onTap,
    );
    final more = Pressable(
      onTap: _toggle,
      toggled: _open,
      borderRadius: BorderRadius.circular(12),
      builder: (_, s) {
        final c = s.hovered ? k.fg : k.fgMuted;
        return Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _open ? widget.lessLabel : widget.moreLabel,
                style: OreumType.label.weight(FontWeight.w500).copyWith(color: c),
              ),
              const SizedBox(width: 4),
              OreumIcon(_open ? 'chevron-up' : 'chevron-down', size: 16, color: c),
            ],
          ),
        );
      },
    );
    if (_open) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [...widget.items.map(chip), more],
      );
    }
    final items = widget.items;
    final shown = [
      for (var i = 0; i < items.length; i++)
        if (i < widget.first || items[i].active || _pinned.contains(items[i].key))
          items[i],
    ];
    final hidden = items.length - shown.length;
    final firstActive = shown.indexWhere((x) => x.active);
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            key: _stripBox,
            controller: _strip,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(1),
            child: Row(
              children: [
                for (var i = 0; i < shown.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  if (i == firstActive)
                    KeyedSubtree(key: _activeChip, child: chip(shown[i]))
                  else
                    chip(shown[i]),
                ],
              ],
            ),
          ),
        ),
        if (hidden > 0) ...[const SizedBox(width: 4), more],
      ],
    );
  }
}

/// OreumChip with a leading glyph and the count one step smaller (13 px).
class OreumChipPlus extends StatelessWidget {
  const OreumChipPlus({
    super.key,
    required this.label,
    required this.onPressed,
    this.active = false,
    this.count,
    this.leading,
  });
  final String label;
  final VoidCallback onPressed;
  final bool active;
  final String? count;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onPressed,
      toggled: active,
      focusInset: true,
      semanticLabel: count == null ? label : '$label $count',
      borderRadius: BorderRadius.circular(12),
      builder: (_, s) {
        final fg = active ? k.primaryStrong : (s.hovered ? k.fg : k.fgMuted);
        final bg = active ? k.primaryWeak : (s.hovered ? k.line : k.fill);
        final style = OreumType.label
            .weight(active ? FontWeight.w600 : FontWeight.w500)
            .copyWith(color: fg);
        return Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 4)],
              Text(label, style: style, maxLines: 1, softWrap: false),
              if (count != null) ...[
                const SizedBox(width: 4),
                Text(
                  count!,
                  style: OreumType.caption
                      .weight(FontWeight.w400)
                      .copyWith(
                        color: fg.withValues(alpha: .8),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
