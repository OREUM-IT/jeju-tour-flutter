/// ① 방문 전 체크 · ② 기획 점검 (client/features/rules/CheckViews.tsx) — form
/// on the left (sticky from lg), verdict on the right (below the form on
/// narrower screens). Changing any input recomputes immediately.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../../core/kst.dart';
import '../../../i18n/i18n.dart' hide m2, won;
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/containers.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/inputs.dart';
import '../../../ui/pressable.dart';
import '../../../ui/selection.dart';
import '../engine/business_rules.dart';
import '../engine/conservation_plan.dart';
import '../engine/data.dart';
import '../engine/format.dart';
import '../engine/json.dart';
import '../engine/place_rules.dart';
import '../engine/udo_visit.dart';
import '../engine/verdict.dart';
import 'parts.dart';
import 'result_view.dart';

// ── drafts (kept across tab switches by RulesPage) ───────────────
@immutable
class VisitDraft {
  const VisitDraft({
    required this.date,
    this.mode = '',
    this.fuel = 'combustion',
    this.operator = 'outside',
    this.seats = '',
    this.rental = '',
    this.companions = const [],
    this.stay = false,
    this.longTerm = false,
    this.approval = false,
  });
  final String date;
  final String mode;
  final String fuel;
  final String operator;
  final String seats;
  final String rental;
  final List<String> companions;
  final bool stay;
  final bool longTerm;
  final bool approval;

  factory VisitDraft.empty(String today) => VisitDraft(date: today);

  /// draftOf(input).
  factory VisitDraft.of(VisitInput i) => VisitDraft(
    date: i.date,
    mode: i.mode,
    fuel: i.fuel,
    operator: i.operator,
    seats: i.seats == null || i.seats == 0 ? '' : jsNum(i.seats!),
    rental: i.rental ?? '',
    companions: i.companions,
    stay: i.stay,
    longTerm: i.longTerm,
    approval: i.approval,
  );

  num? get seatsValue =>
      seats.trim().isEmpty ? null : num.tryParse(seats.trim()) ?? double.nan;

  VisitInput toInput() => VisitInput(
    date: date,
    mode: mode,
    fuel: fuel,
    operator: operator,
    seats: seatsValue,
    rental: rental.isEmpty ? null : rental,
    companions: companions,
    stay: stay,
    longTerm: longTerm,
    approval: approval,
  );

  VisitDraft copyWith({
    String? date,
    String? mode,
    String? fuel,
    String? operator,
    String? seats,
    String? rental,
    List<String>? companions,
    bool? stay,
    bool? longTerm,
    bool? approval,
  }) => VisitDraft(
    date: date ?? this.date,
    mode: mode ?? this.mode,
    fuel: fuel ?? this.fuel,
    operator: operator ?? this.operator,
    seats: seats ?? this.seats,
    rental: rental ?? this.rental,
    companions: companions ?? this.companions,
    stay: stay ?? this.stay,
    longTerm: longTerm ?? this.longTerm,
    approval: approval ?? this.approval,
  );
}

String jsNum(num n) => n == n.truncate() ? '${n.toInt()}' : '$n';

@immutable
class PlanDraft {
  const PlanDraft({
    this.activity = '',
    this.actor = 'private',
    this.location = 'unknown',
  });
  final String activity;
  final String actor;
  final String location;

  factory PlanDraft.of(PlanInput i) =>
      PlanDraft(activity: i.activity, actor: i.actor, location: i.location);

  PlanDraft copyWith({String? activity, String? actor, String? location}) =>
      PlanDraft(
        activity: activity ?? this.activity,
        actor: actor ?? this.actor,
        location: location ?? this.location,
      );
}

@immutable
class PlaceDraft {
  const PlaceDraft({
    required this.date,
    this.place = '',
    this.oreum = '',
    this.act = '',
    this.summit = false,
    this.trail = '',
    this.zone = '',
  });
  final String place;
  final String date;
  final String oreum;
  final String act;
  final bool summit;
  final String trail;
  final String zone;

  factory PlaceDraft.empty(String today) => PlaceDraft(date: today);

  PlaceDraft copyWith({
    String? place,
    String? date,
    String? oreum,
    String? act,
    bool? summit,
    String? trail,
    String? zone,
  }) => PlaceDraft(
    place: place ?? this.place,
    date: date ?? this.date,
    oreum: oreum ?? this.oreum,
    act: act ?? this.act,
    summit: summit ?? this.summit,
    trail: trail ?? this.trail,
    zone: zone ?? this.zone,
  );
}

