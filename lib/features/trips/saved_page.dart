/// 🧳 내 여행 (client/features/misc/SavedPage.tsx) — 저장한 일정 (코스 빌더
/// 플랜 · 한라산 등반 일정 · 한라산 탐방 기록) and 티켓·예매.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../app/saved_products.dart';
import '../../auth/auth_providers.dart';
import '../../core/kst.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/categories.dart';
import '../../models/course_draft.dart';
import '../../models/json.dart';
import '../../models/plan.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/page_scroll.dart';
import '../../ui/pressable.dart';
import '../../ui/toast.dart';
import '../../ui/wx_credit_widget.dart';
import '../account/form_kit.dart';
import '../account/member_call.dart';
import '../hike/entry.dart' show HikeRecordsSectionEntry;
import '../tickets/ticket_wallet.dart';
import '../../app/saved_plans.dart';
import 'saved_review.dart';
import 'ticket_trips.dart';

/// tripDates(draft, today).length - 1 (MAX_DAYS 14).
int planNights(CourseDraft d, String today) {
  final start = d.startDate ?? today;
  if (d.endDate == null) return 0;
  try {
    return Kst.daysBetween(start, d.endDate!).clamp(0, 13);
  } catch (_) {
    return 0;
  }
}

/// toLocaleDateString(LOCALE_TAG, {timeZone: 'Asia/Seoul'}).
String savedDate(int ms, AppLocale locale) {
  final wall = DateTime.fromMillisecondsSinceEpoch(
    ms,
    isUtc: true,
  ).add(Kst.offset);
  try {
    return DateFormat.yMd(locale.tag).format(wall);
  } catch (_) {
    return Kst.isoDate(wall);
  }
}

class SavedPage extends ConsumerStatefulWidget {
  const SavedPage({super.key});

  @override
  ConsumerState<SavedPage> createState() => _SavedPageState();
}

class _SavedPageState extends ConsumerState<SavedPage> {
  bool _deleting = false;
  String? _planError;
  SavedProduct? _opened;
  String _tab = 'plans';
  String _ticketTrip = 'all';
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _openTickets([String value = 'all']) {
    setState(() {
      _ticketTrip = value;
      _tab = 'tickets';
    });
    _top();
  }

  Future<void> _removeProduct(SavedProduct p) async {
    try {
      final headers = await memberAuthHeaders(ref.read(authControllerProvider));
      await ref
          .read(apiClientProvider)
          .delete('/products/${p.id}', headers: headers);
      ref.read(appIntentsProvider).savedChanged();
    } catch (e) {
      if (mounted) {
        OreumToast.show(context, context.t(errorKey(e)), icon: 'alert');
      }
    }
  }

  Future<void> _openPlan(SavedPlan p) async {
    await ref.read(savedPlansProvider).open(p);
    ref.read(appIntentsProvider).openCourse(CourseTab.itinerary);
  }

