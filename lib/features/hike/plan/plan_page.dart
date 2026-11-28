/// 🥾 등반 플래너 (client/features/plan/PlanPage.tsx) — 조건을 넣으면 날씨·이동
/// 시간을 보고 일차별 일정을 짠다. Built inside the 한라산 hub's scroll (it does
/// not scroll on its own).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/intents.dart';
import '../../../app/menus.dart' show CertPrefill;
import '../../../core/api/api_client.dart';
import '../../../data/providers.dart';
import '../../../i18n/i18n.dart';
import '../../../models/json.dart';
import '../../../models/meta.dart';
import '../../../models/plan.dart';
import '../../../stores/reload_request.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/buttons.dart';
import '../../../ui/containers.dart';
import '../../../ui/feedback.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/inputs.dart';
import '../../../ui/modal.dart';
import '../../../ui/pressable.dart';
import '../../../ui/selection.dart';
import '../../../ui/wx_credit_widget.dart';
import '../records/records_store.dart' show hikeClock;
import '../widgets.dart';
import 'ai_explain.dart';
import 'plan_form.dart';
import 'plan_form_state.dart';
import 'route_map.dart';
import 'sticky_row.dart';
import 'step_extras.dart';
import 'timeline.dart';

/* 소개 문구 — 한국어 키 */
const _features = [
  (
    n: '날씨',
    icon: 'cloud',
    t: '날씨 보고 등반일을 잡아요',
    d: '비·바람이 센 날은 피해서 백록담 가는 날을 정해요.',
  ),
  (
    n: '하루',
    icon: 'clock',
    t: '백록담 가는 날은 하루 통째로',
    d: '오르내리는 데 9~11시간 걸려서, 그날은 다른 일정을 넣지 않아요.',
  ),
  (
    n: '한 번에',
    icon: 'map',
    t: '맛집·숙소·이동까지 같이',
    d: '코스 근처 식당과 숙소, 이동 시간을 한 화면에서 봐요.',
  ),
];

const _hikeRows = [
  (hm: '05:30', w: '성판악 · 관음사 입구', n: '일찍 출발해요.'),
  (hm: '09:30', w: '진달래밭 · 삼각봉 대피소', n: '통과 시간 제한이 있어요.'),
  (hm: '11:30', w: '백록담', n: '정상에서는 잠깐 쉬고 내려와요.'),
  (hm: '17:30', w: '하산 완료', n: '오르고 내려오는 데 9~11시간 걸려요.'),
  (hm: '저녁', w: '제주시 · 숙소', n: '저녁 먹고 푹 쉬어요. 다음 날은 가볍게 다녀요.'),
];

const _challengeRows = [
  (hm: '1일차', w: 'Zero-Peak · 올레길 (0m)', n: '도착한 날은 공항 근처 올레길을 걸어요.'),
  (
    hm: '2일차',
    w: '1947-Peak · 백록담 (1,947m)',
    n: '새벽에 올라 오후에 내려와요. 이날은 백록담만 가요.',
  ),
  (
    hm: '3일차',
    w: '600-Peak · 한라산둘레길 (600m)',
    n: '같은 날 1100-Peak · 어승생악·사라오름 (1,100m)을 묶어요.',
  ),
  (hm: '매일', w: '식사 · 숙소', n: '그날 코스 근처 맛집과 숙소를 같이 보여줘요.'),
];

String _errMsg(Object e) => e is ApiException ? e.message : '$e';

/// The planner's input and result outside the widget (App.tsx keeps HikeHub
/// mounted but hidden once opened, "한 번 연 뒤에는 입력이 남도록"). The hub
/// page is disposed when the user leaves /theme/hike (‹ 테마, account, data,
/// rules …); the next PlanPage starts from this copy.
class PlanMemory {
  PlanFormState? form;
  Plan? plan;
  int? activeDay;
  String? error;

  /// The latest generate() run — a result that lands after the page was
  /// disposed is kept only when no newer run started.
  int gen = 0;

