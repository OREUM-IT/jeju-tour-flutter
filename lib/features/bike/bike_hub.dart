/// 🚲 제주환상자전거길 테마 (bike/BikeHub.tsx) — 공식 234km 한 바퀴를 지도 ·
/// 구간 · 인증(앱 디지털 스탬프) · 정보 네 탭으로. 스탬프는 앱 안의 기록이며
/// 공식 종주 인증과는 별개라고 화면에 적는다.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../core/api/api_client.dart';
import '../../core/prefs.dart';
import '../../data/providers.dart' show apiClientProvider;
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/app_screen.dart';
import '../../ui/bilingual.dart';
import '../../ui/buttons.dart';
import '../../ui/common.dart' show openLink;
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/pressable.dart';
import '../../ui/selection.dart';
import '../challenge/api.dart';
import '../challenge/ch_ui.dart';
import '../challenge/checkin.dart';
import '../challenge/models.dart' show CertStatus, Check, GeoPos;
import '../challenge/my_progress.dart' show NickField;
import '../challenge/nickname.dart';
import 'bike_logic.dart';
import 'bike_map.dart';

enum BikeTab { map, sections, stamp, info }

const _tabs = [
  (BikeTab.map, '지도', 'map'),
  (BikeTab.sections, '구간', 'route'),
  (BikeTab.stamp, '인증', 'challenge'),
  (BikeTab.info, '정보', 'info'),
];

BikeTab _lastTab = BikeTab.map;
PlanKey _lastPlan = PlanKey.day;

/// 공식 소요 시간 15시간 30분 · 개통식 2015-11-07.
const _officialMin = 930;
const _opened = '2015-11-07';
const _bikeGoKr = 'https://bike.go.kr';
const _elevNote =
    '오르막·내리막·최고 고도는 위성 고도 자료(Copernicus DSM, 나무·건물 높이 포함)로 잰 어림값이에요.';

String _mmdd(String s) =>
    s.length >= 10 ? s.substring(5, 10).replaceFirst('-', '.') : s;

const _pad = EdgeInsets.symmetric(horizontal: 16);

class BikeHub extends ConsumerStatefulWidget {
  const BikeHub({super.key, required this.back});
  final BackTarget back;
  @override
  ConsumerState<BikeHub> createState() => BikeHubState();
}

