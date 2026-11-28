/// 📄 장소 시트 (PlaceSheet.tsx, 사진 히어로형 B) — in the order travellers look:
/// ① 한눈 요약 ② 오늘 가도 될까 (영업 · 날씨 · 혼잡 · 배편) ③ 비용과 시간
/// ④ 할 일 버튼 (pinned to the bottom of the sheet) ⑤ 더 알아보기 ⑥ 자료 · 출처.
/// A bottom sheet below 640 px (90% height), a 512 px dialog from 640.
/// Closing it (or switching place) stops audio, device speech and video.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../core/kst.dart';
import '../../app/menus.dart';
import '../../data/providers.dart';
import '../../data/static/island_ferry.dart';
import '../../i18n/i18n.dart';
import '../../models/categories.dart';
import '../../models/course_place.dart';
import '../../models/crowd.dart';
import '../../models/weather.dart';
import '../../stores/hub_places_store.dart' show hubFactUrl;
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/bilingual.dart';
import '../../ui/buttons.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/cat_icons.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/modal.dart' show modalScrim;
import '../../ui/pressable.dart';
import '../../ui/wx_credit_widget.dart';
import '../rules/entry.dart' show PlaceRulesEntry;
import 'catalogue.dart';
import 'crowd_bf.dart';
import 'drama.dart';
import 'ferry.dart';
import 'gap_if_content.dart';
import 'links.dart';
import 'media.dart';
import 'naver_search.dart';
import 'nearby_bus.dart';
import 'place_logic.dart';
import 'public_facts.dart';
import 'tour.dart';

/// Opens the responsive sheet for [placeId] over the current screen.
Future<void> showPlaceSheet(
  BuildContext context,
  String placeId, {
  PlaceSheetContext? sheetContext,
}) {
  final wide = MediaQuery.sizeOf(context).width >= Breakpoints.sm;
  final t = context.translator;
  Widget body(BuildContext _) =>
      PlaceSheet(placeId: placeId, sheetContext: sheetContext, sheet: !wide);
  if (!wide) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: false,
      barrierColor: modalScrim,
      backgroundColor: context.tokens.surface,
      elevation: 0,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .9,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: body,
    );
  }
  return showDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierColor: modalScrim,
    barrierLabel: t('닫기'),
    builder: (ctx) {
      final k = ctx.tokens;
      return Dialog(
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: k.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: k.line),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 512,
            maxHeight: MediaQuery.sizeOf(ctx).height * .85,
          ),
          child: body(ctx),
        ),
      );
    },
  );
}

class PlaceSheet extends ConsumerStatefulWidget {
  const PlaceSheet({
    super.key,
    required this.placeId,
    this.sheetContext,
    this.sheet = false,
  });
  final String placeId;
  final PlaceSheetContext? sheetContext;

