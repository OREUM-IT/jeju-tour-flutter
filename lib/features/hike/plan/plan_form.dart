/// 등반 플래너 조건 입력 (client/features/plan/PlanForm.tsx + StagePicker.tsx).
/// [wide]: the main screen's wide card; panel: the result's left column.
library;

import 'package:flutter/material.dart';

import '../../../core/kst.dart';
import '../../../i18n/i18n.dart';
import '../../../models/json.dart';
import '../../../models/meta.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/buttons.dart';
import '../../../ui/feedback.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/inputs.dart';
import '../../../ui/pressable.dart';
import '../../../ui/selection.dart';
import '../peaks.dart';
import 'plan_form_state.dart';

class PlanForm extends StatelessWidget {
  const PlanForm({
    super.key,
    required this.form,
    required this.onChanged,
    required this.meta,
    required this.onSubmit,
    required this.loading,
    this.wide = false,
  });
  final PlanFormState form;
  final ValueChanged<PlanFormState> onChanged;
  final Meta? meta;
  final VoidCallback onSubmit;
  final bool loading;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final screen = context.screen;
    final challenge = form.mode == PlanMode.challenge;
    final hubs = meta?.hubs.isNotEmpty == true
        ? meta!.hubs
        : const <JsonMap>[
            {'id': 'airport', 'name': '제주국제공항'},
          ];
    final hubOptions = [
      for (final h in hubs)
        SelectOption(asString(h['id']), t(asString(h['name']))),
    ];
    // An unknown hub (meta not loaded yet) still shows as a choice.
    if (!hubOptions.any((o) => o.value == form.hub)) {
      hubOptions.insert(0, SelectOption(form.hub, t(form.hub)));
    }

    // wide: 2 columns from sm, 4 from lg. panel: 1 column on phones and in
    // the 300 px desktop column, 2 at middle widths.
    final cols = wide
        ? (screen.lg ? 4 : (screen.sm ? 2 : 1))
        : (screen.sm && !screen.lg ? 2 : 1);