@immutable
class BusinessDraft {
  const BusinessDraft({
    this.topic = 'absolute',
    this.relativeActivity = '',
    this.relativeLocation = 'unknown',
    this.rental = '',
  });
  final String topic;
  final String relativeActivity;
  final String relativeLocation;
  final String rental;

  BusinessDraft copyWith({
    String? topic,
    String? relativeActivity,
    String? relativeLocation,
    String? rental,
  }) => BusinessDraft(
    topic: topic ?? this.topic,
    relativeActivity: relativeActivity ?? this.relativeActivity,
    relativeLocation: relativeLocation ?? this.relativeLocation,
    rental: rental ?? this.rental,
  );
}

// ── layout ───────────────────────────────────────────────────
/// The result anchors (#rules-result, #rules-result-2).
String anchorOf(int i) => i == 0 ? 'rules-result' : 'rules-result-${i + 1}';

/// 입력과 결과를 나란히 — 좁은 화면에서는 입력 아래에 결과. 입력 끝에 판정
/// 요약과 결과로 가는 링크.
class CheckLayout extends StatefulWidget {
  const CheckLayout({
    super.key,
    required this.form,
    required this.results,
    required this.empty,
    this.onOpenCard,
  });
  final List<Widget> form;
  final List<CheckResult> results;
  final Widget empty;
  final ValueChanged<String>? onOpenCard;

  @override
  State<CheckLayout> createState() => _CheckLayoutState();
}

class _CheckLayoutState extends State<CheckLayout> {
  final _anchors = [
    GlobalKey(debugLabel: 'rules-result'),
    GlobalKey(debugLabel: 'rules-result-2'),
  ];

  void _jump(int i) {
    final ctx = _anchors[i.clamp(0, _anchors.length - 1)].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 250),
      alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
    );
  }

  @override
  Widget build(BuildContext context) {
    final lg = context.screen.lg;
    final results = widget.results;
    final summary = results.isEmpty
        ? null
        : results.length == 1
        ? _Summary(result: results.first, onTap: () => _jump(0), lg: lg)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < results.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _Summary(
                  result: results[i],
                  titled: true,
                  onTap: () => _jump(i),
                  lg: lg,
                ),
              ],
            ],
          );
    final form = OreumCard.compact(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final w in [...widget.form, ?summary]) ...[
            w,
            const SizedBox(height: 24),
          ],
        ]..removeLast(),
      ),
    );
    final result = results.isEmpty
        ? widget.empty
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < results.length; i++) ...[
                if (i > 0) const SizedBox(height: 32),
                KeyedSubtree(
                  key: _anchors[i.clamp(0, _anchors.length - 1)],
                  child: ResultView(
                    key: ValueKey(anchorOf(i)),
                    result: results[i],
                    onOpenCard: widget.onOpenCard,
                  ),
                ),
              ],
            ],
          );
    if (!lg) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [form, const SizedBox(height: 24), result],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 5, child: StickyTop(child: form)),
        const SizedBox(width: 24),
        Expanded(flex: 6, child: result),
      ],
    );
  }
}

/// lg:sticky lg:top-20 — keeps [child] at [top] px below the viewport top
/// while its row scrolls by (within the row's height).
class StickyTop extends StatefulWidget {
  const StickyTop({super.key, required this.child, this.top = 16});
  final Widget child;
  final double top;

  @override
  State<StickyTop> createState() => _StickyTopState();
}