  /// Bottom-sheet layout (below 640 px).
  final bool sheet;
  @override
  ConsumerState<PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends ConsumerState<PlaceSheet> {
  final media = PlaceMedia();
  PlaceTour? _tour;
  bool _tourLoading = false;
  String _tourKey = '';

  @override
  void initState() {
    super.initState();
    loadCatalogues(ref, hub: false);
  }

  @override
  void dispose() {
    media.dispose();
    super.dispose();
  }

  void _loadTour(String placeId, String locale) {
    final key = '$placeId|$locale';
    if (key == _tourKey) return;
    _tourKey = key;
    final repo = TourRepository.of(ref.read(apiClientProvider));
    _tour = repo.peek(placeId, locale);
    if (_tour != null || placeId.startsWith('hub-')) {
      _tourLoading = false;
      return;
    }
    _tourLoading = true;
    repo.load(placeId, locale).then((x) {
      if (!mounted || _tourKey != key) return;
      setState(() {
        _tour = x;
        _tourLoading = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final cat = ref.watch(placeCatalogueProvider);
    final p = cat.byId[widget.placeId];
    final t = context.translator;
    if (p == null) {
      return _frame(
        context,
        title: t('장소 정보'),
        hero: null,
        bar: null,
        child: cat.loading
            ? const PageLoading()
            : EmptyState(icon: 'map-pin', title: t('장소를 찾을 수 없습니다')),
      );
    }
    _loadTour(p.id, t.locale.code);
    return _PlaceBody(
      place: p,
      tour: _tour != null && _tour!.error == null && _tour!.matched
          ? _tour
          : null,
      tourLoading: _tourLoading,
      catalogue: cat,
      media: media,
      sheetContext: widget.sheetContext,
      frame: _frame,
    );
  }

  /// Scroll view (hero + content overlapping it by 24 px) with the action
  /// bar pinned at the bottom.
  Widget _frame(
    BuildContext context, {
    required String title,
    required Widget? hero,
    required Widget? bar,
    required Widget child,
  }) {
    final k = context.tokens;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.sm;
    final padH = wide ? 24.0 : 20.0;
    void close() => Navigator.of(context).maybePop();
    final closeBtn = Pressable(
      onTap: close,
      semanticLabel: t('닫기'),
      tooltip: t('닫기'),
      borderRadius: BorderRadius.circular(44),
      builder: (_, s) => Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: k.surface.withValues(alpha: s.hovered ? 1 : .95),
        ),
        child: OreumIcon('x', size: 20, color: k.fg),
      ),
    );
    final scroll = SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hero != null)
            Stack(
              children: [
                hero,
                Positioned(right: 12, top: 12, child: closeBtn),
              ],
            )
          else
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 12, 12, 0),
                child: closeBtn,
              ),
            ),
          Transform.translate(
            offset: Offset(0, hero != null ? -24 : 0),
            child: Container(
              decoration: BoxDecoration(
                color: k.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              padding: EdgeInsets.fromLTRB(padH, 20, padH, bar == null ? 24 : 8),
              child: child,
            ),
          ),
        ],
      ),
    );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(child: scroll),
          if (bar != null)
            Container(
              decoration: BoxDecoration(
                color: k.surface,
                border: Border(top: BorderSide(color: k.line)),
              ),
              padding: EdgeInsets.fromLTRB(padH, 12, padH, 16),
              child: SafeArea(top: false, child: bar),
            ),
        ],
      ),
    );
  }

  Translate get t => context.translator.call;
}

typedef _Frame =
    Widget Function(
      BuildContext context, {
      required String title,
      required Widget? hero,
      required Widget? bar,
      required Widget child,
    });