  Future<void> _deletePlan(SavedPlan p) async {
    final plans = ref.read(savedPlansProvider);
    if (_deleting || plans.loading) return;
    final ok = await confirmAction(
      context,
      context.t('「{name}」 플랜을 삭제할까요? 되돌릴 수 없어요.', {'name': p.name}),
      confirmLabel: '삭제',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _deleting = true);
    try {
      await plans.remove(p.id);
      plans.forgetDraftPlan(p.id);
      _planError = null;
    } catch (_) {
      _planError = '서버에서 삭제하지 못했습니다. 다시 시도해 주세요.';
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final intents = ref.read(appIntentsProvider);
    final opened = _opened;
    if (opened != null) {
      return SavedReview(
        key: ValueKey('review-${opened.id}'),
        item: opened,
        onBack: () => setState(() => _opened = null),
      );
    }
    final k = context.tokens;
    final t = context.translator.fn;
    final plans = ref.watch(savedPlansProvider);
    final saved = ref.watch(savedProductsProvider);
    final draft = ref.watch(courseDraftProvider).draft;
    final byId = ref.watch(placesByIdProvider).value ?? const {};
    final list = saved.items;
    final trips = ticketTrips(
      plans.plans,
      list,
      placeName: (id) => byId[id]?.name ?? '',
    );
    final today = Kst.today();
    final wide = context.screen.sm;
    final md = context.screen.md;
    final noPlans = plans.plans.isEmpty;
    final noHikes = !saved.loading && saved.error == null && list.isEmpty;

    Widget tabButton(String key, String icon, String label) {
      final on = _tab == key;
      return Expanded(
        child: Pressable(
          onTap: () => key == 'tickets'
              ? _openTickets()
              : setState(() => _tab = 'plans'),
          selected: on,
          borderRadius: BorderRadius.circular(12),
          builder: (_, s) => Container(
            constraints: const BoxConstraints(minHeight: 48),
            decoration: BoxDecoration(
              color: on ? k.surface : null,
              borderRadius: BorderRadius.circular(12),
              border: on ? Border.all(color: k.line) : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OreumIcon(
                  icon,
                  size: 20,
                  color: on ? k.textPrimary : k.fgMuted,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    t(label),
                    overflow: TextOverflow.ellipsis,
                    style: OreumType.label
                        .weight(FontWeight.w600)
                        .copyWith(color: on ? k.textPrimary : k.fgMuted),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget square(
      String icon,
      String label,
      VoidCallback? onTap, {
      bool danger = false,
    }) => _Square(icon: icon, label: label, onTap: onTap, danger: danger);

    Widget row({
      required Widget lead,
      required Widget body,
      required VoidCallback onTap,
      required List<Widget> actions,
      required String semantic,
    }) => Row(
      children: [
        Expanded(
          child: Pressable(
            onTap: onTap,
            focusInset: true,
            semanticLabel: semantic,
            builder: (_, s) => Container(
              color: s.pressed
                  ? k.fill
                  : s.hovered
                  ? k.fillWeak
                  : null,
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (wide) ...[lead, const SizedBox(width: 12)],
                  Expanded(child: body),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(right: wide ? 16 : 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                actions[i],
              ],
            ],
          ),
        ),
      ],
    );

    Widget circle(String icon, bool on) => Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? k.primaryWeak : k.fill,
      ),
      child: OreumIcon(icon, size: 18, color: on ? k.textPrimary : k.fgMuted),
    );

    // The device-import offer (SavedPage.tsx legacy box): web course plans
    // in 코스 빌더 플랜, the old app's 등반 일정 in 한라산 등반 일정.
    Widget legacyBox({
      required Key key,
      required String text,
      required String confirm,
      required String label,
      required int count,
      required Future<void> Function() run,
    }) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t(text), style: OreumType.caption.copyWith(color: k.fg)),
          const SizedBox(height: 8),
          OreumButton(
            key: key,
            variant: ButtonVariant.soft,
            onPressed: plans.loading
                ? null
                : () async {
                    final ok = await confirmAction(context, t(confirm));
                    if (ok) await run();
                  },
            child: Text('${t(label)} ($count)'),
          ),
        ],
      ),
    );

    final coursePlans = Section(
      title: t('코스 빌더 플랜'),
      meta: t('{n}개', {'n': plans.plans.length}),
      action: noPlans
          ? null
          : OreumTextButton(
              onPressed: () => intents.openCourse(CourseTab.course),
              label: t('코스 빌더 열기'),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (plans.legacyCourseCount > 0) ...[
            legacyBox(
              key: const ValueKey('legacy-import'),
              text: '이 브라우저에 남아 있는 코스를 현재 계정으로 가져올 수 있어요.',
              confirm: '이 브라우저의 기존 코스를 현재 로그인한 계정으로 가져올까요?',
              label: '기존 코스 가져오기',
              count: plans.legacyCourseCount,
              run: () => plans.importLegacy(hikePlans: false),
            ),
            const SizedBox(height: 16),
          ],
          if (plans.loading) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                t('저장한 코스를 동기화하는 중…'),
                style: OreumType.caption.copyWith(color: k.fgMuted),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (plans.error != null || _planError != null) ...[
            Semantics(
              liveRegion: true,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  Text(
                    t(plans.error ?? _planError!),
                    style: OreumType.caption.copyWith(color: k.danger),
                  ),
                  UnderlineButton(
                    label: t('다시 시도'),
                    color: k.danger,
                    minHeight: 32,
                    onPressed: plans.refresh,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (noPlans && plans.loading)
            const SizedBox.shrink()
          else if (noPlans)
            EmptyState(
              icon: 'course',
              title: t('저장한 일정이 없습니다'),
              desc: t('장소를 담아 일정을 생성한 뒤 「내 여행에 저장」을 누르면 여기에 모아 볼 수 있어요.'),
              action: OreumButton(
                variant: ButtonVariant.soft,
                trailingIcon: 'chevron-right',
                onPressed: () => intents.openCourse(CourseTab.course),
                child: Text(t('코스 빌더 열기')),
              ),
            )
          else
            ListCard(
              children: [
                for (final p in plans.plans)
                  () {
                    final nights = planNights(p.draft, today);
                    final names = [
                      for (final id in p.draft.placeIds)
                        if (byId[id] != null) byId[id]!,
                    ];
                    final viewing = draft.planId == p.id;
                    return row(
                      semantic: p.name,
                      onTap: () => _openPlan(p),
                      lead: circle('course', viewing),
                      body: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                p.name,
                                style: OreumType.body
                                    .weight(FontWeight.w600)
                                    .copyWith(color: k.fg),
                              ),
                              if (viewing)
                                OreumBadge(t('보는 중'), tone: BadgeTone.blue),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${t('제주')} · ${nights > 0 ? nightsLabel(nights, context.appLocale) : t('당일')} · ${t('{n}곳', {'n': p.draft.placeIds.length})} · ${savedDate(p.savedAt, context.appLocale)}',
                            style: OreumType.caption.copyWith(
                              color: k.fgSubtle,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${t('일정 보기')} →',
                            style: OreumType.caption
                                .weight(FontWeight.w600)
                                .copyWith(color: k.textPrimary),
                          ),
                          if (names.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              children: [
                                for (final x in names.take(6))
                                  OreumTag(
                                    x.name,
                                    leading: Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: placeCategory(x).color,
                                      ),
                                    ),
                                  ),
                                if (names.length > 6)
                                  OreumTag('+${names.length - 6}'),
                              ],
                            ),
                          ],
                        ],
                      ),
                      actions: [
                        square(
                          'ticket',
                          t('{name} 티켓 보기', {'name': p.name}),
                          () => _openTickets('course:${p.id}'),
                        ),
                        if (md)
                          OreumButton(
                            size: ButtonSize.sm,
                            variant: ButtonVariant.secondary,
                            onPressed: () => _openPlan(p),
                            child: Text(t('열기')),
                          ),
                        square(
                          'trash',
                          '${p.name} ${t('삭제')}',
                          _deleting || plans.loading
                              ? null
                              : () => _deletePlan(p),
                          danger: true,
                        ),
                      ],
                    );
                  }(),
              ],
            ),
        ],
      ),
    );

    final hikes = Section(
      title: t('한라산 등반 일정'),
      meta: saved.loading ? null : t('{n}개', {'n': list.length}),
      action: noHikes
          ? null
          : OreumTextButton(
              onPressed: () => intents.go(AppView.plan),
              label: t('등반 플래너 열기'),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (plans.legacyHikeCount > 0) ...[
            legacyBox(
              key: const ValueKey('legacy-hike-import'),
              text: '이 기기에 남아 있는 예전 앱의 등반 일정을 현재 계정으로 가져올 수 있어요.',
              confirm: '이 기기의 예전 등반 일정을 현재 로그인한 계정으로 가져올까요?',
              label: '기존 등반 일정 가져오기',
              count: plans.legacyHikeCount,
              run: () => plans.importLegacy(coursePlans: false),
            ),
            const SizedBox(height: 16),
          ],
          if (saved.loading)
            StatusLine(
              t('불러오는 중…'),
              style: OreumType.label.copyWith(color: k.fgSubtle),
            ),
          if (saved.error != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: k.dangerWeak,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OreumIcon('alert', size: 18, color: k.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      t(errorKey(saved.error!)),
                      style: OreumType.label.copyWith(color: k.danger),
                    ),
                  ),
                ],
              ),
            ),
          if (noHikes)
            EmptyState(
              icon: 'mountain',
              title: t('저장한 일정이 없습니다'),
              desc: t('등반 플래너에서 일정을 만든 뒤 \'저장\'을 누르세요.'),
              action: OreumButton(
                variant: ButtonVariant.soft,
                trailingIcon: 'chevron-right',
                onPressed: () => intents.go(AppView.plan),
                child: Text(t('등반 플래너 열기')),
              ),
            ),
          if (list.isNotEmpty) ...[
            if (saved.loading || saved.error != null)
              const SizedBox(height: 12),
            ListCard(
              children: [
                for (final p in list)
                  () {
                    final summary = p.summary;
                    final hikeLabel = asString(summary['hikeLabel']);
                    final highlights = asStrings(summary['highlights']);
                    final nights = asInt(p.product['nights']);
                    final blocked = hikeLabel.contains('등반 불가 예상');
                    WxCreditSpec? spec;
                    if (blocked) {
                      final day = asInt(summary['hikeDay']) - 1;
                      final days = p.plan?.days ?? const <PlanDay>[];
                      spec = day >= 0 && day < days.length
                          ? specFromPlanDay(days[day]).summit
                          : specFromSrc([
                              asStringOrNull(summary['weatherSource']),
                            ], summit: true);
                    }
                    return row(
                      semantic: p.title,
                      onTap: () {
                        setState(() => _opened = p);
                      },
                      lead: circle('mountain', false),
                      body: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Kicker(asString(p.product['label'])),
                          const SizedBox(height: 2),
                          Text(
                            p.title,
                            style: OreumType.body
                                .weight(FontWeight.w600)
                                .copyWith(color: k.fg),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${p.request.startDate} · ${hikeLabel.isNotEmpty ? hikeLabel : t('0 to 1947 챌린지')} · ${jsString(summary['totalDriveKm'])}km',
                            style: OreumType.caption.copyWith(
                              color: k.fgSubtle,
                            ),
                          ),
                          if (spec != null)
                            WxCredit(
                              spec: spec,
                              brief: true,
                              variant: WxCreditVariant.inline,
                            ),
                          if (highlights.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                highlights.take(5).map(t).join(' · '),
                                style: OreumType.caption.copyWith(
                                  color: k.fgMuted,
                                ),
                              ),
                            ),
                        ],
                      ),
                      actions: [
                        square(
                          'ticket',
                          t('{name} 티켓 보기', {'name': p.title}),
                          () => _openTickets('hike:${p.id}'),
                        ),
                        if (md) ...[
                          OreumButton(
                            size: ButtonSize.sm,
                            variant: ButtonVariant.secondary,
                            onPressed: () => setState(() => _opened = p),
                            child: Text(t('보기')),
                          ),
                          OreumButton(
                            size: ButtonSize.sm,
                            variant: ButtonVariant.outline,
                            icon: 'refresh',
                            onPressed: () =>
                                intents.loadSaved(p.request, nights),
                            child: Text(t('다시 생성')),
                          ),
                        ] else
                          square(
                            'refresh',
                            '${p.title} ${t('다시 생성')}',
                            () => intents.loadSaved(p.request, nights),
                          ),
                        square(
                          'trash',
                          '${p.title} ${t('삭제')}',
                          () => _removeProduct(p),
                          danger: true,
                        ),
                      ],
                    );
                  }(),
              ],
            ),
          ],
        ],
      ),
    );

    final children = <Widget>[
      PageHeader(
        kicker: t('내 여행'),
        title: t('여행 일정과 티켓을 한곳에'),
        desc: t('저장한 일정과 예약한 티켓을 내 계정에서 이어 보세요.'),
      ),
      Semantics(
        container: true,
        label: t('내 여행 보기'),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: k.fillWeak,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              tabButton('plans', 'calendar', '저장한 일정'),
              const SizedBox(width: 8),
              tabButton('tickets', 'ticket', '티켓·예매'),
            ],
          ),
        ),
      ),
      if (_tab == 'tickets')
        TicketWallet(
          key: ValueKey('wallet-$_ticketTrip'),
          trips: trips,
          initialTrip: _ticketTrip,
        )
      else ...[
        Pressable(
          onTap: () => _openTickets(),
          borderRadius: BorderRadius.circular(16),
          builder: (_, s) => Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: k.primaryWeak,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: k.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: OreumIcon('ticket', size: 24, color: k.textPrimary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t('티켓도 여행별로 모아 보세요'),
                        style: OreumType.label
                            .weight(FontWeight.w700)
                            .copyWith(color: k.primaryStrong),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        t('항공·배편·전시·공연 티켓 보관과 제주 예매 안내'),
                        style: OreumType.caption.copyWith(color: k.fgMuted),
                      ),
                    ],
                  ),
                ),
                OreumIcon('chevron-right', size: 20, color: k.textPrimary),
              ],
            ),
          ),
        ),
        coursePlans,
        hikes,
        const HikeRecordsSectionEntry(),
      ],
    ];
    final gap = context.screen.lg ? 48.0 : 40.0;
    return PageScroll(
      controller: _scroll,
      padding: EdgeInsets.only(top: md ? 32 : 24, bottom: 64),
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          children[i],
        ],
      ],
    );
  }
}

/// 줄 오른쪽 작은 네모 버튼 (SQUARE / SQUARE_DANGER) — 40 px, radius 12.
class _Square extends StatelessWidget {
  const _Square({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });
  final String icon;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      tooltip: label,
      borderRadius: BorderRadius.circular(12),
      builder: (_, s) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: s.hovered ? (danger ? k.dangerWeak : k.line) : k.fill,
          borderRadius: BorderRadius.circular(12),
        ),
        child: OreumIcon(
          icon,
          size: 18,
          color: s.hovered ? (danger ? k.danger : k.fg) : k.fgMuted,
        ),
      ),
    );
  }
}
