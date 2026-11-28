/// ③ 지역 보고서 (client/features/rules/ReportView.tsx) — 4 scopes × 3
/// audiences (udo), the region map, the overtourism panel, sections with
/// tables · statements · ideas, open questions and the numbered citations.
/// Printing opens the web page (webLinkOnly).
library;

import 'package:flutter/material.dart';

import '../../../i18n/i18n.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/buttons.dart';
import '../../../ui/common.dart' show openLink;
import '../../../ui/containers.dart';
import '../../../ui/inputs.dart';
import '../../../ui/pressable.dart';
import '../engine/data.dart';
import '../engine/eco.dart' show EcoRuleLink;
import '../engine/json.dart';
import '../engine/region_map.dart';
import '../engine/report.dart';
import '../engine/verdict.dart';
import 'overtourism_panel.dart';
import 'parts.dart';
import 'region_map_view.dart';
import 'wrap_segmented.dart';

/// The web report page (print · PDF happen there).
String reportWebUrl(String scope) {
  final q = scope == 'udo' ? 'rules=report' : 'rules=report&scope=$scope';
  return 'https://www.oreumit.com/?$q';
}

class ReportView extends StatefulWidget {
  const ReportView({
    super.key,
    required this.scope,
    required this.onScope,
    required this.audience,
    required this.onAudience,
    required this.today,
    required this.onOpenRule,
  });
  final String scope;
  final ValueChanged<String> onScope;
  final String audience;
  final ValueChanged<String> onAudience;
  final String today;
  final ValueChanged<EcoRuleLink> onOpenRule;

  @override
  State<ReportView> createState() => _ReportViewState();
}

class _ReportViewState extends State<ReportView> {
  String? focus;
  final _citeKeys = <int, GlobalKey>{};
  final _sourceKeys = <String, GlobalKey>{};

  late Report report = _build();

  Report _build() =>
      buildScopeReport(widget.scope, widget.audience, widget.today);

  @override
  void didUpdateWidget(ReportView old) {
    super.didUpdateWidget(old);
    if (old.scope != widget.scope ||
        old.audience != widget.audience ||
        old.today != widget.today) {
      report = _build();
    }
  }

  void _selectRegion(String id) {
    setState(() => focus = id);
    widget.onScope(regionScope(id));
  }

  void _jump(GlobalKey? key) {
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 250),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final r = report;
    final index = {for (final (i, c) in r.citations.indexed) c.key: i + 1};
    final refIds = <String>[];
    for (final s in r.sections) {
      for (final st in s.statements) {
        for (final id in st.sourceRefs) {
          if (!refIds.contains(id)) refIds.add(id);
        }
      }
    }
    final refs = [for (final id in refIds) ?rulesData.getSource(id)];
    final refNo = {for (final (i, row) in refs.indexed) row['id']: i + 1};