  void clear() {
    form = null;
    plan = null;
    activeDay = null;
    error = null;
  }
}

final planMemoryProvider = Provider<PlanMemory>((ref) => PlanMemory());

class PlanPage extends ConsumerStatefulWidget {
  const PlanPage({super.key});

  @override
  ConsumerState<PlanPage> createState() => PlanPageState();
}

class PlanPageState extends ConsumerState<PlanPage> {
  late final PlanMemory _memory;
  late PlanFormState form = PlanFormState.initial(hikeClock());
  late String _seenDay = kstToday(hikeClock());
  Plan? plan;
  String? error;

  /// null = 지도 (every day).
  int? activeDay;
  int? _hl;
  bool loading =
      ReloadRequest.peek() != null || ReloadRequest.peekLoadedPlan() != null;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _memory = ref.read(planMemoryProvider);
    // After this build: loading notifies the store's listeners (the shell's
    // meta banner), which must not happen while widgets are building.
    Future.microtask(() {
      if (mounted) ref.read(metaRepositoryProvider).store.load();
    });
    final stored = ReloadRequest.takeLoadedPlan();
    if (stored != null) {
      form = form.merge(stored.form);
      plan = stored.plan;
      activeDay = null;
      loading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(appIntentsProvider).setLastPlan(stored.plan);
      });
      return;
    }
    final pending = ReloadRequest.take();
    if (pending != null) {
      form = form.merge(pending);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) generate(form);
      });
      return;
    }
    final kept = _memory.form;
    if (kept != null) {
      form = kept.rolledOver(_seenDay, hikeClock());
      plan = _memory.plan;
      activeDay = _memory.activeDay;
      error = _memory.error;
      loading = false;
    }
  }

  @override
  void dispose() {
    _memory
      ..form = form
      ..plan = plan
      ..activeDay = activeDay
      ..error = loading ? null : error;
    super.dispose();
  }

  /// generate() — validates, then POST /api/plan (120 s).
  Future<void> generate([PlanFormState? override]) async {
    final f = override ?? form;
    final invalid = f.validate();
    setState(() {
      error = invalid;
      loading = invalid == null;
    });
    if (invalid != null) return;
    final n = ++_seq;
    final g = ++_memory.gen;
    final intents = ref.read(appIntentsProvider);
    try {
      final data = await ref
          .read(apiClientProvider)
          .post('/plan', f.toRequestBody(), timeout: ApiConfig.planTimeout);
      if (!mounted) {
        // Left the hub while generating: the web's hidden hub still shows
        // the result on return.
        final p = Plan.fromJson(data);
        if (p != null && g == _memory.gen) {
          _memory
            ..plan = p
            ..activeDay = null
            ..error = null;
          intents.setLastPlan(p);
        }
        return;
      }
      if (n != _seq) return;
      final p = Plan.fromJson(data);
      if (p == null) throw ApiException('요청 실패');
      setState(() {
        plan = p;
        activeDay = null;
        _hl = null;
      });
      ref.read(appIntentsProvider).setLastPlan(p);
    } catch (e) {
      if (mounted && n == _seq) setState(() => error = _errMsg(e));
    } finally {
      if (mounted && n == _seq) setState(() => loading = false);
    }
  }

  void _setForm(PlanFormState f) => setState(() => form = f);

  void _certify(CertPrefill pre) => ref.read(appIntentsProvider).goCertify(pre);

  void _selectStep(int di, int si) => setState(() {
    activeDay = di;
    _hl = si;
  });

  Future<void> _openSave() async {
    final p = plan;
    if (p == null) return;
    final t = context.translator.fn;
    await showOreumModal<void>(
      context,
      title: t('저장'),
      size: ModalSize.sm,
      builder: (ctx) => _SaveForm(initial: p.title, onSave: _save),
    );
  }

  /// POST /api/products — members only ('로그인 후 이용해 주세요.' otherwise).
  /// Returns the error key, or null when saved.
  Future<String?> _save(String title) async {
    final p = plan;
    if (p == null) return '요청 실패';
    try {
      await ref.read(apiClientProvider).post('/products', {
        'title': title.isNotEmpty ? title : p.title,
        'plan': p.toJson(),
      }, auth: ApiAuth.required);
      ref.read(appIntentsProvider).savedChanged();
      return null;
    } catch (e) {
      return _errMsg(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(kstClockProvider.select((c) => c.today));
    if (today != _seenDay) {
      _seenDay = today;
      final next = form.rolledOver(today, hikeClock());
      if (!identical(next, form)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() => form = form.rolledOver(today, hikeClock()));
          }
        });
      }
    }
    final metaStore = ref.watch(metaRepositoryProvider).store;
    return ValueListenableBuilder(
      valueListenable: metaStore,
      builder: (context, m, _) {
        final meta = m.data;
        final p = plan;
        if (p == null) {
          return loading ? const _LoadingBox() : _empty(context, meta);
        }
        return _result(context, p, meta);
      },
    );
  }

  // ── empty state ──────────────────────────────────────────────────────

  Widget _empty(BuildContext context, Meta? meta) {
    final k = context.tokens;
    final t = context.t;
    final screen = context.screen;
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Kicker(t('등반 플래너')),
          const SizedBox(height: 4),
          Text(t('일정 입력'), style: UiText.sectionTitle(k)),
          const SizedBox(height: 4),
          Text(
            t(
              '참여 방식·기간·출발일을 넣고 「일정 조회」를 누르세요. 가고 싶은 곳과 먹고 싶은 것은 아래에서 고를 수 있어요.',
            ),
            style: UiText.desc(k),
          ),
          const SizedBox(height: 20),
          PlanForm(
            form: form,
            onChanged: _setForm,
            meta: meta,
            onSubmit: generate,
            loading: loading,
            wide: true,
          ),
          if (error != null) ...[
            const SizedBox(height: 16),
            _ErrorBox(t(error!)),
          ],
          const SizedBox(height: 48),
          Section(title: t('한라산 일정, 이런 점이 편해요'), child: _featureList(context)),
          const SizedBox(height: 48),
          Section(
            title: t('일정은 이렇게 짜여요'),
            desc: form.mode == PlanMode.hike
                ? t('새벽에 출발해 오후에 내려오는 하루 예시예요.')
                : t('고른 단계를 날마다 나눠 넣어요. 백록담 가는 날은 다른 코스를 넣지 않아요.'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: screen.sm ? 512 : double.infinity,
                    ),
                    child: Segmented<PlanMode>(
                      value: form.mode,
                      options: [
                        for (final m in planModes)
                          SelectOption(m.id, t(m.title)),
                      ],
                      onChanged: (v) => _setForm(form.copyWith(mode: v)),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _example(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _featureList(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final md = context.screen.md;
    Widget item(({String n, String icon, String t, String d}) f) => Padding(
      padding: md
          ? const EdgeInsets.symmetric(horizontal: 20, vertical: 20)
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Flex(
        direction: md ? Axis.vertical : Axis.horizontal,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconCircle(child: OreumIcon(f.icon, size: 18, color: k.fgMuted)),
          SizedBox(width: md ? 0 : 12, height: md ? 12 : 0),
          Flexible(
            fit: md ? FlexFit.loose : FlexFit.tight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Kicker(t(f.n)),
                const SizedBox(height: 2),
                Text(
                  t(f.t),
                  style: OreumType.body
                      .weight(FontWeight.w700)
                      .copyWith(color: k.fg),
                ),
                const SizedBox(height: 4),
                Text(t(f.d), style: UiText.body(k)),
              ],
            ),
          ),
        ],
      ),
    );
    final box = BoxDecoration(
      color: k.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: k.line),
    );
    if (md) {
      return Container(
        decoration: box,
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < _features.length; i++) ...[
                if (i > 0) VerticalDivider(width: 1, color: k.line),
                Expanded(child: item(_features[i])),
              ],
            ],
          ),
        ),
      );
    }
    return ListCard(children: [for (final f in _features) item(f)]);
  }

  Widget _example(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final rows = form.mode == PlanMode.hike ? _hikeRows : _challengeRows;
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, color: k.line),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.screen.sm ? 20 : 16,
              vertical: 14,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 64,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      t(rows[i].hm),
                      style: OreumType.caption
                          .weight(FontWeight.w700)
                          .copyWith(
                            color: k.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t(rows[i].w),
                        style: OreumType.body
                            .weight(FontWeight.w600)
                            .copyWith(color: k.fg),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t(rows[i].n),
                        style: OreumType.caption.copyWith(color: k.fgMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
    Widget photo(String name) => Image.asset(
      'assets/images/$name',
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => ColoredBox(color: k.fill),
    );
    final photos = Column(
      children: [
        Expanded(child: photo('baengnokdam.jpg')),
        Expanded(
          child: photo(
            form.mode == PlanMode.hike ? 'olle-14.jpg' : 'olle-20.jpg',
          ),
        ),
      ],
    );
    final lg = context.screen.lg;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: lg
          ? Stack(
              children: [
                // The list sets the height (at least 260); photos fill it.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 10, child: list),
                    const Expanded(flex: 11, child: SizedBox(height: 260)),
                  ],
                ),
                Positioned.fill(
                  child: Row(
                    children: [
                      const Spacer(flex: 10),
                      Expanded(
                        flex: 11,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border(left: BorderSide(color: k.line)),
                          ),
                          child: photos,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                list,
                Divider(height: 1, color: k.line),
                SizedBox(height: 260, child: photos),
              ],
            ),
    );
  }

  // ── result ───────────────────────────────────────────────────────────

  Widget _result(BuildContext context, Plan p, Meta? meta) {
    final k = context.tokens;
    final screen = context.screen;
    final padding = EdgeInsets.all(screen.sm ? 20 : 16);
    final formEl = PlanForm(
      form: form,
      onChanged: _setForm,
      meta: meta,
      onSubmit: generate,
      loading: loading,
    );
    final decoration = BoxDecoration(
      color: k.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: k.line),
    );
    final aside = Container(
      padding: padding,
      decoration: decoration,
      child: formEl,
    );
    final main = _main(context, p);
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: screen.lg
          // lg:sticky lg:top-[88px] lg:max-h-[calc(100vh-104px)]
          // lg:overflow-y-auto — pinned 16 px under the viewport's top, at
          // most the viewport less 32 px tall, scrolling on its own.
          ? StickyRow(
              key: const ValueKey('plan-aside-row'),
              sideWidth: 300,
              gap: 32,
              top: 16,
              side: (context, vpH) => Container(
                key: const ValueKey('plan-aside'),
                constraints: BoxConstraints(
                  maxHeight: math.max(240.0, vpH - 32),
                ),
                clipBehavior: Clip.antiAlias,
                decoration: decoration,
                child: SingleChildScrollView(padding: padding, child: formEl),
              ),
              main: main,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [aside, const SizedBox(height: 32), main],
            ),
    );
  }

  Widget _main(BuildContext context, Plan p) {
    final k = context.tokens;
    final t = context.t;
    final locale = context.appLocale;
    final screen = context.screen;
    String dayLabel(int n) => t('{n}일차', {'n': n});
    final hikeDay = asInt(p.summary['hikeDay']);
    final weatherSim = p.summary['weatherSource'] == 'simulation';
    final planSpec = specFromPlan(p.days);
    final wxSub = !weatherSim && hasWxSource(planSpec)
        ? wxCreditText(
            [WxCreditPart(planSpec)],
            context.translator.fn,
            locale,
            brief: true,
          )
        : null;
    final stats = [
      (t('산행'), hikeDay > 0 ? dayLabel(hikeDay) : t('올레길'), null),
      (t('이동'), '${jsString(p.summary['totalDriveKm'])}km', null),
      (t('날씨'), weatherSim ? t('가상') : t('예보'), wxSub),
      (t('0 to 1947 챌린지'), t('{n}/5단계', {'n': planPlacements(p).length}), null),
    ];
    final cols = screen.sm ? 4 : 2;
    Widget stat((String, String, String?) s) => ColoredBox(
      color: k.surface,
      child: SizedBox(
        width: double.infinity,
        child: StatTile(label: s.$1, value: s.$2, sub: s.$3),
      ),
    );
    final statsGrid = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.line,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        children: [
          for (var r = 0; r < stats.length; r += cols) ...[
            if (r > 0) const SizedBox(height: 1),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var c = r; c < r + cols && c < stats.length; c++) ...[
                    if (c > r) const SizedBox(width: 1),
                    Expanded(child: stat(stats[c])),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );

    final day = activeDay != null && activeDay! < p.days.length
        ? p.days[activeDay!]
        : null;
    final timeline = day != null
        ? DayTimeline(
            day: day,
            color: DayColors.plannerDay(activeDay!),
            highlightStep: _hl,
            onCertify: _certify,
            transport: p.request.transport,
          )
        : _DayList(
            plan: p,
            onDay: (i) => setState(() {
              activeDay = i;
              _hl = null;
            }),
          );
    final xl = screen.xl;
    Widget map(double height) => Container(
      key: const ValueKey('plan-map'),
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: RouteMap(plan: p, activeDay: activeDay, onSelectStep: _selectStep),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) ...[
          _ErrorBox(t(error!)),
          const SizedBox(height: 24),
        ],
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 16,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _BackButton(
                  label: t('일정 조회 화면'),
                  onTap: () {
                    setState(() {
                      plan = null;
                      error = null;
                    });
                    final scroll = Scrollable.maybeOf(context);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      final pos = scroll?.position;
                      if (pos != null && pos.hasPixels) pos.jumpTo(0);
                    });
                  },
                ),
                const SizedBox(height: 8),
                const Kicker('ITINERARY'),
                const SizedBox(height: 4),
                Text(nightsLabel(p.nights, locale), style: UiText.pageTitle(k)),
                const SizedBox(height: 4),
                Text(
                  '${p.request.startDate} · ${t(asString(p.hub['name']))}',
                  style: UiText.body(k),
                ),
              ],
            ),
            OreumButton(
              size: ButtonSize.lg,
              onPressed: _openSave,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(t('일정 저장')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        statsGrid,
        const SizedBox(height: 24),
        ChallengePlanCard(
          plan: p,
          onDay: (i) => setState(() {
            activeDay = i;
            _hl = null;
          }),
          onGo: () => _certify(const CertPrefill()),
        ),
        const SizedBox(height: 24),
        _Details(
          title: t('설계 근거'),
          child: AiExplain(plan: p),
        ),
        const SizedBox(height: 24),
        OreumTabs<int?>(
          value: activeDay,
          onChanged: (v) => setState(() {
            activeDay = v;
            _hl = null;
          }),
          tabs: [
            for (var i = 0; i < p.days.length; i++)
              TabItem<int?>(i, dayLabel(p.days[i].day)),
            TabItem<int?>(null, t('지도')),
          ],
        ),
        const SizedBox(height: 24),
        if (xl)
          // xl:sticky xl:top-[92px] xl:h-[calc(100vh-8rem)] — the map stays
          // beside the selected step (4 px lower than the aside, as on the
          // web).
          StickyRow(
            key: const ValueKey('plan-map-row'),
            sideFirst: false,
            sideWidth: 420,
            gap: 24,
            top: 20,
            side: (context, vpH) => map(math.max(320.0, vpH - 56)),
            main: timeline,
          )
        else ...[
          timeline,
          const SizedBox(height: 24),
          map(420),
        ],
      ],
    );
  }
}