class BikeHubState extends ConsumerState<BikeHub> {
  late final ApiClient api = ref.read(apiClientProvider);
  late final Fetch<BikeMeta> res;
  BikeTab tab = _lastTab;
  String? section;
  BikeFocus? focus;
  Set<BikeLayer> layers = {};
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    res = Fetch(
      () async =>
          BikeMeta(Map<String, dynamic>.from(await api.get('/bike') as Map)),
    );
  }

  @override
  void dispose() {
    res.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void update(VoidCallback f) => setState(f);

  void goTab(BikeTab k) {
    _lastTab = k;
    setState(() => tab = k);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void showSection(String id) {
    setState(() {
      section = id;
      focus = null;
    });
    goTab(BikeTab.map);
  }

  void showLinks() {
    setState(() {
      layers = {...layers, BikeLayer.links};
      section = null;
      focus = null;
    });
    goTab(BikeTab.map);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: res,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final k = context.tokens;
    final intents = ref.read(appIntentsProvider);
    final d = res.data;
    final summary = d != null
        ? '${context.t('공식 {km}km', {'km': d.officialKm})} · ${context.t('인증센터 {n}곳', {'n': d.centers.length})} · '
              '${context.t('{n}구간', {'n': d.sections.length})} · ${context.t('편의시설 {n}곳', {'n': d.facilities.length})}'
        : '${context.t('제주')} · ${context.t('제주환상자전거길')}';
    Widget? body;
    if (d != null) {
      body = switch (tab) {
        BikeTab.map => _MapTab(hub: this, d: d),
        BikeTab.sections => _SectionsTab(
          d: d,
          onShow: showSection,
          onShowLinks: showLinks,
          onLoadCourse: intents.loadCourse,
          onRoute: () => intents.goHike(HikeTab.route),
        ),
        BikeTab.stamp => _StampTab(d: d, onInfo: () => goTab(BikeTab.info)),
        BikeTab.info => _InfoTab(d: d),
      };
    }
    return AppScreen(
      controller: _scroll,
      children: [
        AppTopBar(
          title: context.t('제주환상자전거길'),
          backLabel: context.t('뒤로'),
          onBack: () => widget.back == BackTarget.theme
              ? intents.go(AppView.theme)
              : intents.goHome(),
        ),
        AppSummary(summary),
        AppTabBar<BikeTab>(
          label: context.t('제주환상자전거길 화면'),
          value: tab,
          onChanged: goTab,
          tabs: [
            for (final t in _tabs)
              AppTab(key: t.$1, label: context.t(t.$2), icon: t.$3),
          ],
        ),
        if (res.loading && d == null)
          Container(
            margin: const EdgeInsets.all(16),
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
                    context.t('자전거길 정보를 불러오는 중…'),
                    style: OreumType.label.copyWith(color: k.fgSubtle),
                  ),
                ),
              ],
            ),
          ),
        if (res.error != null)
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: k.dangerWeak,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OreumIcon('alert', size: 20, color: k.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    children: [
                      Text(
                        '${context.t('자전거길 정보를 불러오지 못했습니다')}: ${context.t(res.errorMessage)} ',
                        style: OreumType.label.copyWith(color: k.danger),
                      ),
                      InkWell(
                        onTap: res.reload,
                        child: Text(
                          context.t('다시 시도'),
                          style: OreumType.label.copyWith(
                            color: k.danger,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ?body,
      ],
    );
  }
}

/* ── 지도 탭 ── */
class _MapTab extends StatelessWidget {
  const _MapTab({required this.hub, required this.d});
  final BikeHubState hub;
  final BikeMeta d;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final centers = centersInOrder(d);
    final sections = sectionsInOrder(d);
    final count = {
      BikeLayer.toilet: d.facilities
          .where((f) => f.kind == FacKind.toilet)
          .length,
      BikeLayer.water: d.facilities
          .where((f) => f.kind == FacKind.water)
          .length,
      BikeLayer.pump: d.facilities.where((f) => f.kind == FacKind.pump).length,
      BikeLayer.rental: d.rentals.length,
      BikeLayer.storage: d.storage.length,
      BikeLayer.links: d.links.length,
    };
    final layers = hub.layers;
    final chips = [
      for (final l in BikeLayer.values)
        ChipItem(
          key: l.name,
          label:
              '${layerIcon[l]!.isEmpty ? '' : '${layerIcon[l]} '}${context.t(layerLabel[l]!)}',
          active: layers.contains(l),
          count: '${count[l]}',
          onPressed: () => hub.update(() {
            hub.layers = layers.contains(l)
                ? ({...layers}..remove(l))
                : {...layers, l};
          }),
        ),
    ];
    final selIdx = hub.section == null
        ? -1
        : sections.indexWhere((s) => s.id == hub.section);
    final sel = selIdx >= 0 ? sections[selIdx] : null;
    final rentalAsOf =
        d.rentals.map((r) => r.asOf).whereType<String>().firstOrNull ?? '';
    final rentalTel =
        d.rentals.map((r) => r.phone).whereType<String>().firstOrNull ?? '';
    final h = MediaQuery.sizeOf(context).height;
    final mapH = math.max(260.0, math.min(400.0, h * .6));
    final caption = OreumType.caption.copyWith(color: k.fgSubtle);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: _pad.copyWith(top: 16),
          child: Semantics(
            label: context.t('지도에 표시할 시설'),
            container: true,
            child: ChipsMore(
              items: chips,
              first: 3,
              moreLabel: context.t('더보기'),
              lessLabel: context.t('접기'),
            ),
          ),
        ),
        if (sel != null)
          Padding(
            padding: _pad.copyWith(top: 12),
            child: Container(
              padding: const EdgeInsets.only(
                left: 12,
                right: 4,
                top: 4,
                bottom: 4,
              ),
              decoration: BoxDecoration(
                color: k.primaryWeak,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: context.t('{n}번 구간', {'n': selIdx + 1}),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          TextSpan(
                            text:
                                ' ${context.t(sel.from)} → ${context.t(sel.to)} · ${context.t('공식 {km}km', {'km': sel.officialKm})}',
                          ),
                        ],
                      ),
                      style: OreumType.label.copyWith(color: k.primaryStrong),
                    ),
                  ),
                  OreumIconButton(
                    icon: 'x',
                    label: context.t('구간 강조 끄기'),
                    color: k.primaryStrong,
                    onPressed: () => hub.update(() => hub.section = null),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        Container(
          height: mapH,
          color: k.fill,
          child: BikeMap(
            data: d,
            layers: layers,
            section: hub.section,
            focus: hub.focus,
            onCenter: (id) => hub.update(
              () => hub.focus = BikeFocus(
                id,
                DateTime.now().microsecondsSinceEpoch,
              ),
            ),
          ),
        ),
        Padding(
          padding: _pad.copyWith(top: 16),
          child: Gap(
            children: [
              if (layers.contains(BikeLayer.rental) && d.rentals.isNotEmpty)
                ChNote(
                  key: const ValueKey('bike-rental-note'),
                  icon: 'alert',
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text:
                              '${layerIcon[BikeLayer.rental]} ${context.t('공공 대여소')} ',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: k.fg,
                          ),
                        ),
                        TextSpan(
                          text:
                              '${context.t('기준일 {d} · 운영 여부는 제주시청({tel})에 확인', {'d': rentalAsOf, 'tel': rentalTel})}. '
                              '${context.t('2024년 11월 도의회에서 공공자전거 상당수가 분실·고장 상태라는 지적이 있었어요.')}',
                        ),
                      ],
                    ),
                  ),
                ),
              ChNote(
                icon: 'navigation',
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${context.t('반시계 방향 권장 · 용두암 출발/도착')} ',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: k.fg,
                        ),
                      ),
                      TextSpan(
                        text: context.t(
                          '바다 쪽 차로로 달리고, 해안도로와 일주도로가 만나는 곳을 덜 건너요.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: k.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: k.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.t('인증센터 {n}곳', {'n': centers.length}),
                              style: OreumType.label
                                  .weight(FontWeight.w700)
                                  .copyWith(color: k.fg),
                            ),
                          ),
                          Text(context.t('누르면 지도에서 보기'), style: UiText.meta(k)),
                        ],
                      ),
                    ),
                    _CenterList(hub: hub, d: d, centers: centers),
                  ],
                ),
              ),
              Text(
                context.t(
                  '지도의 선은 노선 좌표로 이은 {km}km 예요. 공식 안내 거리는 {official}km 예요.',
                  {'km': d.lineKm, 'official': d.officialKm},
                ),
                style: caption,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CenterList extends StatelessWidget {
  const _CenterList({
    required this.hub,
    required this.d,
    required this.centers,
  });
  final BikeHubState hub;
  final BikeMeta d;
  final List<BikeCenter> centers;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: k.line)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < centers.length; i++) ...[
            if (i > 0) Divider(height: 1, color: k.line),
            () {
              final c = centers[i];
              final nf = facilitiesNear(d.facilities, c);
              final facs = FacKind.values.where((f) => nf[f]! > 0).toList();
              final on = hub.focus?.id == c.id;
              return Pressable(
                onTap: () {
                  hub.update(
                    () => hub.focus = BikeFocus(
                      c.id,
                      DateTime.now().microsecondsSinceEpoch,
                    ),
                  );
                  if (hub._scroll.hasClients) {
                    hub._scroll.animateTo(
                      0,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                    );
                  }
                },
                focusInset: true,
                builder: (_, s) => Container(
                  constraints: const BoxConstraints(minHeight: 56),
                  color: on
                      ? k.primaryWeak
                      : s.pressed
                      ? k.fill
                      : s.hovered
                      ? k.fillWeak
                      : null,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: k.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${c.order}',
                          style: OreumType.caption
                              .weight(FontWeight.w700)
                              .copyWith(color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.t(c.name),
                              style: OreumType.body
                                  .weight(FontWeight.w600)
                                  .copyWith(color: k.fg),
                            ),
                            Text(
                              c.order == 1
                                  ? context.t('출발·도착 · 0km / {km}km', {
                                      'km': d.officialKm,
                                    })
                                  : context.t('공식 {km}km 지점', {
                                      'km': c.officialKm,
                                    }),
                              style: OreumType.caption.copyWith(
                                color: k.fgMuted,
                                fontFeatures: tabular,
                              ),
                            ),
                            Text(
                              facs.isNotEmpty
                                  ? '${context.t('500m 안')}: ${facs.map((f) => '${context.t(fac[f]!.$1)} ${nf[f]}').join(' · ')}'
                                  : context.t('500m 안 편의시설 자료 없음'),
                              style: OreumType.caption.copyWith(
                                color: k.fgSubtle,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OreumIcon(
                        'map-pin',
                        size: 20,
                        color: on ? k.textPrimary : k.fgSubtle,
                      ),
                    ],
                  ),
                ),
              );
            }(),
          ],
        ],
      ),
    );
  }
}

/* ── 구간 탭 ── */
class _SectionsTab extends StatefulWidget {
  const _SectionsTab({
    required this.d,
    required this.onShow,
    required this.onShowLinks,
    required this.onLoadCourse,
    required this.onRoute,
  });
  final BikeMeta d;
  final ValueChanged<String> onShow;
  final VoidCallback onShowLinks;
  final void Function(List<String>) onLoadCourse;
  final VoidCallback onRoute;
  @override
  State<_SectionsTab> createState() => _SectionsTabState();
}

class _SectionsTabState extends State<_SectionsTab> {
  PlanKey plan = _lastPlan;
  bool linksOpen = false;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final d = widget.d;
    final centers = centersInOrder(d);
    final sections = sectionsInOrder(d);
    final name = {for (final c in centers) c.id: c.name};
    final def = plans.firstWhere(
      (p) => p.$1 == plan,
      orElse: () => plans.first,
    );
    final legs = def.$3 > 1 ? splitDays(d, def.$3) : const <DayLeg>[];
    final sum = sections.fold<num>(0, (s, x) => s + x.officialKm);
    final total = sum == 0 ? d.officialKm : sum;
    final caption = OreumType.caption.copyWith(color: k.fgSubtle);
    String facLine(Map<FacKind, int> m) =>
        FacKind.values.map((f) => '${fac[f]!.$2}${m[f]}').join(' ');