    Widget grid(List<Widget> cells, {List<int> spans = const []}) =>
        _Grid(cols: cols, spans: spans, children: cells);
    final spanLast = wide ? 1 : 2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(t('챌린지 참여 여부')),
        Semantics(
          label: t('챌린지 참여 여부'),
          child: _Grid(
            cols: wide && screen.sm ? 2 : 1,
            gap: 8,
            children: [
              for (final m in planModes)
                _ModeCard(
                  title: t(m.title),
                  body: t(m.body),
                  on: form.mode == m.id,
                  onTap: () => onChanged(form.copyWith(mode: m.id)),
                ),
            ],
          ),
        ),
        if (challenge) ...[
          const SizedBox(height: 20),
          StagePicker(
            value: form.stages,
            onChanged: (v) => onChanged(form.copyWith(stages: v)),
            nights: int.tryParse(form.nights) ?? 0,
            compact: !wide,
          ),
        ],
        const SizedBox(height: 20),
        grid(
          [
            OreumSelect<String>(
              label: t('기간'),
              value: form.nights,
              options: [
                for (final n in [1, 2, 3, 4])
                  SelectOption('$n', nightsLabel(n, context.appLocale)),
              ],
              onChanged: (v) => onChanged(form.copyWith(nights: v)),
            ),
            _PickerField(
              label: t('출발일'),
              value: form.startDate,
              onTap: () => _pickDate(context),
            ),
            OreumSelect<String>(
              label: t('출발지'),
              value: form.hub,
              options: hubOptions,
              onChanged: (v) => onChanged(form.copyWith(hub: v)),
            ),
            Segmented<String>(
              label: t('이동'),
              value: form.transport,
              options: [
                SelectOption('rent', t('렌터카')),
                SelectOption('bus', t('버스')),
              ],
              onChanged: (v) => onChanged(form.copyWith(transport: v)),
            ),
          ],
          spans: [1, 1, 1, spanLast],
        ),
        const SizedBox(height: 20),
        grid(
          [
            _PickerField(
              label: t('도착 시각'),
              value: form.arrivalTime,
              onTap: () => _pickTime(context, form.arrivalTime, (v) {
                onChanged(form.copyWith(arrivalTime: v));
              }),
            ),
            _PickerField(
              label: t('귀가 시각'),
              value: form.departTime,
              onTap: () => _pickTime(context, form.departTime, (v) {
                onChanged(form.copyWith(departTime: v));
              }),
            ),
            OreumSelect<String>(
              label: t('한라산 등산로'),
              value: planTrails.any((x) => x.value == form.trailPref)
                  ? form.trailPref
                  : 'fastest',
              options: [
                for (final x in planTrails) SelectOption(x.value, t(x.label)),
              ],
              onChanged: (v) => onChanged(form.copyWith(trailPref: v)),
            ),
            Segmented<String>(
              label: t('걷는 속도'),
              value: form.pace,
              options: [
                SelectOption('easy', t('천천히')),
                SelectOption('normal', t('보통')),
                SelectOption('fast', t('빠르게')),
              ],
              onChanged: (v) => onChanged(form.copyWith(pace: v)),
            ),
          ],
          spans: [1, 1, 1, spanLast],
        ),
        const SizedBox(height: 12),
        _Check(
          label: t('날씨 나쁘면 등반일 바꾸기'),
          value: form.autoSwap,
          onChanged: (v) => onChanged(form.copyWith(autoSwap: v)),
        ),
        const SizedBox(height: 20),
        _Grid(
          cols: wide && screen.sm ? 2 : 1,
          gap: 12,
          children: [
            TagInput(
              label: t('가고 싶은 곳'),
              value: form.places,
              hint: t('성산일출봉'),
              max: planTagMax,
              suggestions: const ['성산일출봉', '우도', '오설록', '협재해수욕장'],
              onChanged: (v) => onChanged(form.copyWith(places: v)),
            ),
            TagInput(
              label: t('먹고 싶은 것'),
              value: form.foods,
              hint: t('흑돼지'),
              max: planTagMax,
              suggestions: const ['흑돼지', '갈치조림', '고기국수'],
              onChanged: (v) => onChanged(form.copyWith(foods: v)),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: wide && screen.sm ? null : double.infinity,
            child: OreumButton(
              size: ButtonSize.lg,
              block: !(wide && screen.sm),
              onPressed: loading ? null : onSubmit,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: wide && screen.sm ? 28 : 0,
                ),
                child: loading
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Spinner(color: Colors.white),
                          const SizedBox(width: 6),
                          Text(t('조회 중…')),
                        ],
                      )
                    : Text(t('일정 조회')),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final today = Kst.parseDate(Kst.today())!;
    final current = Kst.parseDate(form.startDate) ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(today) ? today : current,
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today.add(const Duration(days: 730)),
    );
    if (picked != null) {
      onChanged(form.copyWith(startDate: Kst.isoDate(picked)));
    }
  }

  Future<void> _pickTime(
    BuildContext context,
    String value,
    ValueChanged<String> set,
  ) async {
    final m = Kst.minutesOf(value) ?? 600;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    if (picked != null) set(Kst.hhmm(picked.hour * 60 + picked.minute));
  }
}

/// A grid row of [cols] equal columns; [spans] widen cells (clamped).
class _Grid extends StatelessWidget {
  const _Grid({
    required this.cols,
    required this.children,
    this.spans = const [],
    this.gap = 12,
  });
  final int cols;
  final List<Widget> children;
  final List<int> spans;
  final double gap;