class _LoadingBox extends StatelessWidget {
  const _LoadingBox();
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 80),
          decoration: BoxDecoration(
            color: k.fillWeak,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: k.line),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spinner(),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  context.t('일정을 불러오는 중…'),
                  style: OreumType.label.copyWith(color: k.fgSubtle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 오류 상자 (ERROR_BOX) — danger-weak rounded-2xl, alert icon, label.
class _ErrorBox extends StatelessWidget {
  const _ErrorBox(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: k.dangerWeak,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: OreumIcon('alert', size: 20, color: k.danger),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: OreumType.label.copyWith(color: k.danger),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      semanticLabel: label,
      builder: (context, s) {
        final c = s.hovered ? k.fg : k.fgMuted;
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OreumIcon('chevron-left', size: 16, color: c),
              const SizedBox(width: 4),
              Text(
                label,
                style: OreumType.label
                    .weight(FontWeight.w500)
                    .copyWith(color: c),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// `<details>` card — 설계 근거.
class _Details extends StatefulWidget {
  const _Details({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  bool _open = false;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Pressable(
            onTap: () => setState(() => _open = !_open),
            toggled: _open,
            borderRadius: BorderRadius.circular(16),
            semanticLabel: widget.title,
            builder: (context, s) => Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: OreumType.body
                          .weight(FontWeight.w600)
                          .copyWith(color: k.fg),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _open ? .5 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: OreumIcon(
                      'chevron-down',
                      size: 20,
                      color: k.fgSubtle,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Kept mounted while closed so an answer in flight is not lost.
          Offstage(
            offstage: !_open,
            child: Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: k.line)),
              ),
              padding: const EdgeInsets.all(16),
              child: widget.child,
            ),
          ),
        ],
      ),
    );
  }
}

/// 지도 tab — every day as a row (dot · 완봉/올레/주변 · first stops).
class _DayList extends StatelessWidget {
  const _DayList({required this.plan, required this.onDay});
  final Plan plan;
  final ValueChanged<int> onDay;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final days = plan.days;
    return ListCard(
      children: [
        for (var i = 0; i < days.length; i++)
          ListRow(
            onTap: () => onDay(i),
            semanticLabel: t('{n}일차', {'n': days[i].day}),
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: DayColors.plannerDay(i),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        Text(
                          t('{n}일차', {'n': days[i].day}),
                          style: OreumType.body
                              .weight(FontWeight.w700)
                              .copyWith(color: k.fg),
                        ),
                        if (days[i].isHike)
                          _tag(t('완봉'), k.success)
                        else if (days[i].stages.isNotEmpty)
                          _tag(t('올레'), k.textPrimary)
                        else
                          _tag(t('주변'), k.warning),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      days[i].steps
                          .where(
                            (s) => !['rest', 'wake', 'move'].contains(s.type),
                          )
                          .map(
                            (s) => translatePublicText(
                              t,
                              s.title.split(' · ').last,
                            ),
                          )
                          .take(4)
                          .join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OreumType.caption.copyWith(color: k.fgSubtle),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OreumIcon('chevron-right', size: 20, color: k.fgSubtle),
            ],
          ),
      ],
    );
  }

  Widget _tag(String text, Color c) => Text(
    text,
    style: OreumType.caption.weight(FontWeight.w600).copyWith(color: c),
  );
}

/// 저장 창 — 이름 + 취소 / 저장.
class _SaveForm extends StatefulWidget {
  const _SaveForm({required this.initial, required this.onSave});
  final String initial;
  final Future<String?> Function(String title) onSave;
  @override
  State<_SaveForm> createState() => _SaveFormState();
}

class _SaveFormState extends State<_SaveForm> {
  late final _title = TextEditingController(text: widget.initial);
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final err = await widget.onSave(_title.text);
    if (!mounted) return;
    setState(() => _saving = false);
    if (err == null) {
      Navigator.of(context).pop();
    } else {
      await hikeAlert(context, context.t(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        OreumInput(label: t('이름'), controller: _title, hint: t('일정 이름')),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OreumButton(
              variant: ButtonVariant.secondary,
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t('취소')),
            ),
            const SizedBox(width: 8),
            OreumButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const Spinner(color: Colors.white)
                  : Text(t('저장')),
            ),
          ],
        ),
      ],
    );
  }
}