    return Padding(
      padding: _pad.copyWith(top: 16),
      child: Gap(
        gap: 32,
        children: [
          PanelCard(
            title: context.t('일정 고르기'),
            right: Text(
              context.t('시속 {n}km 기준', {'n': rideKmh}),
              style: UiText.meta(k),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GridCols(
                  cols: 2,
                  gap: 8,
                  children: [
                    for (final p in plans)
                      OptionButton(
                        on: plan == p.$1,
                        onPressed: () {
                          _lastPlan = p.$1;
                          setState(() => plan = p.$1);
                        },
                        label: context.t(p.$2),
                        sub: p.$3 > 1
                            ? context.t('하루 약 {km}km', {
                                'km': (total / p.$3).round(),
                              })
                            : context.t('{n}구간', {'n': sections.length}),
                      ),
                  ],
                ),
                if (legs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      context.t(
                        '한 바퀴 공식 {km}km · 달리는 시간 약 {time} (시속 {n}km, 쉬는 시간 빼고). 공식 안내 소요 시간은 {official}이에요.',
                        {
                          'km': total,
                          'time': minToHM(rideMin(total)),
                          'n': rideKmh,
                          'official': minToHM(_officialMin),
                        },
                      ),
                      style: OreumType.caption.copyWith(color: k.fgMuted),
                    ),
                  )
                else ...[
                  const SizedBox(height: 16),
                  Semantics(
                    label: context.t('날짜별 일정'),
                    container: true,
                    child: Gap(
                      gap: 8,
                      children: [
                        for (final l in legs)
                          Container(
                            key: ValueKey('bike-leg-${l.day}'),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: k.fillWeak,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: k.line),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        context.t('{n}일차', {'n': l.day}),
                                        style: UiText.kicker(k),
                                      ),
                                    ),
                                    Text(
                                      context.t('공식 {km}km', {'km': l.km}),
                                      style: OreumType.label
                                          .weight(FontWeight.w700)
                                          .copyWith(
                                            color: k.fg,
                                            fontFeatures: tabular,
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${context.t(l.from.name)} → ${context.t(l.to.name)}',
                                  style: OreumType.body
                                      .weight(FontWeight.w600)
                                      .copyWith(color: k.fg),
                                ),
                                const SizedBox(height: 2),
                                Wrap(
                                  spacing: 8,
                                  children:
                                      [
                                            Text(
                                              context.t('약 {time}', {
                                                'time': minToHM(rideMin(l.km)),
                                              }),
                                            ),
                                            Text(
                                              '↑${l.upM}m ↓${l.downM}m (${context.t('어림')})',
                                            ),
                                            Text(facLine(l.facilities)),
                                          ]
                                          .map(
                                            (w) => DefaultTextStyle.merge(
                                              style: OreumType.caption.copyWith(
                                                color: k.fgMuted,
                                                fontFeatures: tabular,
                                              ),
                                              child: w,
                                            ),
                                          )
                                          .toList(),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  l.centerIds
                                      .map((id) => context.t(name[id] ?? id))
                                      .join(' → '),
                                  style: caption,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  OreumButton(
                    size: ButtonSize.lg,
                    block: true,
                    icon: 'plus',
                    onPressed: () => widget.onLoadCourse([
                      for (final c in centers) placeId(c.id),
                    ]),
                    child: Text(context.t('이 일정 코스빌더에 넣기')),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.t(
                      '인증센터 {n}곳을 반시계 순서로 코스 빌더에 담아요. 날짜와 숙소는 코스 빌더에서 정하세요.',
                      {'n': centers.length},
                    ),
                    style: caption,
                  ),
                ],
              ],
            ),
          ),
          Section(
            title: context.t('구간별 거리·오르막'),
            meta: context.t('공식 {km}km', {'km': total}),
            desc:
                '${context.t('줄을 누르면 지도에서 그 구간을 굵게 보여 줘요. ＋ 는 그 구간의 두 인증센터를 코스 빌더에 담아요.')} ${context.t(_elevNote)}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListCard(
                  children: [
                    for (var i = 0; i < sections.length; i++)
                      _SectionRow(
                        key: ValueKey('bike-section-${sections[i].id}'),
                        index: i,
                        s: sections[i],
                        onShow: () => widget.onShow(sections[i].id),
                        onAdd: () => widget.onLoadCourse([
                          placeId(sections[i].fromId),
                          placeId(sections[i].toId),
                        ]),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  context.t('예상 시간은 시속 {n}km로 달린 시간이에요. 쉬는 시간·바람에 따라 달라져요.', {
                    'n': rideKmh,
                  }),
                  style: caption,
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OreumTextButton(
                    onPressed: widget.onRoute,
                    label: context.t('코스 그리기에서 구간 고도 그래프 보기'),
                  ),
                ),
              ],
            ),
          ),
          if (d.links.isNotEmpty)
            Container(
              decoration: BoxDecoration(
                color: k.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: k.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InkWell(
                    onTap: () => setState(() => linksOpen = !linksOpen),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(text: '${context.t('연계 자전거길')} '),
                                  TextSpan(
                                    text: '${d.links.length}',
                                    style: UiText.meta(k),
                                  ),
                                ],
                              ),
                              style: OreumType.body
                                  .weight(FontWeight.w700)
                                  .copyWith(color: k.fg),
                            ),
                          ),
                          OreumIcon(
                            linksOpen ? 'chevron-up' : 'chevron-down',
                            size: 20,
                            color: k.fgMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (linksOpen)
                    Container(
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: k.line)),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.t(
                              '본선에 이어지는 짧은 자전거길이에요. 인증 구간은 아니에요. 길이는 노선 좌표로 잰 값이에요.',
                            ),
                            style: OreumType.caption.copyWith(color: k.fgMuted),
                          ),
                          for (final l in d.links)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      context.t(l.name),
                                      style: OreumType.label.copyWith(
                                        color: k.fg,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${l.km}km',
                                    style: OreumType.caption.copyWith(
                                      color: k.fgMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OreumTextButton(
                              onPressed: widget.onShowLinks,
                              label: context.t('지도에서 보기'),
                            ),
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
}

class _SectionRow extends StatelessWidget {
  const _SectionRow({
    super.key,
    required this.index,
    required this.s,
    required this.onShow,
    required this.onAdd,
  });
  final int index;
  final BikeSection s;
  final VoidCallback onShow, onAdd;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final muted = OreumType.caption.copyWith(
      color: k.fgMuted,
      fontFeatures: tabular,
    );
    return Row(
      children: [
        Expanded(
          child: ListRow(
            onTap: onShow,
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
            children: [
              Rank(index + 1),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${context.t(s.from)} → ${context.t(s.to)}',
                      style: OreumType.body
                          .weight(FontWeight.w600)
                          .copyWith(color: k.fg),
                    ),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        Text(
                          context.t('공식 {km}km', {'km': s.officialKm}),
                          style: OreumType.label
                              .weight(FontWeight.w700)
                              .copyWith(color: k.fg),
                        ),
                        Text(
                          context.t('노선 좌표 {km}km', {'km': s.km}),
                          style: OreumType.micro.copyWith(color: k.fgSubtle),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        Text(
                          '↑${s.upM}m ↓${s.downM}m · ${context.t('최고 {m}m', {'m': s.topM})} (${context.t('어림')})',
                          style: muted,
                        ),
                        Text(
                          context.t('약 {time}', {
                            'time': minToHM(rideMin(s.officialKm)),
                          }),
                          style: muted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        for (final f in FacKind.values)
                          OreumTag(
                            '${fac[f]!.$2}${context.t(fac[f]!.$1)} ${s.facilities[f] ?? 0}',
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: OreumIconButton(
            icon: 'plus',
            label: context.t('{from} → {to} 구간 코스빌더에 넣기', {
              'from': context.t(s.from),
              'to': context.t(s.to),
            }),
            background: k.fill,
            color: k.fg,
            onPressed: onAdd,
          ),
        ),
      ],
    );
  }
}

/* ── 인증 탭 (앱 디지털 스탬프) ── */
class _StampTab extends ConsumerStatefulWidget {
  const _StampTab({required this.d, required this.onInfo});
  final BikeMeta d;
  final VoidCallback onInfo;
  @override
  ConsumerState<_StampTab> createState() => StampTabState();
}

/// already: 이미 찍은 인증센터라 서버가 그때 스탬프를 돌려줌 (HTTP 200).
class StampResult {
  const StampResult({
    required this.ok,
    this.message,
    this.stamp,
    this.checks,
    this.already = false,
  });
  final bool ok;
  final String? message;
  final LocalStamp? stamp;
  final List<Check>? checks;
  final bool already;
}

class StampTabState extends ConsumerState<_StampTab> {
  late final ApiClient api = ref.read(apiClientProvider);
  late final nickCtl = TextEditingController(text: nickname);
  late String nickname = challengeNick(ref.read(peakNickProvider).value);
  late String nick = challengeNick(nickname);
  late List<LocalStamp> local = loadLocalStamps(
    ref.read(sharedPreferencesProvider),
  );
  late final Fetch<List<BikeHallEntry>> hall;
  Fetch<List<LocalStamp>>? server;
  Timer? _debounce;
  final ck = CheckinController();
  bool demo = false, submitting = false, agreed = false, picked = false;
  late String centerId;
  ({String id, int m})? near;
  StampResult? result;
  String? error;
  int more = 10;
  GeoPos? _seenPos;

  List<BikeCenter> get centers => centersInOrder(widget.d);
  String get who => challengeNick(nickname);

  @override
  void initState() {
    super.initState();
    centerId = centers.isNotEmpty ? centers.first.id : '';
    hall = Fetch(() async => BikeHallEntry.list(await api.get('/bike/hall')))
      ..addListener(_rebuild);
    _loadServer();
    ck.addListener(_onPos);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _loadServer() {
    server?.dispose();
    server = null;
    final n = nick;
    if (n.isEmpty) return;
    server = Fetch(() async {
      final d = await api.get('/bike/stamps', query: {'nickname': n});
      return [
        for (final m in (d is List ? d : const [])) ?LocalStamp.fromJson(m),
      ];
    })..addListener(_onServer);
  }

  void _onServer() {
    final xs = server?.data;
    if (xs != null && xs.isNotEmpty) {
      local = mirrorStamps(local, xs, ref.read(sharedPreferencesProvider));
    }
    _autoPick();
    _rebuild();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    server?.dispose();
    hall.dispose();
    ck.removeListener(_onPos);
    ck.dispose();
    nickCtl.dispose();
    super.dispose();
  }

  void onNickname(String v) {
    setState(() => nickname = v);
    ref.read(peakNickProvider).set(v);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      nick = who;
      _loadServer();
      setState(() {});
    });
  }

  List<LocalStamp> get mine => who.isEmpty
      ? const []
      : mergeStamps(server?.data ?? const [], local, who);
  Map<String, LocalStamp> get best => bestByCenter(mine);
  bool isGot(String id) {
    final s = best[id];
    return s != null && collected(s.status);
  }

  /// 처음에는 아직 못 모은 첫 센터를 고른다 (직접 고르거나 위치를 재기 전까지만).
  void _autoPick() {
    if (picked || ck.pos != null) return;
    for (final c in centers) {
      if (!isGot(c.id)) {
        centerId = c.id;
        return;
      }
    }
  }

  /// 현장에서 위치를 재면 가장 가까운 인증센터를 미리 고른다.
  void _onPos() {
    final p = ck.pos;
    if (p == null || identical(p, _seenPos)) return;
    _seenPos = p;
    if (p.demo) return;
    final n = nearestCenter(centers, p.lat, p.lon);
    if (n == null) return;
    picked = true;
    setState(() {
      near = (id: n.center.id, m: n.m);
      centerId = n.center.id;
    });
  }

  BikeCenter? get center {
    for (final c in centers) {
      if (c.id == centerId) return c;
    }
    return centers.isEmpty ? null : centers.first;
  }

  void pick(String id) {
    picked = true;
    setState(() {
      centerId = id;
      result = null;
      error = null;
    });
    if (demo) ck.reset();
  }

  void toggleDemo(bool on) {
    ck.reset();
    setState(() {
      demo = on;
      near = null;
      result = null;
      error = null;
    });
  }

  String centerName(String id, String fallback) {
    for (final c in centers) {
      if (c.id == id) return context.t(c.name);
    }
    return fallback;
  }

  Future<void> submit() async {
    setState(() {
      error = null;
      result = null;
    });
    final name = who;
    final c = center;
    final pos = ck.pos;
    if (name.isEmpty) {
      setState(() => error = context.t('위 「이름」 칸에 닉네임을 넣어 주세요.'));
      return;
    }
    if (pos == null || c == null) {
      setState(() => error = context.t('먼저 현재 위치를 측정하세요.'));
      return;
    }
    if (!pos.demo &&
        DateTime.now().millisecondsSinceEpoch - pos.time >
            const Duration(minutes: 2).inMilliseconds) {
      setState(
        () => error = context.t('위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.'),
      );
      return;
    }
    if (!agreed) {
      setState(() => error = context.t('전송 동의를 확인해 주세요.'));
      return;
    }
    setState(() => submitting = true);
    picked = true;
    try {
      final body = <String, Object?>{
        'nickname': name,
        'centerId': c.id,
        'lat': pos.lat,
        'lon': pos.lon,
        'accuracy': pos.accuracy,
        // 가상 위치의 고도는 지어낸 값이라 보내지 않는다
        'altitude': pos.demo ? null : pos.altitude,
        'gpsTime': pos.time,
        'exif': ck.exif?.toJson(),
        'demo': demo,
        if (ck.photo != null) 'photo': ck.photo!.dataUrl,
      };
      // BikeHub.tsx: a plain fetch — the stamp's author is the owner cookie,
      // the member token is not sent (postOutcome).
      final o = await postOutcome(api, '/bike/stamps', body);
      if (!mounted) return;
      final s = LocalStamp.fromJson(o.data);
      if (o.ok && s != null) {
        final got = {
          for (final x in centers)
            if (isGot(x.id)) x.id,
        };
        setState(() {
          result = StampResult(
            ok: true,
            stamp: s,
            checks: s.checks,
            already: o.message != null,
          );
          local = mirrorStamps(local, [s], ref.read(sharedPreferencesProvider));
        });
        ck.reset();
        if (demo) {
          final have = {...got, s.centerId};
          for (final x in centers) {
            if (!have.contains(x.id)) {
              setState(() => centerId = x.id);
              break;
            }
          }
        }
        server?.reload();
        hall.reload();
      } else {
        setState(
          () => result = StampResult(
            ok: false,
            message: o.message,
            stamp: s,
            checks: s?.checks,
          ),
        );
      }
    } on ApiException {
      if (mounted) setState(() => error = context.t('서버에 연결하지 못했습니다.'));
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = server;
    return s == null
        ? _build(context)
        : ListenableBuilder(listenable: s, builder: (c, _) => _build(c));
  }

  Widget _build(BuildContext context) {
    final k = context.tokens;
    final d = widget.d;
    final total = d.total == 0 ? centers.length : d.total;
    final mineList = mine;
    final bestMap = bestByCenter(mineList);
    final got = centers.where((c) => isGot(c.id)).toList();
    final done = got.length;
    BikeHallEntry? me;
    if (who.isNotEmpty) {
      for (final h in hall.data ?? const <BikeHallEntry>[]) {
        if (h.nickname == who) me = h;
      }
    }
    final c = center;
    final point = c == null
        ? null
        : centerPoint(
            c,
            d,
            context.t('{name} 인증센터', {'name': context.t(c.name)}),
          );
    final caption = OreumType.caption.copyWith(color: k.fgSubtle);
    final gotStamps = [for (final x in got) ?bestMap[x.id]];
    final dates = gotStamps.map((x) => x.submittedAt).toList()..sort();
    final firstAt = (me?.firstAt.isNotEmpty ?? false)
        ? me!.firstAt
        : (dates.isEmpty ? '' : dates.first);
    final lastAt = (me?.lastAt.isNotEmpty ?? false)
        ? me!.lastAt
        : (dates.isEmpty ? '' : dates.last);
    final days =
        me?.days ??
        (firstAt.isNotEmpty && lastAt.isNotEmpty
            ? daysBetween(firstAt, lastAt)
            : 1);
    final demoAny = gotStamps.any((x) => x.demo || x.status == CertStatus.demo);
    final srv = server;

    final intro = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Kicker(context.t('앱 디지털 스탬프')),
        const SizedBox(height: 4),
        Text(context.t('제주환상종주 스탬프 투어'), style: UiText.sectionTitle(k)),
        const SizedBox(height: 4),
        Text(
          context.t('인증센터 {n}곳에서 현재 위치로 스탬프를 모아요. 사진은 선택이에요.', {'n': total}),
          style: OreumType.label.copyWith(color: k.fgMuted),
        ),
        const SizedBox(height: 16),
        ChNote(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.t(
                  '이 스탬프는 앱 안의 기록입니다. 공식 제주환상종주 인증은 인증센터 빨간 무인부스 도장(종이 인증수첩) 또는 자전거행복나눔 앱 사이버인증으로 하고, 완주 스티커는 용두암 관광안내소(064-728-3918)·제주공항 1층 GATE 1 종주인증센터에서 받습니다.',
                ),
              ),
              OreumTextButton(
                onPressed: widget.onInfo,
                label: context.t('공식 인증 방법 보기'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        NickField(controller: nickCtl, onChanged: onNickname),
        const SizedBox(height: 4),
        Text(
          context.t('0 to 1947 챌린지와 같은 이름을 써요. 이 브라우저에 기억돼요.'),
          style: caption,
        ),
      ],
    );

    final passport = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(context.t('스탬프 여권'), style: UiText.sectionTitle(k)),
            ),
            Text(
              '$done / $total',
              style: OreumType.bodyLg
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg, fontFeatures: tabular),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Semantics(
          label: context.t('모은 스탬프'),
          value: '$done / $total',
          child: ProgressBar(math.min(1, done / math.max(1, total))),
        ),
        if (who.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(context.t('이름을 넣으면 내 스탬프가 여권에 보여요.'), style: caption),
          ),
        if (nick.isNotEmpty && srv != null && srv.loading)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                const Spinner(),
                const SizedBox(width: 8),
                Text(context.t('불러오는 중…'), style: caption),
              ],
            ),
          ),
        if (nick.isNotEmpty && srv?.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              context.t('서버 기록을 불러오지 못해 이 브라우저에 남은 기록만 보여요.'),
              style: OreumType.caption.copyWith(color: k.fgMuted),
            ),
          ),
        const SizedBox(height: 12),
        GridCols(
          key: const ValueKey('bike-passport'),
          cols: 2,
          gap: 8,
          children: [
            for (final x in centers)
              _PassportCell(
                key: ValueKey('passport-${x.id}'),
                center: x,
                stamp: bestMap[x.id],
                on: x.id == centerId,
                onTap: () => pick(x.id),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(context.t('칸을 누르면 그 인증센터에서 스탬프를 찍을 준비를 해요.'), style: caption),
        if (who.isNotEmpty && done >= total)
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: k.fillWeak,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: k.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Kicker(context.t('앱 디지털 스탬프')),
                    if (demoAny)
                      OreumBadge(context.t('체험'), tone: BadgeTone.purple),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    OreumIcon('trophy', size: 24, color: k.success),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.t('제주환상종주 완주'),
                        style: OreumType.headline
                            .weight(FontWeight.w700)
                            .copyWith(color: k.fg),
                      ),
                    ),
                  ],
                ),
                Text(
                  '$who${firstAt.isNotEmpty ? ' · ${firstAt.substring(0, math.min(10, firstAt.length))} ~ ${lastAt.substring(0, math.min(10, lastAt.length))} · ${context.t('{n}일', {'n': days})}' : ''}',
                  style: OreumType.label.copyWith(color: k.fgMuted),
                ),
                Text(
                  me?.completionNo != null
                      ? context.t('완주 번호 {no}', {'no': me!.completionNo})
                      : context.t('완주 번호는 서버 기록이 확인되면 보여요.'),
                  style: caption,
                ),
                const SizedBox(height: 8),
                Text(
                  context.t(
                    '공식 완주 스티커는 종이 인증수첩의 도장 10개, 또는 수첩과 사이버인증 기록을 함께 보여 주고 받아요.',
                  ),
                  style: OreumType.caption.copyWith(color: k.fgMuted),
                ),
              ],
            ),
          ),
      ],
    );

    final r = result;
    final stampForm = Gap(
      children: [
        Text(context.t('스탬프 찍기'), style: UiText.sectionTitle(k)),
        OreumSelect<String>(
          label: context.t('인증센터'),
          value: c?.id ?? '',
          options: [
            for (final x in centers)
              SelectOption(
                x.id,
                '${x.order}. ${context.t(x.name)}${isGot(x.id) ? ' ✓' : ''}',
              ),
          ],
          onChanged: pick,
        ),
        if (near != null && !demo)
          Text(
            near!.id == centerId
                ? context.t('가장 가까운 인증센터를 골랐어요: {name} · {d}', {
                    'name': centerName(near!.id, near!.id),
                    'd': distLabel(near!.m),
                  })
                : context.t('가장 가까운 인증센터는 따로 있어요: {name} · {d}', {
                    'name': centerName(near!.id, near!.id),
                    'd': distLabel(near!.m),
                  }),
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChCheck(
              value: demo,
              onChanged: toggleDemo,
              label: context.t('집에서 시험하기 (가상 위치)'),
            ),
            if (demo)
              Text(context.t('가상 위치로 찍은 스탬프는 「체험」으로 표시돼요.'), style: caption),
          ],
        ),
        CheckinBox(
          ck: ck,
          point: point,
          demo: demo,
          hideAltitude: true,
          title: context.t('인증센터 위치'),
          photoTitle: context.t('사진 (선택)'),
          photoHint: context.t('사진은 없어도 돼요. 찍는다면 빨간 인증부스나 센터 표지판이 보이게 찍어 주세요.'),
        ),
        ConsentCheck(
          value: agreed,
          onChanged: (v) => setState(() => agreed = v),
        ),
        if (error != null) ChError(error!),
        OreumButton(
          size: ButtonSize.lg,
          block: true,
          onPressed: submitting || point == null ? null : submit,
          child: submitting
              ? busyLabel(context, context.t('확인 중…'))
              : Text(context.t('스탬프 찍기')),
        ),
        Text(
          context.t('반경 {r}m 안이면 바로 찍히고, {rr}m 안이면 검토로 넘어가요.', {
            'r': d.radius,
            'rr': d.reviewRadius,
          }),
          style: caption,
        ),
        if (r != null)
          Semantics(
            liveRegion: true,
            child: Gap(
              gap: 12,
              children: [
                ChCardHead(
                  title: context.t('스탬프 결과'),
                  badge: r.stamp == null
                      ? null
                      : OreumBadge(
                          context.t(stampStatus[r.stamp!.status]!.$2),
                          tone: stampStatus[r.stamp!.status]!.$1,
                        ),
                ),
                if (!r.ok) ChError(context.t(r.message ?? '스탬프를 찍지 못했습니다')),
                if (r.ok && r.already)
                  ChNote(
                    child: Text(
                      context.t(
                        '이미 스탬프를 찍은 인증센터예요. 새로 찍지 않고 그때 찍은 스탬프를 보여 드려요.',
                      ),
                    ),
                  ),
                if (r.ok && r.stamp != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: k.fillWeak,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: k.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Kicker(context.t('앱 디지털 스탬프')),
                        const SizedBox(height: 4),
                        Text(
                          context.t('{name} 인증센터', {
                            'name': centerName(
                              r.stamp!.centerId,
                              r.stamp!.centerName,
                            ),
                          }),
                          style: OreumType.headline
                              .weight(FontWeight.w700)
                              .copyWith(color: k.fg),
                        ),
                        Text(
                          '${r.stamp!.nickname} · ${r.stamp!.submittedAt}',
                          style: OreumType.label.copyWith(color: k.fgMuted),
                        ),
                        Text(
                          context.t('번호 {no} · 지점까지 {m}m', {
                            'no': r.stamp!.certNo,
                            'm': r.stamp!.distanceM ?? '',
                          }),
                          style: caption.copyWith(fontFeatures: tabular),
                        ),
                        if (r.stamp!.status == CertStatus.review)
                          Text(
                            context.t('일부 항목이 기준에 못 미쳐 검토 후 확정됩니다.'),
                            style: OreumType.caption.copyWith(color: k.warning),
                          ),
                      ],
                    ),
                  ),
                if (r.checks != null && r.checks!.isNotEmpty)
                  CheckList(checks: r.checks!),
              ],
            ),
          ),
      ],
    );

    final myStamps = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChSectionTitle(
          who.isNotEmpty
              ? context.t('{name}의 스탬프', {'name': who})
              : context.t('내 스탬프'),
        ),
        if (who.isEmpty)
          ChNote(
            icon: 'user',
            child: Text(context.t('이름을 넣으면 내 스탬프가 여권에 보여요.')),
          )
        else if (mineList.isEmpty)
          Text(
            context.t('아직 찍은 스탬프가 없어요.'),
            style: OreumType.label.copyWith(color: k.fgSubtle),
          )
        else ...[
          ListCard(
            children: [
              for (final s in mineList.take(more))
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      if (apiUrl(api, s.photoUrl) != null)
                        ApiPhoto(
                          url: apiUrl(api, s.photoUrl),
                          width: 44,
                          height: 44,
                          radius: 8,
                          alt: context.t('{name} 스탬프 사진', {
                            'name': centerName(s.centerId, s.centerName),
                          }),
                        )
                      else
                        Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: k.fill,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: OreumIcon('flag', size: 20, color: k.fgSubtle),
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              centerName(s.centerId, s.centerName),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: OreumType.body
                                  .weight(FontWeight.w600)
                                  .copyWith(color: k.fg),
                            ),
                            Text(
                              '${s.submittedAt}${s.certNo.isNotEmpty ? ' · ${s.certNo}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: caption.copyWith(fontFeatures: tabular),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OreumBadge(
                        context.t(stampStatus[s.status]!.$2),
                        tone: stampStatus[s.status]!.$1,
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (mineList.length > more)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: OreumButton(
                variant: ButtonVariant.secondary,
                size: ButtonSize.lg,
                block: true,
                onPressed: () => setState(() => more += 10),
                child: Text(
                  context.t('더 보기(남은 {n}개)', {'n': mineList.length - more}),
                ),
              ),
            ),
        ],
      ],
    );

    final hallRows = hall.data ?? const <BikeHallEntry>[];
    final hallView = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.t('명예의 전당'), style: UiText.sectionTitle(k)),
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 16),
          child: Text(
            context.t('닉네임별로 모은 인증센터 수예요. 완주한 사람이 먼저, 같은 수면 짧은 기간 순이에요.'),
            style: UiText.desc(k),
          ),
        ),
        if (hall.loading && hall.data == null)
          Row(
            children: [
              const Spinner(),
              const SizedBox(width: 8),
              Text(context.t('불러오는 중…'), style: caption),
            ],
          )
        else if (hall.error != null)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${context.t('명예의 전당을 불러오지 못했습니다')} ',
                style: OreumType.label.copyWith(color: k.fgMuted),
              ),
              TextButton(
                onPressed: hall.reload,
                child: Text(context.t('다시 시도')),
              ),
            ],
          )
        else if (hallRows.isEmpty)
          Text(
            context.t('아직 기록이 없습니다'),
            style: OreumType.label.copyWith(color: k.fgSubtle),
          )
        else
          ListCard(
            children: [
              for (var i = 0; i < math.min(20, hallRows.length); i++)
                Container(
                  color: hallRows[i].nickname == who ? k.primaryWeak : null,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Rank(i + 1),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    hallRows[i].nickname,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: OreumType.body
                                        .weight(FontWeight.w600)
                                        .copyWith(color: k.fg),
                                  ),
                                ),
                                if (hallRows[i].completed) ...[
                                  const SizedBox(width: 6),
                                  OreumBadge(
                                    context.t('완주'),
                                    tone: BadgeTone.green,
                                  ),
                                ],
                                if (hallRows[i].demo) ...[
                                  const SizedBox(width: 6),
                                  OreumBadge(
                                    context.t('체험'),
                                    tone: BadgeTone.purple,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 6),
                            ProgressBar(
                              math.min(
                                1,
                                hallRows[i].count /
                                    math.max(1, hallRows[i].total),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${hallRows[i].count} / ${hallRows[i].total} · ${context.t('{n}일', {'n': hallRows[i].days})}'
                              '${hallRows[i].completionNo != null ? ' · ${hallRows[i].completionNo}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: OreumType.caption.copyWith(
                                color: k.fgMuted,
                                fontFeatures: tabular,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );

    return Padding(
      padding: _pad.copyWith(top: 20),
      child: Gap(
        gap: 40,
        children: [intro, passport, stampForm, myStamps, hallView],
      ),
    );
  }
}

class _PassportCell extends StatelessWidget {
  const _PassportCell({
    super.key,
    required this.center,
    required this.stamp,
    required this.on,
    required this.onTap,
  });
  final BikeCenter center;
  final LocalStamp? stamp;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final s = stamp;
    final ok = s != null && collected(s.status);
    final state = s != null
        ? '${context.t(stampStatus[s.status]!.$2)} · ${_mmdd(s.submittedAt)}'
        : context.t('아직');
    return Semantics(
      button: true,
      selected: on,
      label: '${center.order}. ${context.t(center.name)} — $state',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        builder: (_, st) => Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: on ? k.primaryWeak : (st.hovered ? k.fillWeak : k.surface),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: on ? k.primary : k.line,
              width: on ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ok
                          ? k.success
                          : (s != null ? k.warningWeak : k.fill),
                    ),
                    child: ok
                        ? OreumIcon(
                            'check',
                            size: 16,
                            color: k.surface,
                            strokeWidth: 2.6,
                          )
                        : Text(
                            '${center.order}',
                            style: OreumType.caption
                                .weight(FontWeight.w700)
                                .copyWith(
                                  color: s != null ? k.warning : k.fgSubtle,
                                  fontFeatures: tabular,
                                ),
                          ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OreumType.micro
                          .weight(ok ? FontWeight.w500 : FontWeight.w400)
                          .copyWith(
                            color: ok
                                ? k.success
                                : (s != null ? k.warning : k.fgSubtle),
                            fontFeatures: tabular,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                context.t(center.name),
                style: OreumType.label
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fg, height: 1.375),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/* ── 정보 탭 ── */
class _InfoTab extends StatefulWidget {
  const _InfoTab({required this.d});
  final BikeMeta d;
  @override
  State<_InfoTab> createState() => _InfoTabState();
}

class _InfoTabState extends State<_InfoTab> {
  String kind = 'rental';
  int page = 0;
  static const _spotPage = 5;

  Widget _tel(String n) => Builder(
    builder: (context) => InkWell(
      onTap: () =>
          openLink(context, 'tel:${n.replaceAll(RegExp(r'[^0-9]'), '')}'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Align(
          widthFactor: 1,
          alignment: Alignment.centerLeft,
          child: Text(
            n,
            style: OreumType.label
                .weight(FontWeight.w600)
                .copyWith(
                  color: context.tokens.textPrimary,
                  fontFeatures: tabular,
                ),
          ),
        ),
      ),
    ),
  );

  Widget _row(BuildContext context, String title, Widget body, {String? icon}) {
    final k = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                OreumIcon(icon, size: 16, color: k.fgSubtle),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  title,
                  style: OreumType.label
                      .weight(FontWeight.w700)
                      .copyWith(color: k.fg),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          DefaultTextStyle.merge(
            style: OreumType.label.copyWith(color: k.fgMuted, height: 1.625),
            child: body,
          ),
        ],
      ),
    );
  }

  Widget _rows(BuildContext context, List<Widget> rows) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, color: k.line),
          rows[i],
        ],
      ],
    );
  }

  Widget _link(BuildContext context, String label) {
    final k = context.tokens;
    return InkWell(
      onTap: () => openLink(context, _bikeGoKr),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                style: OreumType.label
                    .weight(FontWeight.w600)
                    .copyWith(color: k.textPrimary),
              ),
            ),
            const SizedBox(width: 4),
            Semantics(
              label: context.t('새 창'),
              child: OreumIcon('external-link', size: 14, color: k.textPrimary),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final d = widget.d;
    final sm = MediaQuery.sizeOf(context).width >= 640;
    final spots = kind == 'rental' ? d.rentals : d.storage;
    final pages = math.max(1, (spots.length / _spotPage).ceil());
    final pg = math.min(page, pages - 1);
    final rentalAsOf =
        d.rentals.map((r) => r.asOf).whereType<String>().firstOrNull ?? '';
    final rentalTel =
        d.rentals.map((r) => r.phone).whereType<String>().firstOrNull ?? '';
    final storageAsOf =
        d.storage.map((r) => r.asOf).whereType<String>().firstOrNull ?? '';
    final atCenters = d.storage.where((s) => s.centerM <= 300).length;
    final caption = OreumType.caption.copyWith(color: k.fgMuted);
    final src = d.source;
    final spotsSrc = d.spotsSource;

    return Padding(
      padding: _pad.copyWith(top: 16),
      child: Gap(
        gap: 24,
        children: [
          PanelCard(
            title: context.t('개요'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LineGrid(
                  cols: sm ? 4 : 2,
                  children: [
                    ChStat(
                      label: context.t('공식 거리'),
                      value: '${d.officialKm}km',
                    ),
                    ChStat(
                      label: context.t('인증센터'),
                      value: context.t('{n}곳', {'n': d.centers.length}),
                    ),
                    ChStat(label: context.t('개통'), value: _opened),
                    ChStat(
                      label: context.t('공식 소요 시간'),
                      value: minToHM(_officialMin),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _rows(context, [
                  _row(
                    context,
                    context.t('이름'),
                    Text(
                      context.t(
                        '공식 이름은 「제주환상자전거길」이에요. 환상(環狀)은 고리 모양이라는 뜻이에요. 영어 이름은 Jeju Circular Bicycle Path이고, Jeju Fantasy Bicycle Path로도 불려요.',
                      ),
                    ),
                  ),
                  _row(
                    context,
                    context.t('도는 방향'),
                    Text(
                      context.t(
                        '반시계 방향(용두암 → 다락쉼터 → … → 함덕서우봉해변 → 용두암)을 권해요. 바다 쪽 차로로 달리고, 해안도로와 일주도로가 만나는 곳을 덜 건너요. 방향이 정해져 있지는 않아요.',
                      ),
                    ),
                  ),
                  _row(
                    context,
                    context.t('출발·도착'),
                    Text(
                      context.t('용두암 인증센터예요. 제주공항에서 약 4.6km, 자전거로 20분쯤이에요.'),
                    ),
                  ),
                ]),
              ],
            ),
          ),
          PanelCard(
            title: context.t('공식 제주환상종주 인증'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.t(
                    '행정안전부 국토종주 자전거길 인증제의 제주 노선 인증이에요. 이 앱의 스탬프와는 별개예요.',
                  ),
                  style: caption,
                ),
                const SizedBox(height: 12),
                _rows(context, [
                  _row(
                    context,
                    context.t('인증수첩'),
                    Text(
                      context.t(
                        '4,000원 · 전국 노선 공용 한 권이에요. 제주에서는 제주공항 1층 GATE 1(수첩판매처·종주인증센터)에서 사고, 우리강이용도우미 누리집에서도 살 수 있어요. 1인 1수첩이라 현장에서 살 때 신분증이 필요해요.',
                      ),
                    ),
                  ),
                  _row(
                    context,
                    context.t('도장'),
                    Text(
                      context.t(
                        '인증센터마다 있는 빨간 무인 인증부스에서 수첩에 직접 찍어요. 24시간 찍을 수 있고, 10곳 가운데 용두암만 사람이 있는 센터예요. 10곳 도장이 모두 있어야 해요.',
                      ),
                    ),
                  ),
                  _row(
                    context,
                    context.t('완주 스티커'),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.t(
                            '무료예요. 용두암 관광안내소나 제주공항 1층 GATE 1 종주인증센터에서 받아요. 제주 노선만으로 받는 메달은 없어요.',
                          ),
                        ),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('${context.t('용두암 관광안내소')} '),
                            _tel('064-728-3918'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  _row(
                    context,
                    context.t('사이버인증'),
                    Text(
                      context.t(
                        '자전거행복나눔 앱에서 인증센터 약 40m 안에 들어가면 GPS로 자동 인증되고, 부스의 QR 코드로도 찍을 수 있어요. 종이 수첩이 있어야 하고, 스티커를 받을 때도 수첩과 사이버 기록을 함께 보여 줘요. 기록 반영에 1~3주 걸릴 수 있어요.',
                      ),
                    ),
                  ),
                  _row(
                    context,
                    context.t('문의'),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('${context.t('인증수첩 (우리강이용도우미)')} '),
                            _tel('1577-4359'),
                          ],
                        ),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('${context.t('누리집·사이버인증')} '),
                            _tel('1522-8643'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                ChNote(
                  icon: 'alert',
                  child: Text(
                    context.t(
                      '제주공항 데스크가 닫혀 있었다는 2026년 8월 이용 후기가 있어요. 가기 전에 운영 여부를 확인하세요.',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _link(context, '${context.t('국토종주 자전거길 누리집')} (bike.go.kr)'),
              ],
            ),
          ),
          PanelCard(
            title: context.t('대여소·보관소'),
            right: Pager(
              index: pg,
              total: pages,
              onChanged: (i) => setState(() => page = i),
              prevLabel: context.t('이전'),
              nextLabel: context.t('다음'),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Segmented<String>(
                  value: kind,
                  options: [
                    SelectOption(
                      'rental',
                      '${context.t('공공 대여소')} ${d.rentals.length}',
                    ),
                    SelectOption(
                      'storage',
                      '${context.t('보관소')} ${d.storage.length}',
                    ),
                  ],
                  onChanged: (v) => setState(() {
                    kind = v;
                    page = 0;
                  }),
                ),
                const SizedBox(height: 12),
                Text(
                  kind == 'rental'
                      ? '${context.t('제주시 무료 공공자전거 무인대여소예요.')} ${context.t('기준일 {d} · 운영 여부는 제주시청({tel})에 확인', {'d': rentalAsOf, 'tel': rentalTel})}. ${context.t('2024년 11월 도의회에서 공공자전거 상당수가 분실·고장 상태라는 지적이 있었어요.')}'
                      : '${context.t('서귀포시 자전거 보관소예요. 기준일 {d}.', {'d': storageAsOf})} ${context.t('그중 {n}곳은 인증센터 거치대이고 공기주입기가 있어요.', {'n': atCenters})}',
                  style: caption,
                ),
                const SizedBox(height: 12),
                if (spots.isEmpty)
                  Text(
                    context.t('자료가 없습니다'),
                    style: OreumType.label.copyWith(color: k.fgSubtle),
                  )
                else
                  ListCard(
                    children: [
                      for (final s
                          in spots.skip(pg * _spotPage).take(_spotPage))
                        _SpotRow(s: s, tel: _tel),
                    ],
                  ),
                const SizedBox(height: 12),
                ChNote(
                  child: Text(
                    context.t(
                      '공항·용두암 주변에 사설 대여점이 많아요. 하루 일반 자전거 약 2~4만 원, 전기자전거 약 4~6만 원이에요(2026 여행 글 기준). 대여점에서 인증수첩을 팔기도 하지만 도장 인증은 못 해요.',
                    ),
                  ),
                ),
              ],
            ),
          ),
          PanelCard(
            title: context.t('라이더 팁'),
            child: _rows(context, [
              _row(
                context,
                context.t('바람'),
                Text(
                  context.t(
                    '겨울 북서풍이 아주 세요. 봄·가을이 가장 좋아요. 그날 바람을 보고 도는 방향을 정하는 라이더가 많고, 맞바람 구간에는 쉴 곳을 미리 정해 두세요. 돌풍에 넘어지니 자전거는 벽 쪽에 세워요.',
                  ),
                ),
                icon: 'wind',
              ),
              _row(
                context,
                context.t('일정 예'),
                Text(
                  context.t(
                    '1박2일은 약 120km·114km, 2박3일은 약 75km·95km·64km예요. 3박4일은 하루 60km 아래로 달리고 우도 한 바퀴(약 16km, 인증 노선 아님)를 더하기도 해요. 숙박 후보(공식 누적 거리): 송악산·모슬포 77km · 서귀포 107~121km · 표선 149km · 성산 171km.',
                  ),
                ),
                icon: 'calendar',
              ),
              _row(
                context,
                context.t('지형'),
                Text(
                  context.t(
                    '대부분 평탄한 해안길이에요. 한림→대정, 서귀포→표선, 표선→성산에는 오르내림이 있어요. 남원–김녕 약 60km는 바다 바로 옆이라 경치가 좋고, 처음이라면 김녕→표선 구간을 권해요(비짓제주).',
                  ),
                ),
                icon: 'mountain',
              ),
              _row(
                context,
                context.t('주의 구간'),
                Text(
                  context.t(
                    '사라봉–용두암–하귀2리, 법환–정방폭포는 차가 많아요. 귀덕–대정 해안도로에는 인증센터가 없어 일주도로로 돌아가도 돼요. 2026년 6월 함덕→용두암 화북 공사 구간에 모래·진흙이 있어 넘어진 사례가 있어요.',
                  ),
                ),
                icon: 'alert',
              ),
              _row(
                context,
                context.t('배로 가기'),
                Text(
                  context.t(
                    '자전거는 아래층 차량 갑판에 실어요. 목포·완도·진도·사천(삼천포)에서 배가 다녀요. 자전거 요금과 싣는 방법은 선사마다 달라 미리 확인하세요.',
                  ),
                ),
                icon: 'navigation',
              ),
              _row(
                context,
                context.t('비행기로 가기'),
                Text(
                  context.t(
                    '국내선은 대개 포장한 자전거를 위탁 수하물로 받지만, 항공사마다 조건이 달라 미리 확인하세요.',
                  ),
                ),
                icon: 'globe',
              ),
            ]),
          ),
          ChNote(
            icon: 'phone',
            iconColor: k.danger,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${context.t('응급·안전')} ',
                  style: TextStyle(fontWeight: FontWeight.w600, color: k.fg),
                ),
                Text('${context.t('사고·응급')} '),
                _tel('119'),
                Text(' · ${context.t('해경')} '),
                _tel('122'),
              ],
            ),
          ),
          PanelCard(
            title: context.t('데이터 출처·기준일'),
            child: DefaultTextStyle.merge(
              style: caption,
              child: Gap(
                gap: 8,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: context.t('${src['title'] ?? ''}'),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: k.fg,
                          ),
                        ),
                        TextSpan(
                          text:
                              ' · ${context.t('기준일 {d}', {'d': src['asOf'] ?? ''})}\n',
                        ),
                        TextSpan(text: context.t('노선·인증센터 10곳·화장실·급수대·공기주입기')),
                      ],
                    ),
                  ),
                  Text(
                    spotsSrc != null
                        ? context.t('${spotsSrc['rentals'] ?? ''}')
                        : context.t('공공데이터포털 전국자전거대여소표준데이터 (기준일 {d})', {
                            'd': rentalAsOf,
                          }),
                  ),
                  Text(
                    spotsSrc != null
                        ? context.t('${spotsSrc['storage'] ?? ''}')
                        : context.t('공공데이터포털 전국자전거보관소표준데이터 (기준일 {d})', {
                            'd': storageAsOf,
                          }),
                  ),
                  Text(context.t(_elevNote)),
                  Text(
                    context.t(
                      '구간 거리·소요 시간·주의 구간·인증 제도·문의 전화는 bike.go.kr(행정안전부)와 riverguide.go.kr(우리강이용도우미) 안내를 따랐어요 (2026-11 확인).',
                    ),
                  ),
                  Text(
                    context.t(
                      '라이더 팁의 일정 예·바람·지형·배편·사설 대여 가격·이용 후기는 koreabybike.com, 비짓제주, 한국경제(2026-06), 라이더 여행 글(2026)을, 공공자전거 상태는 뉴스서울(2024-11) 보도를 참고했어요.',
                    ),
                  ),
                  _link(context, 'bike.go.kr'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotRow extends StatelessWidget {
  const _SpotRow({required this.s, required this.tel});
  final BikeSpot s;
  final Widget Function(String) tel;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final caption = OreumType.caption.copyWith(color: k.fgSubtle);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.t(s.name),
            style: OreumType.body.weight(FontWeight.w600).copyWith(color: k.fg),
          ),
          Bilingual(s.addr, style: caption),
          Text(
            '${context.t('노선에서 {d}', {'d': distLabel(s.offM)})} · ${context.t('가까운 인증센터 {name} {d}', {'name': context.t(s.center), 'd': distLabel(s.centerM)})}',
            style: OreumType.caption.copyWith(
              color: k.fgMuted,
              fontFeatures: tabular,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              if (s.fee != null) OreumTag(context.t(s.fee!)),
              if (s.hours != null) OreumTag(s.hours!),
              if (s.closed != null) OreumTag(context.t(s.closed!)),
              if (s.count != null)
                OreumTag(
                  s.kind == 'rental'
                      ? context.t('자전거 {n}대', {'n': s.count})
                      : context.t('거치대 {n}대', {'n': s.count}),
                ),
              if (s.air)
                OreumTag('${fac[FacKind.pump]!.$2}${context.t('공기주입기')}'),
              if (s.repair) OreumTag(context.t('수리대')),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (s.phone != null) ...[
                tel(s.phone!),
                if (s.org != null)
                  Text(' · ${context.t(s.org!)}', style: caption),
                if (s.asOf != null) Text(' · ', style: caption),
              ],
              if (s.asOf != null)
                Text(context.t('기준일 {d}', {'d': s.asOf}), style: caption),
            ],
          ),
        ],
      ),
    );
  }
}
