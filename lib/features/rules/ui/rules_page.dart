/// 규제 확인 (client/features/rules/RulesPage.tsx) — 방문 전 체크 · 기획 점검 ·
/// 지역 보고서 · 에코투어리즘 · 규제 카드. Drafts are kept while switching
/// tabs; the address mirrors the web (`?rules=<tab>&scope=…`, here
/// `/rules?tab=…&scope=…`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/intents.dart';
import '../../../app/locations.dart';
import '../../../app/menus.dart';
import '../../../i18n/i18n.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/buttons.dart';
import '../../../ui/containers.dart';
import '../../../ui/feedback.dart';
import '../../../ui/page_scroll.dart';
import '../../../ui/pressable.dart';
import '../engine/data.dart';
import '../engine/eco.dart';
import '../engine/format.dart';
import '../engine/place_rules.dart';
import '../engine/report.dart';
import 'cards_view.dart';
import 'check_views.dart';
import 'eco_view.dart';
import 'report_view.dart';

enum RulesTab {
  check('check', '방문 전 체크'),
  plan('plan', '기획 점검'),
  report('report', '지역 보고서'),
  eco('eco', '에코투어리즘'),
  cards('cards', '규제 카드');

  const RulesTab(this.id, this.label);
  final String id;
  final String label;

  /// The tabs on screen — 에코투어리즘 only when the theme data exists.
  static List<RulesTab> get shown => [
    for (final t in values)
      if (t != eco || rulesData.eco != null) t,
  ];

  /// readTab — unknown values fall back to 방문 전 체크.
  static RulesTab parse(String? v) {
    for (final t in shown) {
      if (t.id == v) return t;
    }
    return check;
  }

  /// The `tab` query value ('' → null for check).
  String? get query => this == check ? null : id;
}

/// The address rewrite on open (RulesPage.tsx:68-81), or null when the web
/// leaves the address alone. The deep-link keys (place · oreum · zone · card)
/// are read once and removed, keeping scope and hash as they are; on the
/// report tab a legacy or unknown scope is rewritten to the parsed [scope]
/// (writeScope — 우도 is not written). A scope on another tab is kept.
@visibleForTesting
RulesQuery? rulesOpenRewrite(
  RulesQuery q, {
  required RulesTab tab,
  required String scope,
}) {
  final hasDeep =
      q.place != null || q.oreum != null || q.zone != null || q.card != null;
  final badScope =
      tab == RulesTab.report && q.scope != null && q.scope != scope;
  if (!hasDeep && !badScope) return null;
  return RulesQuery(
    tab: q.tab,
    scope: badScope ? (scope == 'udo' ? null : scope) : q.scope,
    anchor: q.anchor,
  );
}

class RulesPage extends ConsumerStatefulWidget {
  const RulesPage({super.key, required this.query, this.updateAddress = true});
  final RulesQuery query;

  /// Keep the address in sync (off in widget tests without a router).
  final bool updateAddress;

  @override
  ConsumerState<RulesPage> createState() => _RulesPageState();
}

