/// 일정 정보 · 담은 장소 · 생성된 일정 (CourseTab.tsx · PlanStore.tsx).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../auth/account_return.dart';
import '../../core/kst.dart';
import '../../i18n/i18n.dart';
import '../../models/categories.dart';
import '../../models/course_draft.dart';
import '../../models/course_place.dart';
import '../../theme/tokens.dart';
import '../../ui/buttons.dart';
import '../../ui/common.dart' show openLink;
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/cat_icons.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/pressable.dart';
import 'builder_map.dart';
import 'course_ctx.dart';
import 'day_section.dart';
import 'engine/crowd_order.dart';
import 'engine/jeju.dart';
import 'engine/schedule.dart';
import 'engine/transport_selection.dart';
import 'transport_view.dart';
import 'trip_calendar.dart';
import 'widgets.dart';

enum CourseTabMode { settings, basket, result }

class CourseTabView extends ConsumerStatefulWidget {
  const CourseTabView({super.key, required this.ctx, required this.mode});
  final CourseCtx ctx;
  final CourseTabMode mode;
  @override
  ConsumerState<CourseTabView> createState() => _CourseTabViewState();
}

class _CourseTabViewState extends ConsumerState<CourseTabView> {
  bool _saving = false;
  String? _err;
  String? _bookOpen;
  late final _name = TextEditingController(text: widget.ctx.draft.name);