    final controls = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 12,
      runSpacing: 12,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 576),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              WrapSegmented<String>(
                key: const ValueKey('rules-report-scope'),
                label: context.t('보고서 대상'),
                value: widget.scope,
                onChanged: (v) {
                  setState(() => focus = null);
                  widget.onScope(v);
                },
                options: [
                  for (final s in reportScopes)
                    SelectOption(s.value, context.t(s.label)),
                ],
              ),
              if (widget.scope == 'udo') ...[
                const SizedBox(height: 12),
                WrapSegmented<String>(
                  key: const ValueKey('rules-report-audience'),
                  label: context.t('독자'),
                  value: widget.audience,
                  onChanged: widget.onAudience,
                  options: [
                    for (final a in audiences)
                      SelectOption(a.value, context.t(a.label)),
                  ],
                ),
              ],
            ],
          ),
        ),
        OreumButton.icon(
          icon: 'download',
          variant: ButtonVariant.outline,
          size: ButtonSize.sm,
          onPressed: () => openLink(context, reportWebUrl(widget.scope)),
          child: Text(context.t('인쇄·PDF로 저장')),
        ),
      ],
    );

    final header = OreumCard.compact(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              msgText(context, r.title),
              style: UiText.sectionTitle(k),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.t('작성일 {a} · 정보 기준일 {b}', {
              'a': r.today,
              'b': r.asOf.sourceRetrievedAt ?? r.asOf.cardExtractedAt ?? '—',
            }),
            style: OreumType.caption.copyWith(
              color: k.fgMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 8),
          NoteBox(
            color: k.warningWeak,
            child: Text(
              msgText(context, r.disclaimer),
              style: OreumType.label.copyWith(color: k.fg),
            ),
          ),
        ],
      ),
    );

    final children = <Widget>[
      controls,
      header,
      RegionMapView(
        today: widget.today,
        selected: widget.scope,
        focus: focus,
        onSelect: _selectRegion,
      ),
      OvertourismPanel(
        scope: widget.scope,
        focus: focus,
        onSelect: _selectRegion,
      ),
      for (final section in r.sections)
        _Section(
          key: ValueKey('rules-report-${section.id}'),
          section: section,
          index: index,
          refNo: refNo,
          onCite: (n) => _jump(_citeKeys[n]),
          onSource: (id) => _jump(_sourceKeys[id]),
          onOpenIdea: (idea) => widget.onOpenRule(
            idea.visit != null
                ? EcoRuleLink.check(idea.visit!)
                : EcoRuleLink.plan(idea.plan!),
          ),
        ),
      if (r.openQuestions.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(context.t('열린 질문'), style: UiText.sectionTitle(k)),
            ),
            for (final q in r.openQuestions) ...[
              const SizedBox(height: 8),
              OreumCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Original(
                      q.cardTitle,
                      pair: true,
                      style: OreumType.caption.copyWith(color: k.fgSubtle),
                    ),
                    const SizedBox(height: 4),
                    Original(
                      q.question,
                      style: OreumType.label.copyWith(color: k.fg),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      if (r.citations.isNotEmpty || refs.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${context.t('인용 목록')} '),
                  TextSpan(
                    text: '${r.citations.length}',
                    style: UiText.meta(k),
                  ),
                ],
              ),
              style: UiText.sectionTitle(k),
            ),
            for (final (i, c) in r.citations.indexed) ...[
              const SizedBox(height: 8),
              KeyedSubtree(
                key: _citeKeys.putIfAbsent(i + 1, () => GlobalKey()),
                child: CitationBox(c: c, index: i + 1),
              ),
            ],
            if (refs.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                context.t('참고한 수집 대상 항목'),
                style: OreumType.label
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fg),
              ),
              for (final row in refs) ...[
                const SizedBox(height: 8),
                OreumCard(
                  key: _sourceKeys.putIfAbsent(
                    js(row['id']) ?? '',
                    () => GlobalKey(),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: OreumTag(
                                  context.t('참고 {n}', {'n': refNo[row['id']]}),
                                ),
                              ),
                            ),
                            ...originalSpans(
                              context,
                              js(row['name']) ?? '',
                              pair: true,
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                color: k.fg,
                              ),
                            ),
                          ],
                        ),
                        style: OreumType.label,
                      ),
                      const SizedBox(height: 4),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text:
                                  '${checkStatusLabel.containsKey(row['check_status']) ? context.t(checkStatusLabel[row['check_status']]!) : row['check_status']} · ',
                            ),
                            ...originalSpans(
                              context,
                              (js(row['note']) ?? '').isNotEmpty
                                  ? js(row['note'])!
                                  : (js(row['udo_relevance']) ?? ''),
                            ),
                            TextSpan(
                              text:
                                  ' · ${context.t('관측 {date}', {'date': js(row['observed_on']) ?? ''})}',
                            ),
                          ],
                        ),
                        style: OreumType.caption.copyWith(color: k.fgSubtle),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
    ];
    return Column(
      key: ValueKey('rules-report-${r.scope}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 32),
          children[i],
        ],
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.section,
    required this.index,
    required this.refNo,
    required this.onCite,
    required this.onSource,
    required this.onOpenIdea,
  });
  final ReportSection section;
  final Map<String, int> index;
  final Map<Object?, int> refNo;
  final ValueChanged<int> onCite;
  final ValueChanged<String> onSource;
  final ValueChanged<ReportIdea> onOpenIdea;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final s = section;
    final parts = <Widget>[
      Semantics(
        header: true,
        child: Text(msgText(context, s.title), style: UiText.sectionTitle(k)),
      ),
      if (s.lead != null)
        Text(msgText(context, s.lead!), style: UiText.desc(k)),
      for (final table in s.tables)
        ScrollTable(
          caption: Text(msgText(context, table.caption)),
          columns: [for (final c in table.columns) msgText(context, c)],
          rows: [
            for (final row in table.rows)
              [for (final cell in row) _CellView(cell)],
          ],
        ),
      if (s.statements.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, st) in s.statements.indexed) ...[
              if (i > 0) const SizedBox(height: 8),
              _StatementCard(
                st: st,
                index: index,
                refNo: refNo,
                onCite: onCite,
                onSource: onSource,
              ),
            ],
          ],
        ),
      if (s.ideas.isNotEmpty)
        LayoutBuilder(
          builder: (context, box) {
            final two = context.screen.md;
            final w = two ? (box.maxWidth - 12) / 2 : box.maxWidth;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final idea in s.ideas)
                  SizedBox(
                    width: w,
                    child: _IdeaCard(
                      idea: idea,
                      onOpen: () => onOpenIdea(idea),
                    ),
                  ),
              ],
            );
          },
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) const SizedBox(height: 16),
          parts[i],
        ],
      ],
    );
  }
}