class _PlaceBody extends ConsumerWidget {
  const _PlaceBody({
    required this.place,
    required this.tour,
    required this.tourLoading,
    required this.catalogue,
    required this.media,
    required this.sheetContext,
    required this.frame,
  });
  final CoursePlace place;
  final PlaceTour? tour;
  final bool tourLoading;
  final PlaceCatalogue catalogue;
  final PlaceMedia media;
  final PlaceSheetContext? sheetContext;
  final _Frame frame;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = place;
    final k = context.tokens;
    final t = context.translator;
    final locale = t.locale;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.sm;
    final clock = ref.watch(kstClockProvider).value;
    final today = clock.date;
    final weather = ref.watch(weatherStoreProvider).value.data;
    final draft = ref.watch(courseDraftProvider).draft;
    final marked = ref.watch(bookmarksProvider).value.contains(p.id);
    final crowd = ref.watch(crowdRepositoryProvider).value;
    final inCourse = draft.placeIds.contains(p.id);
    final tripDays = sheetContext?.date != null
        ? [sheetContext!.date!]
        : draft.placeIds.isNotEmpty
        ? tripDatesOf(draft, today)
        : const <String>[];
    final c = placeCategory(p);
    final zoneWx = weather?.zones[p.zone];
    final wToday = zoneWx?[today];
    final wTomorrow = zoneWx?[Kst.addDays(today, 1)];
    final isStay = p.cat == CourseCat.stay;
    final isFoodCafe = p.cat == CourseCat.food || p.cat == CourseCat.cafe;
    final hours = showsHours(p);
    final state = hours ? openState(p.open, p.close, clock.min) : null;
    final d = tour;
    final fee = d?.row('usefee');
    final rest = d?.row('restdate');
    final useTime = d?.row('usetime') ?? d?.row('opentime');
    final spend = d?.row('spendtime');
    final parking = d?.row('parking'), parkingFee = d?.row('parkingfee');
    final card = d?.row('chkcreditcard');
    final reserve = d?.row('reservation'), reserveUrl = d?.row('reservationurl');
    final web = p.web ?? d?.homepage;
    final page = placePageUrl(p);
    final feeLabel = isFoodCafe ? t('이용요금') : t('입장료');
    final showFeeHint = !isStay && !isFoodCafe && d != null && fee == null;
    final name = p.nameKo != null && p.nameKo != p.name
        ? '${p.name} · ${p.nameKo}'
        : p.name;
    final localName = locale == AppLocale.ko ? name : t(p.name);
    final showKo = localName != name;
    final feeRaw = fee == null ? null : feeShortOf(fee.value);
    final feeShort = feeRaw == '무료' ? t('무료') : feeRaw;
    final feeKrw = feeRaw == null || feeRaw == '무료'
        ? ''
        : t.krw(feeRaw).substring(feeRaw.length).trim();
    final crowdDay = tripDays.isNotEmpty && tripDays.first.compareTo(today) > 0
        ? tripDays.first
        : today;
    final ferryIslands = p.located
        ? ferryIslandsOf(p.lat, p.lon, p.nameKo ?? p.name)
        : const <FerryIsland>[];
    final liveIslands = ferryIslands
        .where(liveFerryIslands.contains)
        .toList();
    final crowdNow = crowd?.on(p.id, crowdDay);
    final todayOk = wToday?.isComplete ?? false;
    final tomorrowOk = wTomorrow?.isComplete ?? false;
    final meta = [
      t(c.label),
      if (p.kind != null && p.kind!.isNotEmpty) t(p.kind!),
      if (p.popRank != null && p.popRank != 0) t('인기 {n}위', {'n': p.popRank}),
      if (p.indoor && !isStay)
        t('실내')
      else if (p.nature)
        t('야외'),
      for (final b in p.badges) t(badgeLabel[b]!),
    ].where((s) => s.isNotEmpty).toList();
    final photos = d?.images ?? const <TourImage>[];
    final ferryDate = tripDays.isNotEmpty ? tripDays.first : today;
    final ferryKey = '${p.id}:${draft.startDate ?? ''}';