  @override
  void didUpdateWidget(covariant CourseTabView old) {
    super.didUpdateWidget(old);
    final n = widget.ctx.draft.name;
    if (_name.text != n) _name.text = n;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  CourseCtx get ctx => widget.ctx;
  String t(String key, [Map<String, Object?>? v]) => context.t(key, v);

  List<String> get _dates => tripDates(ctx.draft, ctx.today);
  String get _defaultName => '${dateLabel(_dates.first)} ${t('제주 여행')}';
  CourseDraft get _saveDraft =>
      prepareSavedDraft(ctx.draft, _dates, _defaultName);
  bool get _picking => ctx.draft.startDate != null && ctx.draft.endDate == null;
  bool get _savedSame {
    final s = _saveDraft;
    return ctx.plans.plans.any(
      (p) => p.cloud && p.draft.planKey == s.planKey && p.name == s.name,
    );
  }

  SavedPlan? get _current {
    final id = ctx.draft.planId;
    if (id == null) return null;
    for (final p in ctx.plans.plans) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> _onSave() async {
    final d = ctx.draft;
    if (_saving ||
        ctx.plans.loading ||
        _savedSame ||
        d.placeIds.isEmpty ||
        _picking) {
      return;
    }
    final save = _saveDraft;
    if (!ctx.plans.signedIn) {
      ctx.store.patch((_) => save);
      ref.read(appIntentsProvider).openAccount(AccountReturn.courseSave);
      return;
    }
    setState(() {
      _saving = true;
      _err = null;
    });
    try {
      final plan = await ctx.plans.save(save, save.name);
      ctx.store.patch(
        (latest) => latest.planKey == d.planKey && latest.name == d.name
            ? save.copyWith(planId: plan.id)
            : latest,
      );
      ctx.flash(t('내 여행에 저장했어요. 언제든 다시 열어 볼 수 있어요.'));
    } catch (_) {
      if (mounted) {
        setState(() => _err = t('저장하지 못했어요. 작성한 일정은 그대로 있어요. 다시 시도해 주세요.'));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _onOverwrite() async {
    if (!ctx.plans.signedIn) {
      ref.read(appIntentsProvider).openAccount(AccountReturn.courseSave);
      return;
    }
    final current = _current;
    if (_saving || ctx.plans.loading || current == null) return;
    if (!await confirmDialog(
      context,
      t('「{name}」 플랜을 지금 내용으로 덮어쓸까요?', {'name': current.name}),
    )) {
      return;
    }
    final d = ctx.draft, save = _saveDraft;
    setState(() => _saving = true);
    try {
      await ctx.plans.overwrite(current.id, save);
      ctx.store.patch(
        (latest) => latest.planKey == d.planKey && latest.name == d.name
            ? latest.copyWith(
                startDate: save.startDate,
                endDate: save.endDate,
                name: current.name,
              )
            : latest,
      );
      ctx.flash(t('「{name}」 플랜을 덮어썼어요', {'name': current.name}));
      if (mounted) setState(() => _err = null);
    } catch (_) {
      if (mounted) setState(() => _err = t('서버에 저장하지 못했습니다. 다시 시도해 주세요.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _onLoad(SavedPlan p) async {
    final d = ctx.draft;
    if (d.placeIds.isNotEmpty &&
        p.draft.planKey != d.planKey &&
        !await confirmDialog(
          context,
          t('저장된 플랜을 불러올까요?\n지금 담은 {a}곳 대신 「{name}」({b}곳)을 담아요.', {
            'a': d.placeIds.length,
            'name': p.name,
            'b': p.draft.placeIds.length,
          }),
        )) {
      return;
    }
    await ctx.store.store.load(p);
    ctx.flash(t('「{name}」 플랜을 불러왔어요', {'name': p.name}));
  }

  Future<void> _onDelete(SavedPlan p) async {
    if (!ctx.plans.signedIn) {
      ref.read(appIntentsProvider).openAccount(AccountReturn.courseSave);
      return;
    }
    if (_saving || ctx.plans.loading) return;
    if (!await confirmDialog(
      context,
      t('「{name}」 플랜을 삭제할까요? 되돌릴 수 없어요.', {'name': p.name}),
    )) {
      return;
    }
    setState(() => _saving = true);
    try {
      await ctx.plans.remove(p.id);
      if (ctx.draft.planId == p.id) {
        ctx.store.patch((x) => x.copyWith(planId: null));
      }
    } catch (_) {
      if (mounted) setState(() => _err = t('서버에서 삭제하지 못했습니다. 다시 시도해 주세요.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _onTidy() {
    final d = ctx.draft;
    final nearby = tidy(d, ctx.places);
    final ids = crowdOrder(
      d.copyWith(placeIds: nearby),
      ctx.places,
      ctx.today,
      ctx.crowd,
      ctx.legs.legOf,
    );
    if (ids.join(',') == d.placeIds.join(',')) {
      ctx.flash(t('이미 정리된 순서예요'));
      return;
    }
    ctx.store.patch((x) => x.copyWith(placeIds: ids));
    ctx.flash(
      t(
        ctx.crowd?.ok == true
            ? '이동 거리와 가능한 날짜별 혼잡 예측을 고려해 순서를 정리했어요'
            : '이동 거리를 고려해 순서를 정리했어요',
      ),
    );
  }

  Future<void> _onClear() async {
    if (!await confirmDialog(
      context,
      t('코스를 비울까요? 담아 둔 {n}곳을 모두 빼요. 날짜·출발지 설정은 남아요.', {
        'n': ctx.draft.placeIds.length,
      }),
    )) {
      return;
    }
    ctx.store.clear();
    ctx.flash(t('코스를 비웠어요'));
  }

  Widget _savePanel(BuildContext context) {
    final k = context.tokens;
    final d = ctx.draft;
    final plans = ctx.plans;
    final saved = _savedSame;
    final current = _current;
    final disabled =
        _saving || plans.loading || saved || d.placeIds.isEmpty || _picking;
    return PanelCard(
      title: t(widget.mode == CourseTabMode.result ? '내 여행에 저장' : '일정 이름·저장'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OreumInput(
            label: t('일정 이름 (선택)'),
            controller: _name,
            maxLength: maxPlanName,
            hint: _defaultName,
            enabled: !_saving,
            textInputAction: TextInputAction.done,
            onChanged: (v) => ctx.store.patch((x) => x.copyWith(name: v)),
            onSubmitted: (_) => _onSave(),
          ),
          const SizedBox(height: 12),
          OreumButton(
            block: true,
            size: ButtonSize.lg,
            onPressed: disabled ? null : _onSave,
            child: _saving
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Spinner(color: Colors.white),
                      const SizedBox(width: 8),
                      Text(t('저장 중…')),
                    ],
                  )
                : saved
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const OreumIcon('check', size: 16, color: Colors.white),
                      const SizedBox(width: 8),
                      Flexible(child: Text(t('내 여행에 저장됨'))),
                    ],
                  )
                : Text(t(plans.signedIn ? '내 여행에 저장' : '로그인하고 저장 계속하기')),
          ),
          if (current != null && !saved)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OreumButton(
                variant: ButtonVariant.secondary,
                block: true,
                onPressed:
                    _saving || plans.loading || _picking || d.placeIds.isEmpty
                    ? null
                    : _onOverwrite,
                child: Text(
                  t('「{name}」 덮어쓰기', {'name': current.name}),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          if (!saved)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                t('이름을 비우면 날짜로 이름을 붙여요. 저장하면 내 여행에서 다시 볼 수 있어요.'),
                style: caption(context),
              ),
            ),
          if (!plans.signedIn)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                t('장소 담기와 일정 생성은 로그인 없이 가능해요. 계정에 저장할 때만 로그인해 주세요.'),
                style: caption(context),
              ),
            ),
          if (saved)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      t('저장 완료! 내 여행에서 확인해 보세요.'),
                      style: label(
                        context,
                        color: k.textPrimary,
                        w: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (ctx.openTrips != null) ...[
                    const SizedBox(height: 8),
                    OreumButton(
                      variant: ButtonVariant.secondary,
                      block: true,
                      onPressed: ctx.openTrips,
                      child: Text(t('내 여행에서 확인')),
                    ),
                  ],
                ],
              ),
            ),
          if (plans.loading)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: StatusLine(t('저장한 코스를 동기화하는 중…')),
            ),
          if (plans.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: InlineNotice(
                t(plans.error!),
                kind: NoticeKind.error,
                action: TextLink(
                  t('다시 시도'),
                  small: true,
                  onPressed: plans.refresh,
                ),
              ),
            ),
          if (_err != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: InlineNotice(_err!, kind: NoticeKind.error),
            ),
          if (widget.mode == CourseTabMode.settings)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: PlanStoreView(
                plans: plans.plans,
                currentId: d.planId,
                today: ctx.today,
                onLoad: _onLoad,
                onDelete: _onDelete,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final d = ctx.draft;
    final mode = widget.mode;
    final dates = _dates;
    final nights = dates.length - 1;
    final coursePlaces = ctx.coursePlaces;
    final hasRoute = coursePlaces.any((p) => p.cat != CourseCat.stay);
    final schedule = ctx.schedule;
    final legs = ctx.legs;
    final children = <Widget>[
      Pad(
        top: 24,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Kicker(t('코스 빌더')),
            const SizedBox(height: 4),
            Semantics(
              header: true,
              child: Text(
                t(
                  mode == CourseTabMode.settings
                      ? '일정 정보'
                      : mode == CourseTabMode.basket
                      ? '담은 장소'
                      : '생성된 일정',
                ),
                style: pageTitle(context),
              ),
            ),
          ],
        ),
      ),
    ];
    if (mode == CourseTabMode.result) {
      children.add(Pad(top: 16, child: _savePanel(context)));
    }
    if (mode == CourseTabMode.settings) {
      children.addAll([
        Pad(top: 20, child: _savePanel(context)),
        Pad(
          top: 16,
          child: PanelCard(
            title: t('날짜'),
            right: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: k.primaryWeak,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                nights > 0 ? nightsLabel(nights) : t('당일'),
                style: caption(
                  context,
                  color: k.primaryStrong,
                  w: FontWeight.w600,
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DateBox(
                        label: t('출발일'),
                        value: dateLabel(dates.first),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DateBox(
                        label: t('귀가일'),
                        value: d.endDate != null
                            ? dateLabel(d.endDate!)
                            : d.startDate != null
                            ? t('선택 중')
                            : dateLabel(dates.last),
                        active: _picking,
                      ),
                    ),
                  ],
                ),
                TripCalendar(
                  start: d.startDate,
                  end: d.endDate,
                  today: ctx.today,
                  onChanged: (s, e) => ctx.store.patch(
                    (x) => x.copyWith(startDate: s, endDate: e),
                  ),
                ),
                if (d.startDate != null || d.endDate != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextLink(
                      t('오늘 당일로'),
                      icon: 'refresh',
                      onPressed: () => ctx.store.patch(
                        (x) => x.copyWith(startDate: null, endDate: null),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Pad(
          top: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t('선택한 숙소'), style: sectionTitle(context)),
              const SizedBox(height: 8),
              Text(
                t('숙소 지정은 예약 확정이 아닙니다. 예약한 숙소를 선택해 주세요.'),
                style: label(context, color: k.fgMuted),
              ),
              for (final p in coursePlaces.where(
                (p) => p.cat == CourseCat.stay,
              ))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Pressable(
                    onTap: () => ctx.openPlace(context, p.id),
                    borderRadius: BorderRadius.circular(12),
                    builder: (_, s) => Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: k.fill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        p.name,
                        style: body(context, w: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              if (!coursePlaces.any((p) => p.cat == CourseCat.stay))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(t('아직 선택한 숙소가 없어요.'), style: label(context)),
                ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: OreumButton(
                  variant: ButtonVariant.secondary,
                  onPressed: () =>
                      ctx.goTab(CourseTab.map, cat: CourseCat.stay),
                  child: Text(t('지도에서 숙소 찾기')),
                ),
              ),
            ],
          ),
        ),
        Pad(
          top: 32,
          child: CourseTransport(
            draft: d,
            patch: ctx.store.patch,
            today: ctx.today,
          ),
        ),
        Pad(
          top: 24,
          child: OreumButton(
            block: true,
            size: ButtonSize.lg,
            onPressed: () => ctx.goTab(CourseTab.recommend),
            child: Text(t('다음: 추천 장소 담기')),
          ),
        ),
        Pad(top: 40, child: _booking(context)),
      ]);
    }
    if (mode == CourseTabMode.result &&
        (schedule != null || legs.pending > 0 || legs.paused)) {
      children.add(Pad(top: 32, child: _stats(context)));
    }
    if (mode == CourseTabMode.basket) {
      children.addAll(_basket(context, coursePlaces, hasRoute, dates));
    }
    if (mode == CourseTabMode.result) {
      children.add(
        Pad(
          top: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('장소·날짜·이동 수단을 바꾸면 일정도 함께 바뀝니다.'),
                style: label(context, color: k.fgMuted),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OreumButton(
                      block: true,
                      variant: ButtonVariant.secondary,
                      onPressed: () => ctx.goTab(CourseTab.basket),
                      child: Text(t('담은 장소 수정'), textAlign: TextAlign.center),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OreumButton(
                      block: true,
                      variant: ButtonVariant.secondary,
                      onPressed: () => ctx.goTab(CourseTab.course),
                      child: Text(t('일정 정보 수정'), textAlign: TextAlign.center),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      if (schedule != null) {
        children.add(Pad(top: 40, child: _days(context, schedule)));
      }
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Pad(
            child: Disclosure(
              boxed: false,
              title: t('일정 동선 지도'),
              child: CourseBuilderMap(ctx: ctx),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _booking(BuildContext context) {
    final k = context.tokens;
    final groups = [
      (key: 'rent', label: t('렌터카'), links: Booking.rent),
      (key: 'stay', label: t('숙박 예약'), links: Booking.stay),
    ];
    Widget bookBtn(
      String text,
      VoidCallback onTap, {
      bool on = false,
      String? icon,
    }) => Pressable(
      onTap: onTap,
      selected: on,
      borderRadius: BorderRadius.circular(16),
      builder: (_, s) => Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: on ? k.primaryWeak : (s.hovered ? k.line : k.fill),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: label(
                  context,
                  color: on ? k.primaryStrong : k.fg,
                  w: FontWeight.w600,
                ),
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 4),
              OreumIcon(icon, size: 16, color: k.fgMuted),
            ],
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t('예매'), style: sectionTitle(context)),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final (i, l) in [Booking.air, Booking.ship].indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: bookBtn(
                  t(l.label),
                  () => openLink(context, l.href),
                  icon: 'external-link',
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final (i, g) in groups.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: bookBtn(
                  g.label,
                  () => setState(
                    () => _bookOpen = _bookOpen == g.key ? null : g.key,
                  ),
                  on: _bookOpen == g.key,
                  icon: 'chevron-down',
                ),
              ),
            ],
          ],
        ),
        for (final g in groups)
          if (_bookOpen == g.key)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final l in g.links)
                    LinkChip(t(l.label), l.href, filled: false),
                ],
              ),
            ),
      ],
    );
  }

  Widget _stats(BuildContext context) {
    final k = context.tokens;
    final schedule = ctx.schedule;
    final legs = ctx.legs;
    Widget cell(String name, String value) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: caption(context, color: k.fgSubtle)),
            const SizedBox(height: 2),
            Text(
              value,
              style: body(context, w: FontWeight.w700).copyWith(fontSize: 17),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (schedule != null)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border.symmetric(horizontal: BorderSide(color: k.line)),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cell(t('경유지'), t('{n}곳', {'n': schedule.count})),
                  VerticalDivider(width: 1, color: k.line),
                  cell(t('총 거리'), '${schedule.km}km'),
                  VerticalDivider(width: 1, color: k.line),
                  cell(t('예상 시간 (이동+대기+체류)'), durLabel(schedule.minutes)),
                ],
              ),
            ),
          ),
        if (legs.pending > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: StatusLine(
              t('도로 구간 {n}개를 불러오는 중이에요 — 받는 대로 거리·시간을 바꿔요', {
                'n': legs.pending,
              }),
              leading: const Spinner(size: 14),
            ),
          ),
        if (legs.paused)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: roadRetry(context, legs.retry),
          ),
      ],
    );
  }

  List<Widget> _basket(
    BuildContext context,
    List<CoursePlace> coursePlaces,
    bool hasRoute,
    List<String> dates,
  ) {
    final k = context.tokens;
    final d = ctx.draft;
    return [
      Pad(
        top: 16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('담은 순서와 체류 시간을 확인한 뒤 일정을 생성하세요.'),
              style: label(context, color: k.fgMuted),
            ),
            const SizedBox(height: 12),
            Pressable(
              onTap: () => ctx.goTab(CourseTab.course),
              borderRadius: BorderRadius.circular(12),
              builder: (_, s) => Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: k.fill,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${dateLabel(dates.first)} ~ ${dateLabel(dates.last)} · '
                  '${t(d.local == LocalMode.transit ? '대중교통' : '자동차')} · ${t('일정 정보 수정')}',
                  style: label(context),
                ),
              ),
            ),
            const SizedBox(height: 12),
            OreumButton(
              block: true,
              size: ButtonSize.lg,
              onPressed: !hasRoute || _picking
                  ? null
                  : () => ctx.goTab(CourseTab.itinerary),
              child: Text(t('담은 장소로 일정 생성')),
            ),
            if (_picking)
              TextLink(
                t('일정 정보에서 귀가일 선택을 마쳐 주세요.'),
                onPressed: () => ctx.goTab(CourseTab.course),
              ),
            if (!hasRoute)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  t('방문할 장소를 한 곳 이상 담아 주세요. 숙소는 별도로 반영됩니다.'),
                  style: caption(context),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OreumButton(
                    block: true,
                    variant: ButtonVariant.secondary,
                    onPressed: () => ctx.goTab(CourseTab.recommend),
                    child: Text(t('추천에서 더 담기'), textAlign: TextAlign.center),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OreumButton(
                    block: true,
                    variant: ButtonVariant.secondary,
                    onPressed: () => ctx.goTab(CourseTab.map),
                    child: Text(t('지도에서 더 담기'), textAlign: TextAlign.center),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      Pad(
        top: 32,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('담은 장소 · {n}', {'n': coursePlaces.length}),
              style: sectionTitle(context),
            ),
            const SizedBox(height: 12),
            if (coursePlaces.isEmpty)
              PanelCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('아직 담은 장소가 없어요. 추천이나 지도에서 장소를 담아 주세요.'),
                      style: label(context, color: k.fgMuted),
                    ),
                    const SizedBox(height: 16),
                    OreumButton.icon(
                      variant: ButtonVariant.secondary,
                      icon: 'map',
                      onPressed: () => ctx.goTab(CourseTab.map),
                      child: Text(t('지도에서 장소 담기')),
                    ),
                  ],
                ),
              )
            else
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: panelBox(context),
                child: Column(
                  children: [
                    for (final (i, p) in coursePlaces.indexed) ...[
                      if (i > 0) Divider(height: 1, color: k.line),
                      _BasketRow(
                        ctx: ctx,
                        place: p,
                        index: i,
                        count: coursePlaces.length,
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 20),
            ActionButton(
              tone: 'neutral',
              icon: 'route',
              label: t('동선 정리'),
              desc: t('거리와 날짜별 혼잡 예측을 고려해 정리해요. 숙소는 그대로예요'),
              onPressed:
                  coursePlaces.where((p) => p.cat != CourseCat.stay).length < 3
                  ? null
                  : _onTidy,
            ),
            const SizedBox(height: 12),
            ActionButton(
              tone: 'danger',
              icon: 'trash',
              label: t('코스 비우기'),
              desc: t('담은 장소를 모두 빼요. 날짜·출발지는 남아요'),
              onPressed: coursePlaces.isEmpty ? null : _onClear,
            ),
          ],
        ),
      ),
    ];
  }

  Widget _days(BuildContext context, Schedule schedule) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t('일자별 일정'), style: sectionTitle(context)),
        const SizedBox(height: 16),
        if (schedule.dropped.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 24),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: k.dangerWeak,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OreumIcon('alert', size: 20, color: k.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${t('시간이 모자라 {n}곳은 일정에 넣지 못했어요', {'n': schedule.dropped.length})}: '
                          '${schedule.dropped.map((p) => p.name).join(', ')}',
                          style: label(context, color: k.danger),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          t('날짜를 늘리거나 순서를 바꾸고, 체류 시간을 줄여 보세요'),
                          style: caption(context, color: k.danger),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        for (final (i, day) in schedule.days.indexed) ...[
          if (i > 0) const SizedBox(height: 40),
          DaySection(
            day: day,
            idx: i,
            schedule: schedule,
            ctx: ctx,
            color: DayColors.courseDay(i),
          ),
        ],
      ],
    );
  }
}