final _isoStart = RegExp(r'^\d{4}-\d{2}-\d{2}');

class _CellView extends StatelessWidget {
  const _CellView(this.cell);
  final Cell cell;

  @override
  Widget build(BuildContext context) => switch (cell) {
    MsgCell(:final msg) => Text(msgText(context, msg)),
    OriginalCell(:final original, :final pair) => Original(
      original,
      pair: pair,
    ),
    TextCell(:final text) => Text(text, softWrap: !_isoStart.hasMatch(text)),
  };
}

class _StatementCard extends StatelessWidget {
  const _StatementCard({
    required this.st,
    required this.index,
    required this.refNo,
    required this.onCite,
    required this.onSource,
  });
  final Statement st;
  final Map<String, int> index;
  final Map<Object?, int> refNo;
  final ValueChanged<int> onCite;
  final ValueChanged<String> onSource;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final kind = switch (st.kind) {
      StatementKind.fact => OreumBadge(
        context.t('근거 있음'),
        tone: BadgeTone.green,
      ),
      StatementKind.unknown => OreumBadge(
        context.t('확인 필요'),
        tone: BadgeTone.slate,
      ),
      StatementKind.meta => OreumBadge(
        context.t('자료 상태'),
        tone: BadgeTone.amber,
      ),
      StatementKind.measure =>
        st.basis.isNotEmpty
            ? OreumBadge(context.t('제안 · 근거 있음'), tone: BadgeTone.blue)
            : OreumBadge(context.t('근거 없음, 제안'), tone: BadgeTone.purple),
    };
    Widget chip(String text, VoidCallback? onTap) => Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      builder: (context, s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: s.hovered ? k.primaryWeak : k.fill,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: OreumType.micro
              .weight(FontWeight.w500)
              .copyWith(color: k.fgMuted),
        ),
      ),
    );
    return OreumCard(
      key: ValueKey('statement-${st.kind.name}'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              kind,
              Text(
                msgText(context, st.text),
                style: OreumType.label.copyWith(color: k.fg, height: 1.625),
              ),
            ],
          ),
          if (st.originals != null && st.originals!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final o in st.originals!)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: k.fill,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Original(
                      o,
                      style: OreumType.caption.copyWith(color: k.fgMuted),
                    ),
                  ),
              ],
            ),
          ],
          if (st.basis.isNotEmpty || st.sourceRefs.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in st.basis)
                  chip(
                    context.t('근거 {n}', {'n': index[c.key] ?? '—'}),
                    index[c.key] == null ? null : () => onCite(index[c.key]!),
                  ),
                for (final id in st.sourceRefs)
                  chip(
                    refNo.containsKey(id)
                        ? context.t('참고 {n}', {'n': refNo[id]})
                        : context.t('수집 대상 목록'),
                    refNo.containsKey(id) ? () => onSource(id) : null,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _IdeaCard extends StatelessWidget {
  const _IdeaCard({required this.idea, required this.onOpen});
  final ReportIdea idea;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final check = idea.check;
    return OreumCard.compact(
      key: ValueKey('rules-idea-${idea.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(msgText(context, idea.title), style: UiText.cardTitle(k)),
              if (!idea.recommend)
                OreumBadge(context.t('권하지 않음'), tone: BadgeTone.red),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            msgText(context, idea.description),
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                context.t('결과'),
                style: OreumType.caption.copyWith(color: k.fgSubtle),
              ),
              VerdictLine(
                finalValue: check.finalVerdict.value,
                preliminary: check.preliminary.value,
                referenceOnly: check.preliminary.referenceOnly,
              ),
            ],
          ),
          const SizedBox(height: 12),
          DefaultTextStyle.merge(
            style: OreumType.label.copyWith(color: k.fgMuted),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (check.premise != null)
                  Text(
                    msgText(context, check.premise!),
                    style: TextStyle(fontWeight: FontWeight.w500, color: k.fg),
                  ),
                for (final m in check.preliminary.summary)
                  Text(msgText(context, m)),
              ],
            ),
          ),
          if (idea.note != null) ...[
            const SizedBox(height: 12),
            Text(
              '※ ${msgText(context, idea.note!)}',
              style: OreumType.caption.copyWith(color: k.fgSubtle),
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: TextLinkButton(
              onTap: onOpen,
              trailingIcon: 'chevron-right',
              child: Text(context.t('판정 자세히 보기')),
            ),
          ),
        ],
      ),
    );
  }
}