  @override
  Widget build(BuildContext context) {
    if (cols <= 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            children[i],
          ],
        ],
      );
    }
    final rows = <List<(Widget, int)>>[];
    var row = <(Widget, int)>[];
    var used = 0;
    for (var i = 0; i < children.length; i++) {
      final span = (i < spans.length ? spans[i] : 1).clamp(1, cols);
      if (used + span > cols) {
        rows.add(row);
        row = [];
        used = 0;
      }
      row.add((children[i], span));
      used += span;
    }
    if (row.isNotEmpty) rows.add(row);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) SizedBox(height: gap),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < rows[r].length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                Expanded(flex: rows[r][i].$2, child: rows[r][i].$1),
              ],
              if (rows[r].fold<int>(0, (a, b) => a + b.$2) < cols) ...[
                SizedBox(width: gap),
                Expanded(
                  flex: cols - rows[r].fold<int>(0, (a, b) => a + b.$2),
                  child: const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// Date / time field — FIELD look, opens the platform picker.
class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.value,
    required this.onTap,
  });
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(label),
        Pressable(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          semanticLabel: '$label $value',
          builder: (context, s) => InputDecorator(
            decoration: oreumFieldDecoration(context),
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: OreumType.body.copyWith(
                color: k.fg,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: () => onChanged(!value),
      toggled: value,
      borderRadius: BorderRadius.circular(8),
      builder: (context, s) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: Checkbox(
                value: value,
                activeColor: k.primary,
                onChanged: (v) => onChanged(v ?? false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(label, style: OreumType.label.copyWith(color: k.fg)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Radio card (role=radio) — primary-weak + primary-bright ring when on.
class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.body,
    required this.on,
    required this.onTap,
  });
  final String title;
  final String body;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final r = BorderRadius.circular(16);
    return Pressable(
      onTap: onTap,
      selected: on,
      borderRadius: r,
      semanticLabel: title,
      builder: (context, s) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: on ? k.primaryWeak : (s.hovered ? k.fillWeak : k.surface),
          borderRadius: r,
          border: Border.all(color: on ? k.primaryBright : k.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 2),
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? k.primary : k.surface,
                border: on ? null : Border.all(color: k.fgDisabled),
              ),
              child: on
                  ? Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: k.surface,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: OreumType.label
                        .weight(FontWeight.w700)
                        .copyWith(color: on ? k.primaryStrong : k.fg),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    style: OreumType.caption.copyWith(color: k.fgMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 도전할 챌린지 단계 (StagePicker) — checkbox cards, 「5단계 모두」.
class StagePicker extends StatelessWidget {
  const StagePicker({
    super.key,
    required this.value,
    required this.onChanged,
    required this.nights,
    this.compact = false,
  });
  final List<String> value;
  final ValueChanged<List<String>> onChanged;
  final int nights;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final screen = context.screen;
    final all = value.length == peaks.length;
    void toggle(String id) => onChanged(
      value.contains(id)
          ? value.where((x) => x != id).toList()
          : [...value, id],
    );
    final cols = compact ? 1 : (screen.lg ? 5 : (screen.sm ? 2 : 1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text.rich(
                TextSpan(
                  style: OreumType.caption
                      .weight(FontWeight.w600)
                      .copyWith(color: k.fgMuted),
                  children: [
                    TextSpan(text: '${t('도전할 챌린지 단계')} '),
                    TextSpan(
                      text: t('(복수 선택)'),
                      style: OreumType.caption.copyWith(color: k.fgSubtle),
                    ),
                  ],
                ),
              ),
              OreumButton(
                size: ButtonSize.sm,
                variant: ButtonVariant.soft,
                onPressed: () =>
                    onChanged(all ? [] : [for (final p in peaks) p.id]),
                child: Text(all ? t('선택 해제') : t('5단계 모두')),
              ),
            ],
          ),
        ),
        _Grid(
          cols: cols,
          gap: 8,
          children: [
            for (final p in peaks)
              _StageCard(
                title: t(peakName(p, t)),
                desc: t(p.desc),
                on: value.contains(p.id),
                onTap: () => toggle(p.id),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          t('선택한 단계를 여행 일정 안에 배치해 드려요.'),
          style: OreumType.caption.copyWith(color: k.fgSubtle),
        ),
        if (value.contains('p1947') && nights == 1)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              t('1박 2일은 백록담이 빠질 수 있습니다.'),
              style: OreumType.caption.copyWith(color: k.warning),
            ),
          ),
      ],
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.title,
    required this.desc,
    required this.on,
    required this.onTap,
  });
  final String title;
  final String desc;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final r = BorderRadius.circular(12);
    return Pressable(
      onTap: onTap,
      toggled: on,
      borderRadius: r,
      semanticLabel: title,
      builder: (context, s) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: on ? k.primaryWeak : (s.hovered ? k.fillWeak : k.surface),
          borderRadius: r,
          border: Border.all(color: on ? k.primaryBright : k.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 2),
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? k.primary : k.surface,
                borderRadius: BorderRadius.circular(6),
                border: on ? null : Border.all(color: k.fgDisabled),
              ),
              child: on
                  ? const OreumIcon(
                      'check',
                      size: 14,
                      strokeWidth: 3,
                      color: Colors.white,
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: OreumType.label
                        .weight(FontWeight.w700)
                        .copyWith(
                          color: on ? k.primaryStrong : k.fg,
                          height: 1.375,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    desc,
                    style: OreumType.caption.copyWith(
                      color: k.fgMuted,
                      height: 1.375,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