    // ── hero ──
    Widget chip(String text, {bool open = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: open ? k.success : k.surface,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(color: Color(0x14000000), blurRadius: 2, offset: Offset(0, 1)),
        ],
      ),
      child: Text(
        text,
        style: OreumType.caption
            .weight(FontWeight.w600)
            .copyWith(color: open ? Colors.white : k.fg),
      ),
    );
    final hero = Stack(
      children: [
        if (photos.isNotEmpty)
          SizedBox(
            height: wide ? 288 : 256,
            child: Semantics(
              label: t('사진'),
              child: PageView(
                children: [
                  for (final im in photos)
                    ColoredBox(
                      color: k.fill,
                      child: Image.network(
                        im.url,
                        fit: BoxFit.cover,
                        semanticLabel: im.name ?? name,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                ],
              ),
            ),
          )
        else
          Container(
            height: 176,
            color: k.fill,
            alignment: Alignment.center,
            child: CatIcon(
              p.cat,
              fuel: p.hub?.kind == HubKind.fuel,
              size: CatIconSize.lg,
            ),
          ),
        Positioned(
          left: 16,
          right: 64,
          bottom: 36,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (state != null)
                chip(
                  state.k == OpenKind.open
                      ? t('영업 중 · {time}까지', {'time': minToHMs(state.at)})
                      : state.k == OpenKind.before
                      ? t('{time}에 열어요', {'time': minToHMs(state.at)})
                      : t('오늘 영업 종료'),
                  open: state.k == OpenKind.open,
                ),
              if (todayOk)
                chip('${t(wxLabel(wToday!.code))} ${wToday.tmax!.round()}°'),
            ],
          ),
        ),
      ],
    );

    // ── tiles ──
    Widget tile(String label, String value, {String? sub, Color? tone}) =>
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: k.fill,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: OreumType.micro.copyWith(color: k.fgMuted)),
              const SizedBox(height: 4),
              Text(
                value,
                style: OreumType.body
                    .weight(FontWeight.w700)
                    .copyWith(color: tone ?? k.fg),
              ),
              if (sub != null && sub.isNotEmpty)
                Text(sub, style: OreumType.micro.copyWith(color: k.fgMuted)),
            ],
          ),
        );
    final tiles = <Widget>[
      if (feeShort != null || showFeeHint)
        tile(feeLabel, feeShort ?? t('확인 필요'), sub: feeKrw),
      tile(t('체류'), durLabel(p.stay, locale)),
      if (crowdNow != null)
        tile(
          t('혼잡도'),
          t(crowdNow.level.label),
          tone: crowdNow.level == CrowdLevel.quiet
              ? k.success
              : crowdNow.level == CrowdLevel.busy
              ? k.danger
              : null,
        )
      else if (todayOk)
        tile(t('오늘 날씨'), '${t(wxLabel(wToday!.code))} ${wToday.tmax!.round()}°'),
    ];

    // ── usage rows ──
    final labelStyle = OreumType.label.copyWith(color: k.fg);
    Widget row(String l, Widget v) => Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: k.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(l, style: OreumType.label.copyWith(color: k.fgMuted)),
          ),
          const SizedBox(width: 12),
          Expanded(child: v),
        ],
      ),
    );
    final hoursText = useTime != null
        ? t.krw(useTime.value)
        : (p.hours != null ? translatePublicText(t.call, p.hours!) : '')
              .ifEmpty(
                p.nature
                    ? t('야외 — 일출 후 ~ 일몰 전 방문')
                    : t('카카오맵 영업시간 미등록'),
              );
    final rows = <Widget>[
      if (fee != null) row(feeLabel, Text(t.krw(fee.value), style: labelStyle)),
      if (showFeeHint)
        row(
          feeLabel,
          Text(
            t('요금 정보가 없어요 — 방문 전 확인하세요'),
            style: OreumType.label.copyWith(color: k.fgMuted),
          ),
        ),
      if (hours)
        row(
          t('영업시간'),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: hoursText),
                    if (useTime == null && p.open != null && p.close != null)
                      TextSpan(
                        text:
                            ' · ${t('대표')} ${minToHMs(p.open!)}~${minToHMs(p.close!)}',
                        style: TextStyle(color: k.fgSubtle),
                      ),
                  ],
                ),
                style: labelStyle,
              ),
              if (state != null)
                Text(
                  t('대표 영업시간 기준 — 휴무일 · 계절 시간은 방문 전 확인하세요'),
                  style: OreumType.micro.copyWith(color: k.fgSubtle),
                ),
            ],
          ),
        ),
      if (rest != null) row(t('쉬는날'), Text(rest.value, style: labelStyle)),
      if (spend != null) row(t('관람 소요시간'), Text(spend.value, style: labelStyle)),
      if (parking != null || parkingFee != null)
        row(
          t('주차'),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (parking != null) Text(parking.value, style: labelStyle),
              if (parkingFee != null)
                Text(
                  '${parking != null ? '${t('주차 요금')}: ' : ''}${t.krw(parkingFee.value)}',
                  style: parking != null
                      ? OreumType.caption.copyWith(color: k.fgMuted)
                      : labelStyle,
                ),
            ],
          ),
        ),
      if (card != null) row(t('카드 결제'), Text(card.value, style: labelStyle)),
      if (reserve != null || reserveUrl != null)
        row(
          t('예약'),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (reserve != null) Text(reserve.value, style: labelStyle),
              if (reserveUrl != null)
                SheetLink(
                  label: t('예약 페이지'),
                  url: reserveUrl.value,
                  external: false,
                  newTabLabel: t('새 창'),
                ),
            ],
          ),
        ),
    ];

    // ── weather ──
    Widget wxCell(String label, DayWx? w) {
      final ok = w?.isComplete ?? false;
      final missing = ok && w!.amountsMissing;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: k.fill,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: OreumType.caption
                  .weight(FontWeight.w500)
                  .copyWith(color: k.fgSubtle),
            ),
            const SizedBox(height: 2),
            if (ok) ...[
              Text(
                '${t(wxLabel(w!.code))} · ${t('최고 {n}°', {'n': w.tmax!.round()})}',
                style: OreumType.body
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg),
              ),
              const SizedBox(height: 2),
              Text(
                '${t('최저 {n}°', {'n': w.tmin!.round()})} · ${t('강수 {mm}mm ({p}%)', {'mm': missing ? '–' : w.rain!.toStringAsFixed(1), 'p': jsNum(w.prob!)})} · ${t('바람 {n}m/s', {'n': missing ? '–' : w.wind!.round()})}',
                style: OreumType.micro.copyWith(color: k.fgSubtle),
              ),
            ] else
              Text(
                t('예보 없음'),
                style: OreumType.label.copyWith(color: k.fgSubtle),
              ),
          ],
        ),
      );
    }

    final actions = PlaceActions(ref);
    Future<void> toggleCourse() =>
        actions.toggle(context, p, stayWording: true);

    // ── action bar ──
    final bar = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _RoundButton(
                onTap: toggleCourse,
                primary: !inCourse,
                expand: true,
                icon: inCourse ? 'minus' : 'plus',
                label: isStay
                    ? (inCourse ? t('숙소 지정 해제') : t('코스 숙소로 지정'))
                    : (inCourse ? t('일정에서 빼기') : t('일정에 담기')),
              ),
            ),
            const SizedBox(width: 8),
            _RoundButton(
              onTap: () => actions.toggleMark(context, p),
              outline: true,
              icon: 'star',
              iconColor: marked ? k.warning : null,
              filledIcon: marked,
              toggled: marked,
              semantic: marked ? t('관심 해제') : t('관심 저장'),
              label: wide ? (marked ? t('관심 해제') : t('관심 저장')) : null,
            ),
            const SizedBox(width: 8),
            _RoundButton(
              onTap: () => openExternal(kakaoToUrl(p.nameKo ?? p.name, p)),
              icon: 'navigation',
              semantic: '${t('길찾기')} (${t('새 창')})',
              label: wide ? t('길찾기') : null,
            ),
          ],
        ),
        if (inCourse) ...[
          const SizedBox(height: 8),
          OreumButton(
            block: true,
            variant: ButtonVariant.secondary,
            onPressed: () {
              final intents = ref.read(appIntentsProvider);
              Navigator.of(context).maybePop();
              intents.openCourse(CourseTab.basket);
            },
            child: Text(t('담은 장소에서 일정 생성')),
          ),
        ],
      ],
    );

    final micro = OreumType.micro.copyWith(color: k.fgSubtle);
    final hub = p.hub;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ① 이름 · 분류 · 한 줄 정보
        Semantics(
          header: true,
          child: Text(
            localName,
            style: OreumType.headline
                .weight(FontWeight.w700)
                .copyWith(color: k.fg, letterSpacing: -0.025 * 19),
          ),
        ),
        if (showKo)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              name,
              locale: const Locale('ko', 'KR'),
              style: OreumType.label.copyWith(color: k.fgSubtle),
            ),
          ),
        const SizedBox(height: 4),
        Text(
          meta.join(' · '),
          style: OreumType.label.copyWith(color: k.fgMuted),
        ),
        if (p.info != null && !(p.bf != null && p.kind == '무장애 여행지'))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '${t.krw(p.info!)}${p.level != null ? ' · ${t('난이도')} ${p.level}' : ''}',
              style: OreumType.label.copyWith(color: k.fgMuted),
            ),
          ),
        // ② 한눈 요약 칸
        if (!isStay) ...[
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // grid-cols-3 only with the fee tile and the crowd/weather
              // tile both present, else grid-cols-2 (a lone 체류 tile takes
              // half the width).
              for (var i = 0; i < (tiles.length == 3 ? 3 : 2); i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: i < tiles.length ? tiles[i] : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
        if (d != null && d.overview != null) ...[
          const SizedBox(height: 24),
          TourOverview(d: d),
        ],
        // ③ 이용 정보
        if (rows.isNotEmpty) ...[
          const SizedBox(height: 24),
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: k.line)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows,
            ),
          ),
        ],
        if (tourLoading)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                const Spinner(size: 12),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    t('관광공사 정보를 불러오는 중…'),
                    style: OreumType.caption.copyWith(color: k.fgSubtle),
                  ),
                ),
              ],
            ),
          ),
        // ④ 날씨 · 배편 · 혼잡
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: wxCell(t('오늘'), wToday)),
            const SizedBox(width: 8),
            Expanded(child: wxCell(t('내일'), wTomorrow)),
          ],
        ),
        if (wToday != null && isRainy(wToday) && !p.indoor)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OreumIcon('rain', size: 16, color: k.danger),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    t('오늘은 비 예보예요. 야외 장소라 우산을 챙기거나 실내 장소로 바꿔 보세요.'),
                    style: OreumType.caption.copyWith(color: k.danger),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            weather != null ? t('권역 예보') : t('예보 불러오는 중'),
            style: micro,
          ),
        ),
        WxCredit(
          margin: const EdgeInsets.only(top: 4),
          spec: specFromSrc([
            todayOk ? wToday!.src : null,
            tomorrowOk ? wTomorrow!.src : null,
          ], show: const [WxShown.rain]),
        ),
        if (ferryIslands.contains(FerryIsland.udo)) ...[
          const SizedBox(height: 24),
          UdoFerryCard(
            key: ValueKey('udo-$ferryKey'),
            date: ferryDate,
            chooseDate: true,
          ),
        ],
        if (liveIslands.isNotEmpty) ...[
          const SizedBox(height: 24),
          IslandFerryCard(
            key: ValueKey('island-$ferryKey'),
            islands: liveIslands,
            date: ferryDate,
            chooseDate: true,
          ),
        ],
        PlaceRulesEntry(placeId: p.id),
        _gapBefore(CrowdSection(placeId: p.id, from: crowdDay, highlight: tripDays)),
        // ⑤ 더 알아보기
        const SizedBox(height: 24),
        Semantics(
          container: true,
          label: t('더 알아보기'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('더 알아보기'),
                style: OreumType.bodyLg
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg),
              ),
              ..._spaced([
                if (d != null) TourMore(d: d, media: media),
                if (p.drama != null)
                  DramaSection(
                    key: ValueKey('drama-${p.id}'),
                    placeId: p.id,
                    d: p.drama!,
                    theme: catalogue.drama,
                    media: media,
                  ),
                if (p.bf != null) BfSection(bf: p.bf!),
                if (p.located)
                  NearbyBus(key: ValueKey('bus-${p.id}'), lat: p.lat, lon: p.lon),
                PublicPlaceFacts(key: ValueKey('facts-${p.id}'), place: p),
                HubPlaceFacts(place: p),
                NaverPlaceSearch(key: ValueKey('naver-${p.id}'), place: p),
                if (hub != null) _hubBox(context, hub),
                if (p.phone != null || web != null || page != null)
                  _contacts(context, p, web, page),
              ]),
            ],
          ),
        ),
        // ⑥ 자료 · 출처
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.only(top: 12),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: k.line)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${t('좌표')} ${fixed5(p.lat)}, ${fixed5(p.lon)} · ${t('권역')} ${p.zone}${p.isGoogle ? ' · ${t('주소 위치 확인')}: Google Maps' : ''}',
                style: micro.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (p.pop != null && p.pop != 0)
                Text(
                  '${t('방문 집계')} ${t('{n}명', {'n': groupInt(p.pop!)})} (${t('관광객 차량 도착 수 기준')})',
                  style: micro,
                ),
              if (d != null)
                Text(
                  '${t('자료: 한국관광공사 TourAPI')}${photos.isNotEmpty ? ' · ${t('사진: 한국관광공사 (공공누리)')}${photos.any((im) => im.license == 'Type3') ? ' · ${t('변경 금지')}' : ''}' : ''}',
                  style: micro,
                ),
            ],
          ),
        ),
      ],
    );
    return frame(context, title: localName, hero: hero, bar: bar, child: content);
  }

  /// Draws [w] with a 24 px gap unless it renders nothing.
  /// space-y-6: the gap exists only when the section renders something.
  Widget _gapBefore(Widget w) => GapIfContent(gap: 24, child: w);

  /// space-y-3: sections that render nothing (null on the web) get no gap.
  List<Widget> _spaced(List<Widget> ws) => [
    for (final w in ws) GapIfContent(gap: 12, child: w),
  ];

  Widget _hubBox(BuildContext context, PlaceHub hub) {
    final k = context.tokens;
    final t = context.translator;
    final cap = OreumType.caption.copyWith(color: k.fg);
    final muted = OreumType.caption.copyWith(color: k.fgMuted);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: k.primaryWeak,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t(hub.kind == HubKind.fuel ? '공공자료 주유소 정보' : '제주데이터허브 장소 정보'),
            style: cap.copyWith(fontWeight: FontWeight.w600),
          ),
          if (hub.address.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Bilingual(hub.address, style: cap),
            ),
          const SizedBox(height: 8),
          for (final f in hub.facts)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: Text(t(f.label), style: muted),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: hubFactUrl(f.url) != null
                        ? SheetLink(
                            label: f.value,
                            url: hubFactUrl(f.url)!,
                            external: false,
                            underline: true,
                            newTabLabel: t('새 창'),
                            minHeight: 20,
                            style: OreumType.caption.weight(FontWeight.w600),
                          )
                        : Text(f.value, style: cap),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('${t('자료 기준')}: ${hub.asOf}', style: muted),
          ),
          if (hub.kind == HubKind.fuel)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                t('주유소 등록 위치입니다. 현재 유가와 영업 여부는 방문 전에 확인하세요.'),
                style: muted,
              ),
            ),
          if (hub.kind == HubKind.charging)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                t('충전소 위치 정보이며 실시간 사용 가능 여부는 제공하지 않습니다.'),
                style: muted,
              ),
            ),
        ],
      ),
    );
  }

  Widget _contacts(
    BuildContext context,
    CoursePlace p,
    String? web,
    String? page,
  ) {
    final k = context.tokens;
    final t = context.translator;
    Widget row(String l, Widget v) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 88,
            child: Text(l, style: OreumType.label.copyWith(color: k.fgSubtle)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Align(alignment: Alignment.centerLeft, child: v)),
        ],
      ),
    );
    var host = web?.replaceFirst(RegExp(r'^https?://'), '') ?? '';
    if (host.length > 48) host = host.substring(0, 48);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        children: [
          if (p.phone != null)
            row(
              t('전화'),
              SheetLink(
                label: p.phone!,
                url: telUrl(p.phone!),
                leading: 'phone',
                external: false,
              ),
            ),
          if (web != null)
            row(
              t('홈페이지'),
              SheetLink(label: host, url: web, newTabLabel: t('새 창')),
            ),
          if (page != null)
            row(
              t('지도'),
              SheetLink(
                label: p.kid != null ? t('카카오맵 장소 페이지') : t('네이버지도 장소 페이지'),
                url: page,
                newTabLabel: t('새 창'),
              ),
            ),
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// 일정에 담기 · 관심 · 길찾기 (rounded-full, 48 px).
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.onTap,
    required this.icon,
    this.label,
    this.semantic,
    this.primary = false,
    this.outline = false,
    this.toggled,
    this.iconColor,
    this.filledIcon = false,
    this.expand = false,
  });
  final bool expand;
  final VoidCallback onTap;
  final String icon;
  final String? label;
  final String? semantic;
  final bool primary;
  final bool outline;
  final bool? toggled;
  final Color? iconColor;
  final bool filledIcon;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onTap,
      toggled: toggled,
      semanticLabel: semantic ?? label,
      pressScale: .98,
      borderRadius: BorderRadius.circular(999),
      builder: (_, s) {
        final bg = primary
            ? (s.hovered ? dim(k.primary, .95) : k.primary)
            : outline
            ? (s.hovered ? k.fill : k.surface)
            : (s.hovered ? k.line : k.fill);
        final fg = primary ? Colors.white : k.fg;
        return Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          padding: EdgeInsets.symmetric(horizontal: label == null ? 12 : 20),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            border: outline ? Border.all(color: k.line) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (filledIcon)
                Icon(Icons.star_rounded, size: 22, color: iconColor ?? fg)
              else
                OreumIcon(
                  icon,
                  size: 20,
                  color: iconColor ?? (outline || primary ? fg : k.fgMuted),
                ),
              if (label != null) ...[
                const SizedBox(width: 6),
                if (expand)
                  Flexible(child: _text(fg))
                else
                  _text(fg),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _text(Color fg) => Text(
    label!,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: OreumType.body.weight(FontWeight.w600).copyWith(color: fg),
  );
}