class _RulesPageState extends ConsumerState<RulesPage>
    with WidgetsBindingObserver {
  /// The KST date the drafts were seeded with. Verdicts, badges, expiry
  /// chips and stamp dates use a fresh [todayKst] on every build (the web
  /// recomputes it on every render).
  late final String _openedOn = todayKst();
  late RulesTab tab = RulesTab.parse(widget.query.tab);
  late VisitDraft visit = VisitDraft.empty(_openedOn);
  PlanDraft plan = const PlanDraft();
  late PlaceDraft place = _deepPlace(widget.query);
  BusinessDraft business = const BusinessDraft();
  String audience = 'policy';
  late String scope = scopeOf(widget.query.scope) ?? 'udo';
  late String? card = _deepCard(widget.query);

  final _scroll = ScrollController();
  final _stampsKey = GlobalKey(debugLabel: 'eco-stamps');
  final _tabsScroll = ScrollController();
  final _tabKeys = {for (final t in RulesTab.values) t: GlobalKey()};
  String? _written;

  /// The current address hash (`#eco-stamps`) — every rewrite keeps it, as
  /// the web's replaceState keeps url.hash.
  late String? _anchor = widget.query.anchor;

  PlaceDraft _deepPlace(RulesQuery q) {
    final draft = PlaceDraft.empty(_openedOn);
    final p = q.place;
    if (p == null || !visitPlaces.any((x) => x.value == p)) return draft;
    final oreum = q.oreum ?? '';
    final zone = q.zone ?? '';
    return draft.copyWith(
      place: p,
      oreum: oreumNames().contains(oreum) ? oreum : '',
      zone: fishingZones().contains(zone) ? zone : '',
    );
  }

  String? _deepCard(RulesQuery q) =>
      q.card != null && rulesData.getCard(q.card!) != null ? q.card : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final q = widget.query;
      final rewrite = rulesOpenRewrite(q, tab: tab, scope: scope);
      if (rewrite != null) _writeQuery(rewrite);
      _centerTab();
      if (q.anchor == 'eco-stamps') _toStamps();
    });
  }

  @override
  void didUpdateWidget(RulesPage old) {
    super.didUpdateWidget(old);
    final q = widget.query;
    final loc = AppPaths.rulesFor(q);
    if (loc == _written) return;
    // External navigation onto this page (place sheet link, eco-stamps
    // return, a shared address) — apply it like a fresh open.
    final changedDeep =
        q.place != old.query.place ||
        q.oreum != old.query.oreum ||
        q.zone != old.query.zone ||
        q.card != old.query.card;
    final changed =
        changedDeep ||
        q.tab != old.query.tab ||
        q.scope != old.query.scope ||
        q.anchor != old.query.anchor;
    if (!changed) return;
    setState(() {
      _anchor = q.anchor;
      tab = RulesTab.parse(q.tab);
      if (q.place != null) place = _deepPlace(q);
      if (q.card != null) card = _deepCard(q);
      if (q.scope != null) scope = scopeOf(q.scope) ?? 'udo';
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final rewrite = rulesOpenRewrite(q, tab: tab, scope: scope);
      if (rewrite != null) _writeQuery(rewrite);
      _centerTab();
      if (q.anchor == 'eco-stamps') _toStamps();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the background (maybe past KST midnight) — redraw so the
    // verdicts and chips use the new day.
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    _tabsScroll.dispose();
    super.dispose();
  }

  String? get _scopeParam =>
      tab == RulesTab.report && scope != 'udo' ? scope : null;

  /// replaceState after setTab / setScope — tab, writeScope and the
  /// current hash.
  void _write() => _writeQuery(
    RulesQuery(tab: tab.query, scope: _scopeParam, anchor: _anchor),
  );

  void _writeQuery(RulesQuery q) {
    if (!widget.updateAddress) return;
    final loc = AppPaths.rulesFor(q);
    _written = loc;
    final router = GoRouter.maybeOf(context);
    router?.replace(loc);
  }

  void _toStamps() {
    Future<void>.delayed(const Duration(milliseconds: 50), () {
      final ctx = _stampsKey.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 250),
        );
      }
    });
  }

  /// 좁은 화면에서 고른 탭이 줄 밖에 있으면 줄만 옆으로 밀어 보이게 한다.
  void _centerTab() {
    final ctx = _tabKeys[tab]?.currentContext;
    if (ctx == null || !_tabsScroll.hasClients) return;
    final box = ctx.findRenderObject() as RenderBox?;
    final row =
        _tabsScroll.position.context.storageContext.findRenderObject()
            as RenderBox?;
    if (box == null || row == null) return;
    final left =
        box.localToGlobal(Offset.zero, ancestor: row).dx + _tabsScroll.offset;
    final target = (left - (row.size.width - box.size.width) / 2).clamp(
      0.0,
      _tabsScroll.position.maxScrollExtent,
    );
    _tabsScroll.jumpTo(target);
  }

  void _setTab(RulesTab next, {bool top = false}) {
    setState(() => tab = next);
    _write();
    WidgetsBinding.instance.addPostFrameCallback((_) => _centerTab());
    if (top && _scroll.hasClients) _scroll.jumpTo(0);
  }

  void _setScope(String next) {
    setState(() => scope = next);
    _write();
  }

  void _openCard(String id) {
    setState(() => card = id);
    _setTab(RulesTab.cards, top: true);
  }

  /// 보고서 · 에코투어리즘의 아이템에서 같은 상황을 판정 화면으로 연다.
  void _openRule(EcoRuleLink link) {
    setState(() {
      if (link.visit != null) {
        visit = VisitDraft.of(link.visit!);
        place = place.copyWith(place: 'udo');
      } else {
        plan = PlanDraft.of(link.plan!);
        business = business.copyWith(topic: 'absolute');
      }
    });
    _setTab(link.visit != null ? RulesTab.check : RulesTab.plan, top: true);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final today = todayKst();
    final data = rulesData;
    final unverified = data.cards
        .where((c) => c.evidenceGrade != 'verified')
        .length;
    final md = context.screen.md;
    final sm = context.screen.sm;

    final body = switch (tab) {
      RulesTab.check => VisitHub(
        place: place,
        onPlace: (p) => setState(() => place = p),
        visit: visit,
        onVisit: (v) => setState(() => visit = v),
        today: today,
        onOpenCard: _openCard,
      ),
      RulesTab.plan => PlanHub(
        business: business,
        onBusiness: (b) => setState(() => business = b),
        plan: plan,
        onPlan: (p) => setState(() => plan = p),
        today: today,
        onOpenCard: _openCard,
      ),
      RulesTab.report => ReportView(
        scope: scope,
        onScope: _setScope,
        audience: audience,
        onAudience: (a) => setState(() => audience = a),
        today: today,
        onOpenRule: _openRule,
      ),
      RulesTab.eco => EcoView(
        today: today,
        onOpenCard: _openCard,
        onOpenRule: _openRule,
        stampsKey: _stampsKey,
      ),
      RulesTab.cards => CardsView(
        selected: card,
        onSelect: (id) => setState(() => card = id),
        today: today,
      ),
    };

    final children = <Widget>[
      PageHeader(
        kicker: 'RULES',
        title: context.t('규제 확인'),
        desc: context.t(
          '「이렇게 해도 되나」를 근거 조문과 함께 확인해요. 우도 · 오름 · 한라산 · 낚시와 보전지역 · 렌터카 사업은 판정하고, 그 밖의 규제는 장소 유형별 카드로 읽어요.',
        ),
        actions: [
          OreumButton.icon(
            key: const ValueKey('rules-back'),
            icon: 'arrow-left',
            variant: ButtonVariant.outline,
            size: sm ? ButtonSize.sm : ButtonSize.md,
            onPressed: () => ref.read(appIntentsProvider).goHome(),
            child: Text(context.t('홈으로 돌아가기')),
          ),
        ],
      ),
      Container(
        key: const ValueKey('rules-pilot'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: k.warningWeak,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          unverified > 0
              ? context.t(
                  '시범 화면이에요. 규제 자료 {total}건 중 {n}건은 아직 사람이 원문과 대조하지 않아 결과를 「확인 필요」로 두고, 규정대로 읽으면 어떤지 함께 보여 줘요.',
                  {'total': data.cards.length, 'n': unverified},
                )
              : context.t('시범 화면이에요. 판정은 법률 자문이 아니에요.'),
          style: OreumType.label.copyWith(color: k.fg),
        ),
      ),
      _TabStrip(
        tab: tab,
        keys: _tabKeys,
        controller: _tabsScroll,
        onTap: _setTab,
      ),
      KeyedSubtree(key: ValueKey('rules-tab-${tab.id}'), child: body),
      Container(
        padding: const EdgeInsets.only(top: 16),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: k.line)),
        ),
        child: Text(
          context.t(
            '판정 규칙과 규제 카드는 {repo}(제주 규제 컴플라이언스 Agent)에서 가져왔어요. 카드 {n}건 · 커밋 {commit}',
            {
              'repo': data.repo,
              'n': data.cards.length,
              'commit': data.shortCommit,
            },
          ),
          style: UiText.desc(k),
        ),
      ),
    ];
    return PageScroll(
      controller: _scroll,
      padding: EdgeInsets.only(top: md ? 32 : 24, bottom: 64),
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 24),
          children[i],
        ],
      ],
    );
  }
}