class _StickyTopState extends State<StickyTop> {
  ScrollPosition? _position;
  double _dy = 0;
  final _childKey = GlobalKey();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = Scrollable.maybeOf(context)?.position;
    if (p != _position) {
      _position?.removeListener(_update);
      _position = p;
      _position?.addListener(_update);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void dispose() {
    _position?.removeListener(_update);
    super.dispose();
  }

  void _update() {
    if (!mounted) return;
    final self = context.findRenderObject() as RenderBox?;
    final child = _childKey.currentContext?.findRenderObject() as RenderBox?;
    final row = context.findAncestorRenderObjectOfType<RenderFlex>();
    final viewport =
        Scrollable.maybeOf(context)?.context.findRenderObject() as RenderBox?;
    if (self == null ||
        child == null ||
        row == null ||
        viewport == null ||
        !self.attached) {
      return;
    }
    final top = self.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final room = row.size.height - child.size.height;
    final dy = (widget.top - top).clamp(0.0, room < 0 ? 0.0 : room);
    if ((dy - _dy).abs() > .5) setState(() => _dy = dy);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
    return Transform.translate(
      offset: Offset(0, _dy),
      child: KeyedSubtree(key: _childKey, child: widget.child),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.result,
    required this.onTap,
    required this.lg,
    this.titled = false,
  });
  final CheckResult result;
  final VoidCallback onTap;
  final bool lg;
  final bool titled;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      key: const ValueKey('rules-summary'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      builder: (context, s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: k.fill,
          borderRadius: BorderRadius.circular(12),
        ),
        child: DefaultTextStyle.merge(
          style: OreumType.caption.copyWith(color: k.fgMuted),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (titled)
                SizedBox(
                  width: double.infinity,
                  child: Original(
                    result.card.title,
                    pair: true,
                    style: OreumType.micro.copyWith(color: k.fgSubtle),
                  ),
                )
              else
                Text(context.t('결과')),
              VerdictLine(
                finalValue: result.finalVerdict.value,
                preliminary: result.preliminary.value,
                referenceOnly: result.preliminary.referenceOnly,
              ),
              if (!lg)
                Text(
                  '${context.t('결과 보기')} ↓',
                  style: OreumType.caption
                      .weight(FontWeight.w600)
                      .copyWith(color: k.textPrimary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return DashedBox(
      key: const ValueKey('rules-empty'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: DefaultTextStyle.merge(
        style: OreumType.label.copyWith(color: k.fgMuted),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

Widget _strong(BuildContext context, String text) => Text(
  text,
  style: OreumType.label
      .weight(FontWeight.w600)
      .copyWith(color: context.tokens.fg),
);

/// 방문일 — a date field (web `<input type=date>`).
class RulesDateField extends StatelessWidget {
  const RulesDateField({
    super.key,
    required this.value,
    required this.onChanged,
    this.caption,
  });
  final String value;
  final ValueChanged<String> onChanged;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.t('방문일'),
          style: OreumType.label.weight(FontWeight.w600).copyWith(color: k.fg),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: context.screen.sm ? 320 : double.infinity,
            ),
            child: Pressable(
              key: const ValueKey('rules-date'),
              onTap: () async {
                final current =
                    Kst.parseDate(value) ?? Kst.parseDate(Kst.today())!;
                final picked = await showDatePicker(
                  context: context,
                  initialDate: current,
                  firstDate: DateTime.utc(2020),
                  lastDate: DateTime.utc(2100, 12, 31),
                );
                if (picked != null) onChanged(Kst.isoDate(picked));
              },
              borderRadius: BorderRadius.circular(12),
              builder: (context, s) => Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: k.fill,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        value.isEmpty ? '—' : value,
                        style: OreumType.body.copyWith(
                          color: k.fg,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    OreumIcon('calendar', size: 20, color: k.fgSubtle),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (caption != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              caption!,
              style: OreumType.caption.copyWith(color: k.fgMuted),
            ),
          ),
      ],
    );
  }
}

Widget _alertList(BuildContext context, List<Msg> issues) {
  final k = context.tokens;
  return Semantics(
    liveRegion: true,
    child: NoteBox(
      color: k.dangerWeak,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final m in issues)
            Text(
              msgText(context, m),
              style: OreumType.label.copyWith(color: k.danger),
            ),
        ],
      ),
    ),
  );
}

// ── 우도 ─────────────────────────────────────────────────────
class _SeatsField extends StatefulWidget {
  const _SeatsField({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_SeatsField> createState() => _SeatsFieldState();
}

class _SeatsFieldState extends State<_SeatsField> {
  late final _c = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_SeatsField old) {
    super.didUpdateWidget(old);
    if (widget.value != _c.text) _c.text = widget.value;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.t('승차정원'),
          style: OreumType.label.weight(FontWeight.w600).copyWith(color: k.fg),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            SizedBox(
              width: 128,
              child: OreumInput(
                key: const ValueKey('rules-seats'),
                semanticLabel: context.t('승차정원'),
                controller: _c,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                onChanged: widget.onChanged,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              context.t('인승'),
              style: OreumType.label.copyWith(color: k.fgMuted),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            context.t('자동차 등록증에 적힌 승차정원'),
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
        ),
      ],
    );
  }
}

class VisitCheck extends StatelessWidget {
  const VisitCheck({
    super.key,
    required this.draft,
    required this.onChanged,
    required this.today,
    required this.onOpenCard,
    this.header,
  });
  final VisitDraft draft;
  final ValueChanged<VisitDraft> onChanged;
  final String today;
  final ValueChanged<String> onOpenCard;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final card = rulesData.requireCard(udoVehicleCardId);
    final d = draft;
    final issues = d.mode.isNotEmpty
        ? visitInputIssues(mode: d.mode, seats: d.seatsValue, rental: d.rental)
        : <Msg>[];
    if (!isIsoDate(d.date)) issues.add(const Msg('방문일은 실제 날짜로 입력하세요.'));
    final result = d.mode.isNotEmpty && issues.isEmpty
        ? checkVisit(d.toInput(), today)
        : null;
    final vehicle = d.mode == 'rental_car' || d.mode == 'charter_bus';
    final flags = {
      if (d.stay) 'stay',
      if (d.longTerm) 'longTerm',
      if (d.approval) 'approval',
    };
    final form = <Widget>[
      ?header,
      RulesDateField(
        value: d.date,
        onChanged: (v) => onChanged(d.copyWith(date: v)),
        caption: context.t('공고문의 제한기간({range})과 비교해요.', {
          'range': '${card.validFrom ?? '…'} ~ ${card.validUntil ?? '…'}',
        }),
      ),
      FieldGroup(
        legend: '어떻게 다니나요?',
        child: ChoiceGrid(
          name: 'mode',
          options: visitModes,
          selected: {d.mode},
          onChanged: (v, _) => onChanged(d.copyWith(mode: v)),
        ),
      ),
      if (d.mode == 'rental_car')
        FieldGroup(
          legend: '렌터카 연료',
          child: ChoiceGrid(
            name: 'fuel',
            options: fuels,
            selected: {d.fuel},
            columnsNarrow: 2,
            onChanged: (v, _) => onChanged(d.copyWith(fuel: v)),
          ),
        ),
      if (vehicle)
        FieldGroup(
          legend: '업체 위치',
          hint: '차를 빌린 업체·운송사의 등록된 본거지와 차고지',
          child: ChoiceGrid(
            name: 'operator',
            options: operators,
            selected: {d.operator},
            columnsSm: 3,
            onChanged: (v, _) => onChanged(d.copyWith(operator: v)),
          ),
        ),
      if (d.mode == 'charter_bus')
        _SeatsField(
          value: d.seats,
          onChanged: (v) => onChanged(d.copyWith(seats: v)),
        ),
      if (d.mode == 'udo_rental')
        FieldGroup(
          legend: '빌리는 이동수단',
          hint: '우도면 안에서 대여 목적으로 운행하는 이동수단',
          child: ChoiceGrid(
            name: 'rental',
            options: udoRentals,
            selected: {d.rental},
            onChanged: (v, _) => onChanged(d.copyWith(rental: v)),
          ),
        ),
      if (d.mode == 'rental_car')
        FieldGroup(
          legend: '해당하는 것',
          hint: '해당하면 반입 허용 예외를 봐요. 증빙이 필요해요.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.t('함께 가는 사람(본인 포함)'),
                style: OreumType.caption
                    .weight(FontWeight.w500)
                    .copyWith(color: k.fgMuted),
              ),
              const SizedBox(height: 8),
              ChoiceGrid(
                name: 'companion',
                checkbox: true,
                options: [for (final c in companions) Choice(c.value, c.label)],
                selected: d.companions.toSet(),
                onChanged: (v, checked) => onChanged(
                  d.copyWith(
                    companions: checked
                        ? [...d.companions, v]
                        : d.companions.where((c) => c != v).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ChoiceGrid(
                name: 'flags',
                checkbox: true,
                options: const [
                  Choice('stay', '우도면 안 숙박시설 이용'),
                  Choice('longTerm', '6개월 이상 장기 대여', '제주도민 또는 우도면 사업장 등록자'),
                  Choice('approval', '도지사(시장) 승인 받음', '주민복리·농사·취재 등'),
                ],
                selected: flags,
                onChanged: (v, checked) => onChanged(switch (v) {
                  'stay' => d.copyWith(stay: checked),
                  'longTerm' => d.copyWith(longTerm: checked),
                  _ => d.copyWith(approval: checked),
                }),
              ),
            ],
          ),
        ),
      if (issues.isNotEmpty) _alertList(context, issues),
    ];
    final until = card.validUntil ?? today;
    final examples = <(String, VisitInput)>[
      ('본섬 내연기관 렌터카', VisitInput(date: until)),
      ('전기 렌터카', VisitInput(date: until, fuel: 'electric')),
      ('렌터카 + 7세 아이', VisitInput(date: until, companions: const ['child7'])),
      ('15인승 전세버스', VisitInput(date: until, mode: 'charter_bus', seats: 15)),
      ('우도 전동킥보드', VisitInput(date: until, mode: 'udo_rental', rental: 'pm')),
    ];
    return CheckLayout(
      form: form,
      results: [?result],
      onOpenCard: onOpenCard,
      empty: _Empty(
        children: [
          _strong(context, context.t('이동수단을 고르면 판정이 나와요.')),
          const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${context.t('예시로 시작하기')} · '),
                TextSpan(
                  text: context.t('예시는 공고문의 제한기간 마지막 날({date})을 방문일로 써요.', {
                    'date': until,
                  }),
                  style: OreumType.caption,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, input) in examples)
                OreumChip(
                  label: context.t(label),
                  onPressed: () => onChanged(VisitDraft.of(input)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── 절대보전지역 ──────────────────────────────────────────────
class PlanCheck extends StatelessWidget {
  const PlanCheck({
    super.key,
    required this.draft,
    required this.onChanged,
    required this.today,
    required this.onOpenCard,
    this.header,
  });
  final PlanDraft draft;
  final ValueChanged<PlanDraft> onChanged;
  final String today;
  final ValueChanged<String> onOpenCard;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final card = rulesData.requireCard(conservationCardId);
    final d = draft;
    final result = d.activity.isNotEmpty
        ? checkPlan(
            PlanInput(
              activity: d.activity,
              actor: d.actor,
              location: d.location,
            ),
            today,
          )
        : null;
    final udoArea = jn(
      jm(jm(card.targetArea?['designated_areas'])?['udo'])?['absolute_m2'],
    );
    Json? e5;
    for (final e in jml(card.permitExceptions?['items'])) {
      if (e['id'] == 'E5') e5 = e;
    }
    final relevant = [
      for (final i in jml(jm(e5?['detail'])?['items']))
        if (i['tourism_relevant'] == true) i,
    ];
    final form = <Widget>[
      ?header,
      FieldGroup(
        legend: '기획 유형',
        child: ChoiceGrid(
          name: 'activity',
          options: activities,
          selected: {d.activity},
          onChanged: (v, _) => onChanged(d.copyWith(activity: v)),
        ),
      ),
      FieldGroup(
        legend: '시행 주체',
        child: ChoiceGrid(
          name: 'actor',
          options: actors,
          selected: {d.actor},
          onChanged: (v, _) => onChanged(d.copyWith(actor: v)),
        ),
      ),
      FieldGroup(
        legend: '위치가 절대보전지역 안인가요?',
        hint: '지정 고시·지형도면(토지이용계획 확인 등)으로 확인했는지',
        child: ChoiceGrid(
          name: 'location',
          options: locations,
          selected: {d.location},
          columnsSm: 3,
          onChanged: (v, _) => onChanged(d.copyWith(location: v)),
        ),
      ),
      if (udoArea != null)
        Text(
          context.t('우도면에는 절대보전지역 {area}가 지정되어 있어요. 어느 필지인지는 지형도면이 있어야 알아요.', {
            'area': m2(udoArea),
          }),
          style: OreumType.caption.copyWith(color: k.fgMuted),
        ),
    ];
    return CheckLayout(
      form: form,
      results: [?result],
      onOpenCard: onOpenCard,
      empty: _Empty(
        children: [
          _strong(context, context.t('기획 유형을 고르면 판정이 나와요.')),
          const SizedBox(height: 16),
          Text(
            context.t('조례 제6조 가운데 관광·탐방과 관련 있어 보이는 호 {n}개', {
              'n': relevant.length,
            }),
            style: OreumType.label
                .weight(FontWeight.w500)
                .copyWith(color: k.fg),
          ),
          const SizedBox(height: 8),
          for (final item in relevant)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Original(js(item['summary']) ?? ''),
            ),
          Text(
            context.t('관련 여부는 카드 작성자의 판단이고 검수하지 않았어요.'),
            style: OreumType.caption.copyWith(color: k.fgSubtle),
          ),
        ],
      ),
    );
  }
}

// ── 어디로 가나요 · 무엇을 점검하나요 ────────────────────────────
class _NameSelect extends StatelessWidget {
  const _NameSelect({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.names,
    required this.placeholder,
    required this.other,
    required this.testKey,
  });
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final List<String> names;
  final String placeholder;
  final String other;
  final String testKey;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.t(label),
          style: OreumType.label.weight(FontWeight.w600).copyWith(color: k.fg),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: context.screen.sm ? 384 : double.infinity,
            ),
            child: OreumSelect<String>(
              key: ValueKey(testKey),
              value: value,
              options: [
                SelectOption('', context.t(placeholder)),
                for (final n in names) SelectOption(n, n),
                SelectOption(otherPlace, context.t(other)),
              ],
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

const _placeHint = {
  '': '가려는 곳을 고르면 그곳의 규제를 확인해요.',
  'oreum': '오름과 하려는 것을 고르면 판정이 나와요.',
  'hallasan': '탐방로를 고르면 판정이 나와요.',
  'fishing': '낚시할 곳을 고르면 판정이 나와요.',
  'harvest': '가려는 곳을 고르면 그곳의 규제를 확인해요.',
};

class VisitHub extends StatelessWidget {
  const VisitHub({
    super.key,
    required this.place,
    required this.onPlace,
    required this.visit,
    required this.onVisit,
    required this.today,
    required this.onOpenCard,
  });
  final PlaceDraft place;
  final ValueChanged<PlaceDraft> onPlace;
  final VisitDraft visit;
  final ValueChanged<VisitDraft> onVisit;
  final String today;
  final ValueChanged<String> onOpenCard;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final p = place;
    final chooser = FieldGroup(
      legend: '어디로 가나요?',
      child: ChoiceGrid(
        name: 'place',
        options: visitPlaces,
        selected: {p.place},
        onChanged: (v, _) => onPlace(p.copyWith(place: v)),
      ),
    );
    if (p.place == 'udo') {
      return VisitCheck(
        header: chooser,
        draft: visit,
        onChanged: onVisit,
        today: today,
        onOpenCard: onOpenCard,
      );
    }
    final dateOk = isIsoDate(p.date);
    final results = <CheckResult>[
      if (dateOk)
        ...switch (p.place) {
          'oreum' when p.oreum.isNotEmpty && p.act.isNotEmpty => checkOreum(
            OreumCheckInput(
              date: p.date,
              oreum: p.oreum,
              act: p.act,
              summit: p.summit,
            ),
            today,
          ),
          'hallasan' when p.trail.isNotEmpty => [
            checkHallasan(HallasanInput(date: p.date, trail: p.trail), today),
          ],
          'fishing' when p.zone.isNotEmpty => [
            checkFishing(FishingInput(date: p.date, zone: p.zone), today),
          ],
          'harvest' => [checkHarvest(today)],
          _ => const <CheckResult>[],
        },
    ];
    final form = <Widget>[
      chooser,
      if (p.place.isNotEmpty && p.place != 'harvest')
        RulesDateField(
          value: p.date,
          onChanged: (v) => onPlace(p.copyWith(date: v)),
        ),
      if (p.place == 'oreum') ...[
        _NameSelect(
          testKey: 'rules-oreum',
          label: '오름',
          value: p.oreum,
          onChanged: (v) => onPlace(p.copyWith(oreum: v, summit: false)),
          names: oreumNames(),
          placeholder: '오름을 고르세요',
          other: '목록에 없는 오름',
        ),
        FieldGroup(
          legend: '무엇을 하나요?',
          child: ChoiceGrid(
            name: 'oreum-act',
            options: oreumActs,
            selected: {p.act},
            onChanged: (v, _) => onPlace(p.copyWith(act: v)),
          ),
        ),
        if (summitOnly(p.oreum))
          ChoiceGrid(
            name: 'oreum-summit',
            checkbox: true,
            columnsSm: 1,
            options: const [Choice('summit', '정상부 봉우리까지 가요')],
            selected: {if (p.summit) 'summit'},
            onChanged: (_, checked) => onPlace(p.copyWith(summit: checked)),
          ),
      ],
      if (p.place == 'hallasan')
        FieldGroup(
          legend: '어느 탐방로인가요?',
          child: ChoiceGrid(
            name: 'trail',
            options: hallasanTrails,
            selected: {p.trail},
            columnsSm: 3,
            onChanged: (v, _) => onPlace(p.copyWith(trail: v)),
          ),
        ),
      if (p.place == 'fishing')
        _NameSelect(
          testKey: 'rules-zone',
          label: '낚시할 곳',
          value: p.zone,
          onChanged: (v) => onPlace(p.copyWith(zone: v)),
          names: fishingZones(),
          placeholder: '낚시통제구역 목록에서 고르세요',
          other: '목록에 없는 곳',
        ),
      if (p.place.isNotEmpty && !dateOk)
        _alertList(context, const [Msg('방문일은 실제 날짜로 입력하세요.')]),
    ];
    return CheckLayout(
      form: form,
      results: results,
      onOpenCard: onOpenCard,
      empty: _Empty(
        children: [
          _strong(context, context.t(_placeHint[p.place] ?? _placeHint['']!)),
          if (p.place.isEmpty) ...[
            const SizedBox(height: 8),
            Text(
              context.t(
                '판정 규칙이 있는 곳은 우도 · 오름 · 한라산 · 낚시 · 해루질이에요. 그 밖의 장소는 규제 카드 탭에서 장소 유형으로 찾아보세요.',
              ),
              style: OreumType.caption.copyWith(color: k.fgMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class PlanHub extends StatelessWidget {
  const PlanHub({
    super.key,
    required this.business,
    required this.onBusiness,
    required this.plan,
    required this.onPlan,
    required this.today,
    required this.onOpenCard,
  });
  final BusinessDraft business;
  final ValueChanged<BusinessDraft> onBusiness;
  final PlanDraft plan;
  final ValueChanged<PlanDraft> onPlan;
  final String today;
  final ValueChanged<String> onOpenCard;

  @override
  Widget build(BuildContext context) {
    final b = business;
    final chooser = FieldGroup(
      legend: '무엇을 점검하나요?',
      child: ChoiceGrid(
        name: 'topic',
        options: planTopics,
        selected: {b.topic},
        columnsSm: 3,
        onChanged: (v, _) => onBusiness(b.copyWith(topic: v)),
      ),
    );
    if (b.topic == 'absolute') {
      return PlanCheck(
        header: chooser,
        draft: plan,
        onChanged: onPlan,
        today: today,
        onOpenCard: onOpenCard,
      );
    }
    final result = b.topic == 'relative' && b.relativeActivity.isNotEmpty
        ? checkRelative(
            RelativeInput(
              activity: b.relativeActivity,
              location: b.relativeLocation,
            ),
            today,
          )
        : b.topic == 'rental' && b.rental.isNotEmpty
        ? checkRental(RentalInput(date: today, action: b.rental), today)
        : null;
    final form = <Widget>[
      chooser,
      if (b.topic == 'relative') ...[
        FieldGroup(
          legend: '기획 유형',
          child: ChoiceGrid(
            name: 'relative-activity',
            options: relativeActivities,
            selected: {b.relativeActivity},
            onChanged: (v, _) => onBusiness(b.copyWith(relativeActivity: v)),
          ),
        ),
        FieldGroup(
          legend: '위치가 상대보전지역 안인가요?',
          hint: '지정 고시·지형도면(토지이용계획 확인 등)으로 확인했는지',
          child: ChoiceGrid(
            name: 'relative-location',
            options: locations,
            selected: {b.relativeLocation},
            columnsSm: 3,
            onChanged: (v, _) => onBusiness(b.copyWith(relativeLocation: v)),
          ),
        ),
      ],
      if (b.topic == 'rental')
        FieldGroup(
          legend: '무엇을 하려고 하나요?',
          hint: '오늘 날짜를 등록제한 기간과 비교해요.',
          child: ChoiceGrid(
            name: 'rental-action',
            options: rentalActions,
            selected: {b.rental},
            onChanged: (v, _) => onBusiness(b.copyWith(rental: v)),
          ),
        ),
    ];
    return CheckLayout(
      form: form,
      results: [?result],
      onOpenCard: onOpenCard,
      empty: _Empty(
        children: [
          _strong(
            context,
            context.t(
              b.topic == 'rental'
                  ? '하려는 것을 고르면 판정이 나와요.'
                  : '기획 유형을 고르면 판정이 나와요.',
            ),
          ),
        ],
      ),
    );
  }
}