/// 「일부 도로 경로를 불러오지 못했습니다.」 + retry.
Widget roadRetry(BuildContext context, VoidCallback retry) {
  final k = context.tokens;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          OreumIcon('alert', size: 14, color: k.danger),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              context.t('일부 도로 경로를 불러오지 못했습니다.'),
              style: micro(context, color: k.danger),
            ),
          ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.only(left: 18),
        child: Text(
          context.t('도로 길찾기 서비스가 잠시 응답하지 않아 직선거리 어림식으로 보여요'),
          style: micro(context, color: k.danger),
        ),
      ),
      TextLink(
        context.t('도로 경로 다시 불러오기'),
        icon: 'refresh',
        small: true,
        onPressed: retry,
      ),
    ],
  );
}

class _BasketRow extends StatelessWidget {
  const _BasketRow({
    required this.ctx,
    required this.place,
    required this.index,
    required this.count,
  });
  final CourseCtx ctx;
  final CoursePlace place;
  final int index;
  final int count;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final p = place, i = index;
    final c = placeCategory(p);
    final isStay = p.cat == CourseCat.stay;
    final stay = stayOf(ctx.draft, p);
    final ov = ctx.draft.stayOv[p.id] != null;
    Widget iconBtn(
      String icon,
      String sem,
      VoidCallback? onTap, {
      bool danger = false,
    }) => Opacity(
      opacity: onTap == null ? 0.3 : 1,
      child: Pressable(
        onTap: onTap,
        semanticLabel: sem,
        borderRadius: BorderRadius.circular(44),
        disabledOpacity: 1,
        builder: (_, s) => Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: s.hovered ? (danger ? k.dangerWeak : k.fill) : null,
          ),
          child: OreumIcon(
            icon,
            size: 18,
            color: s.hovered && danger ? k.danger : k.fgSubtle,
          ),
        ),
      ),
    );
    Widget stepBtn(String icon, String sem, VoidCallback? onTap) => Opacity(
      opacity: onTap == null ? 0.3 : 1,
      child: Pressable(
        onTap: onTap,
        semanticLabel: sem,
        borderRadius: BorderRadius.circular(44),
        disabledOpacity: 1,
        builder: (_, s) => Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: s.hovered ? k.line : k.fill,
          ),
          child: OreumIcon(icon, size: 16, strokeWidth: 2.4, color: k.fgMuted),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 24,
                child: Semantics(
                  label: isStay ? t('숙소로 지정됨') : t('{n}번째', {'n': i + 1}),
                  child: isStay
                      ? const Center(child: CatGlyph(CourseCat.stay, size: 20))
                      : Rank(i + 1),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Pressable(
                  onTap: () => ctx.openPlace(context, p.id),
                  borderRadius: BorderRadius.circular(8),
                  builder: (_, s) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: body(context, w: FontWeight.w700)),
                      Row(
                        children: [
                          if (!isStay) ...[
                            CatGlyph(
                              p.cat,
                              fuel: p.hub?.kind == HubKind.fuel,
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              '${t(c.label)}${isStay ? ' · ${t('숙소 (일정 시간에서 제외)')}' : ''}',
                              style: caption(context, color: k.fgSubtle),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              iconBtn(
                'chevron-up',
                t('{name} 위로 옮기기', {'name': p.name}),
                i > 0 ? () => ctx.store.move(i, i - 1) : null,
              ),
              iconBtn(
                'chevron-down',
                t('{name} 아래로 옮기기', {'name': p.name}),
                i < count - 1 ? () => ctx.store.move(i, i + 1) : null,
              ),
              iconBtn('x', t('{name} 코스에서 빼기', {'name': p.name}), () {
                ctx.store.remove(p.id);
                ctx.flash(t('코스에서 뺐어요: {name}', {'name': p.name}));
              }, danger: true),
            ],
          ),
          if (!isStay)
            Padding(
              padding: const EdgeInsets.only(left: 36, top: 8),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  stepBtn(
                    'minus',
                    t('{name} 체류 시간 15분 줄이기', {'name': p.name}),
                    stay <= stayMin
                        ? null
                        : () => ctx.store.setStay(
                            p.id,
                            p.stay,
                            (stay - stayStep).clamp(stayMin, stayMax),
                          ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 76),
                    child: Text(
                      t('체류 {d}', {'d': durLabel(stay)}),
                      textAlign: TextAlign.center,
                      style: caption(
                        context,
                        color: ov ? k.textPrimary : k.fg,
                        w: FontWeight.w600,
                      ),
                    ),
                  ),
                  stepBtn(
                    'plus',
                    t('{name} 체류 시간 15분 늘리기', {'name': p.name}),
                    stay >= stayMax
                        ? null
                        : () => ctx.store.setStay(
                            p.id,
                            p.stay,
                            (stay + stayStep).clamp(stayMin, stayMax),
                          ),
                  ),
                  if (ov)
                    TextLink(
                      t('추천값으로'),
                      small: true,
                      onPressed: () => ctx.store.setStay(p.id, p.stay, null),
                    )
                  else
                    Text(
                      t('추천 {d}', {'d': durLabel(p.stay)}),
                      style: micro(context),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 🗂 저장한 플랜 목록 (PlanStore.tsx).
class PlanStoreView extends StatelessWidget {
  const PlanStoreView({
    super.key,
    required this.plans,
    required this.currentId,
    required this.today,
    required this.onLoad,
    required this.onDelete,
  });
  final List<SavedPlan> plans;
  final String? currentId;
  final String today;
  final void Function(SavedPlan) onLoad;
  final void Function(SavedPlan) onDelete;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    return Disclosure(
      boxed: false,
      title: t('저장소 보기 ({n})', {'n': plans.length}),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (plans.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: k.fillWeak,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                t('아직 저장한 플랜이 없어요. 이름을 넣고 「코스 저장」을 누르세요.'),
                style: caption(context, color: k.fgSubtle),
              ),
            )
          else
            for (final p in plans)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: k.line)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  p.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: label(context, w: FontWeight.w600),
                                ),
                              ),
                              if (currentId == p.id) ...[
                                const SizedBox(width: 6),
                                OreumBadge(t('보는 중'), tone: BadgeTone.blue),
                              ],
                            ],
                          ),
                          Text(() {
                            final nights = tripDates(p.draft, today).length - 1;
                            return '${t('제주')} · ${nights > 0 ? nightsLabel(nights) : t('당일')} · '
                                '${t('{n}곳', {'n': p.draft.placeIds.length})} · '
                                '${Kst.stamp(p.savedAt).split(' ').first}';
                          }(), style: caption(context, color: k.fgSubtle)),
                        ],
                      ),
                    ),
                    MiniChip(label: t('불러오기'), onPressed: () => onLoad(p)),
                    Pressable(
                      onTap: () => onDelete(p),
                      semanticLabel: t('{name} 삭제', {'name': p.name}),
                      borderRadius: BorderRadius.circular(40),
                      builder: (_, s) => SizedBox(
                        width: 40,
                        height: 40,
                        child: Center(
                          child: OreumIcon(
                            'trash',
                            size: 18,
                            color: s.hovered ? k.danger : k.fgSubtle,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 8),
          Text(
            t('코스는 로그인한 계정에 저장돼요. 다른 기기에서도 로그인하면 불러올 수 있어요.'),
            style: micro(context),
          ),
        ],
      ),
    );
  }
}