/// The five-tab strip (segmented, horizontal scroll, items never shrink,
/// the selected tab centred).
class _TabStrip extends StatelessWidget {
  const _TabStrip({
    required this.tab,
    required this.keys,
    required this.controller,
    required this.onTap,
  });
  final RulesTab tab;
  final Map<RulesTab, GlobalKey> keys;
  final ScrollController controller;
  final ValueChanged<RulesTab> onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final tabs = RulesTab.shown;
    return Container(
      key: const ValueKey('rules-tabs'),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          controller: controller,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                ConstrainedBox(
                  // Stretch evenly when the tabs fit; natural width otherwise.
                  constraints: BoxConstraints(
                    minWidth:
                        ((box.maxWidth - 8 - 4 * (tabs.length - 1)) /
                                tabs.length)
                            .clamp(0.0, double.infinity),
                  ),
                  child: _TabButton(
                    key: keys[tabs[i]],
                    label: context.t(tabs[i].label),
                    on: tabs[i] == tab,
                    onTap: () => onTap(tabs[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
  });
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      selected: on,
      child: Pressable(
        onTap: onTap,
        selected: on,
        focusInset: true,
        borderRadius: BorderRadius.circular(12),
        builder: (context, s) => AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? k.surface : null,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? k.line : Colors.transparent),
          ),
          child: Text(
            label,
            softWrap: false,
            style: OreumType.label
                .weight(on ? FontWeight.w600 : FontWeight.w500)
                .copyWith(color: on || s.hovered ? k.fg : k.fgMuted),
          ),
        ),
      ),
    );
  }
}

/// RulesEntry body: parses the snapshot (off the UI thread) first, with a
/// spinner like the web's lazy-loaded view.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key, required this.query});
  final RulesQuery query;

  @override
  Widget build(BuildContext context) {
    if (RulesData.isLoaded) return RulesPage(query: query);
    return FutureBuilder<RulesData>(
      future: RulesData.load(),
      builder: (context, snap) {
        if (snap.hasData) return RulesPage(query: query);
        if (snap.hasError) {
          return Center(child: Text(context.t('요청 실패')));
        }
        return const PageLoading();
      },
    );
  }
}
