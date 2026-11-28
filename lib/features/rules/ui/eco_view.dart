/// 에코투어리즘 테마 · 뱃지 (client/features/rules/EcoView.tsx) — items with a
/// self-check badge (level · state), the regulation checks they touch, and
/// links to the full verdict. The badge never says 인증/공인; the
/// 「자체 확인 표시이며 정부 인증이 아니에요.」 notice is always shown.
library;

import 'package:flutter/material.dart';

import '../../../i18n/i18n.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/containers.dart';
import '../engine/data.dart';
import '../engine/eco.dart';
import '../engine/json.dart';
import '../engine/verdict.dart';
import 'eco_stamps_view.dart';
import 'overtourism_panel.dart' show RulesDisclosure;
import 'parts.dart';

/// The mandatory badge notice (display_rules).
const notCertification = '자체 확인 표시이며 정부 인증이 아니에요.';

class EcoVerdictBadge extends StatelessWidget {
  const EcoVerdictBadge(this.value, {super.key});
  final String value;

  @override
  Widget build(BuildContext context) {
    final tone = ecoVerdictTone[value];
    final label = isVerdictValue(value) ? verdictLabel(value) : value;
    return ToneBadge(
      tone != null ? context.t(label) : originalLabel(context, value),
      tone: tone ?? Tone.slate,
    );
  }
}

/// 뱃지 — 단계 · 상태, 자체 확인 표시 안내, 이유.
class BadgeMark extends StatelessWidget {
  const BadgeMark({super.key, required this.badge});
  final EcoBadgeResult badge;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      container: true,
      label: context.t('에코투어리즘 뱃지'),
      child: NoteBox(
        key: ValueKey('eco-badge-${badge.state.id}-${badge.level}'),
        color: k.fillWeak,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ToneBadge(
                  context.t(ecoLevelLabel[badge.level]!),
                  tone: badge.level > 0 ? Tone.blue : Tone.slate,
                ),
                ToneBadge(
                  context.t(ecoStateLabel[badge.state]!),
                  tone: ecoStateTone[badge.state]!,
                ),
                Text(
                  context.t(notCertification),
                  key: const ValueKey('eco-badge-notice'),
                  style: OreumType.micro.copyWith(color: k.fgSubtle),
                ),
              ],
            ),
            if (badge.reasons.isNotEmpty) ...[
              const SizedBox(height: 4),
              for (final r in badge.reasons)
                Text(
                  '· ${msgText(context, r.message)}',
                  style: OreumType.caption.copyWith(color: k.fgMuted),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Checks extends StatelessWidget {
  const _Checks({required this.checks, required this.onOpenCard});
  final List<Json> checks;
  final ValueChanged<String> onOpenCard;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final ids = <String>[];
    for (final c in checks) {
      final id = js(c['card_id']) ?? '';
      if (!ids.contains(id)) ids.add(id);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final id in ids) ...[
          if (rulesData.getCard(id) case final card?)
            Align(
              alignment: Alignment.centerLeft,
              child: TextLinkButton(
                minHeight: 28,
                small: true,
                onTap: () => onOpenCard(card.cardId),
                child: Original(card.title, pair: true),
              ),
            ),
          for (final c in checks.where((c) => c['card_id'] == id))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Wrap(
                spacing: 6,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  EcoVerdictBadge(js(c['verdict']) ?? ''),
                  Original(
                    js(c['note']) ?? '',
                    style: OreumType.caption.copyWith(color: k.fgMuted),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
        ],
      ],
    );
  }
}

class _ItemCard extends StatefulWidget {
  const _ItemCard({
    required this.item,
    required this.today,
    required this.onOpenCard,
    required this.onOpenRule,
  });
  final Json item;
  final String today;
  final ValueChanged<String> onOpenCard;
  final ValueChanged<EcoRuleLink> onOpenRule;

  @override
  State<_ItemCard> createState() => _ItemCardState();
}

class _ItemCardState extends State<_ItemCard> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final item = widget.item;
    final id = js(item['id']) ?? '';
    final badge = ecoBadge(item, widget.today);
    final link = ecoRuleLink(id, widget.today);
    final excluded = badge.state == EcoState.notEligible;
    final detail = excluded ? js(item['reason']) : js(item['summary']);
    final criteria = jm(item['criteria']);
    final openPoints = jsl(item['open_points']);
    return OreumCard.compact(
      key: ValueKey('eco-item-$id'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Original(
                js(item['name']) ?? '',
                pair: true,
                style: OreumType.body
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg),
              ),
              OreumTag(
                originalLabel(context, js(item['region']) ?? '', pair: true),
              ),
            ],
          ),
          if (detail != null) ...[
            const SizedBox(height: 2),
            Original(
              detail,
              style: OreumType.caption.copyWith(color: k.fgMuted),
            ),
          ],
          const SizedBox(height: 10),
          BadgeMark(badge: badge),
          const SizedBox(height: 10),
          _Checks(
            checks: jml(item['regulation_checks']),
            onOpenCard: widget.onOpenCard,
          ),
          if (!excluded || link != null)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.start,
              spacing: 12,
              runSpacing: 4,
              children: [
                if (!excluded)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RulesDisclosure(
                        open: open,
                        onTap: () => setState(() => open = !open),
                        label: context.t('채운 기준과 아직 확인할 것'),
                      ),
                      if (open)
                        DefaultTextStyle.merge(
                          style: OreumType.caption.copyWith(color: k.fgMuted),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final cid in const ['C1', 'C2', 'C3', 'C4'])
                                Padding(
                                  key: ValueKey(
                                    'criterion-$cid-${badge.criteria[cid]}',
                                  ),
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 6,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            context.t(ecoCriterionName[cid]!),
                                            style: TextStyle(
                                              fontWeight: FontWeight.w500,
                                              color: k.fg,
                                            ),
                                          ),
                                          ToneBadge(
                                            context.t(
                                              badge.criteria[cid]!
                                                  ? '채움'
                                                  : '채우지 못함',
                                            ),
                                            tone: badge.criteria[cid]!
                                                ? Tone.green
                                                : Tone.slate,
                                          ),
                                          if (jm(criteria?[cid])?['met'] ==
                                              true)
                                            ToneBadge(
                                              context.t(
                                                jm(
                                                          criteria?[cid],
                                                        )?['evidence'] ==
                                                        'card'
                                                    ? '카드로 확인'
                                                    : '운영자 기재',
                                              ),
                                            ),
                                        ],
                                      ),
                                      if (js(jm(criteria?[cid])?['how'])
                                          case final how?)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 2,
                                          ),
                                          child: Original(how),
                                        ),
                                    ],
                                  ),
                                ),
                              if (openPoints.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  context.t('아직 확인할 것'),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: k.fg,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                BulletList(
                                  spacing: 2,
                                  items: [
                                    for (final q in openPoints) Original(q),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                if (link != null)
                  TextLinkButton(
                    minHeight: 32,
                    small: true,
                    onTap: () => widget.onOpenRule(link),
                    trailingIcon: 'chevron-right',
                    child: Text(context.t('판정 자세히 보기')),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class EcoView extends StatefulWidget {
  const EcoView({
    super.key,
    required this.today,
    required this.onOpenCard,
    required this.onOpenRule,
    this.stampsKey,
  });
  final String today;
  final ValueChanged<String> onOpenCard;
  final ValueChanged<EcoRuleLink> onOpenRule;

  /// The #eco-stamps anchor.
  final GlobalKey? stampsKey;

  @override
  State<EcoView> createState() => _EcoViewState();
}

class _EcoViewState extends State<EcoView> {
  bool readOpen = false;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final theme = ecoTheme;
    final badges = ecoBadges;
    if (theme == null || badges == null) {
      return Text(
        context.t('에코투어리즘 테마 자료를 아직 가져오지 않았어요.'),
        style: UiText.desc(k),
      );
    }
    final (:rows, :counts) = ecoRows(widget.today);
    final groups = [
      for (final s in jml(theme['subthemes']))
        (
          id: js(s['id']) ?? '',
          name: js(s['name']) ?? '',
          summary: js(s['summary']) ?? '',
          items: [
            for (final r in rows)
              if (r.item['subtheme'] == s['id']) r.item,
          ],
        ),
    ].where((g) => g.items.isNotEmpty).toList();
    String? stateRule(EcoState s) {
      for (final x in jml(badges['states'])) {
        if (x['state'] == s.id) return js(x['rule']);
      }
      return null;
    }

    String? levelRule(int l) {
      for (final x in jml(badges['levels'])) {
        if (x['level'] == l) return js(x['rule']);
      }
      return null;
    }

    Widget cards(List<Json> items) => LayoutBuilder(
      builder: (context, box) {
        final w = context.screen.md ? (box.maxWidth - 12) / 2 : box.maxWidth;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final item in items)
              SizedBox(
                width: w,
                child: _ItemCard(
                  item: item,
                  today: widget.today,
                  onOpenCard: widget.onOpenCard,
                  onOpenRule: widget.onOpenRule,
                ),
              ),
          ],
        );
      },
    );

    Widget group(String id, Widget title, Widget desc, Widget child) => Column(
      key: ValueKey(id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            DefaultTextStyle.merge(
              style: OreumType.bodyLg
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
              child: title,
            ),
            DefaultTextStyle.merge(style: UiText.desc(k), child: desc),
          ],
        ),
        const SizedBox(height: 8),
        child,
      ],
    );

    final header = OreumCard.compact(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(
                  context.t('에코투어리즘 테마'),
                  style: UiText.sectionTitle(k),
                ),
              ),
              OreumBadge(context.t('제안 단계'), tone: BadgeTone.purple),
            ],
          ),
          const SizedBox(height: 10),
          Original(
            js(jm(theme['theme'])?['one_line']) ?? '',
            style: OreumType.label.copyWith(color: k.fg),
          ),
          const SizedBox(height: 10),
          Wrap(
            key: const ValueKey('eco-counts'),
            spacing: 6,
            runSpacing: 6,
            children: [
              OreumBadge(context.t('아이템 {n}건', {'n': rows.length})),
              for (final s in EcoState.values)
                if (s != EcoState.notEligible)
                  ToneBadge(
                    '${context.t(ecoStateLabel[s]!)} ${counts[s]}',
                    key: ValueKey('eco-count-${s.id}-${counts[s]}'),
                    tone: ecoStateTone[s]!,
                  ),
              OreumBadge(context.t('기준일 {date}', {'date': widget.today})),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: TextLinkButton(
              key: const ValueKey('eco-stamps-link'),
              minHeight: 32,
              leadingIcon: 'check',
              trailingIcon: 'chevron-down',
              onTap: () {
                final ctx = widget.stampsKey?.currentContext;
                if (ctx != null) {
                  Scrollable.ensureVisible(
                    ctx,
                    duration: const Duration(milliseconds: 250),
                  );
                }
              },
              child: Text(context.t('에코 스탬프 모으기')),
            ),
          ),
          const SizedBox(height: 10),
          NoteBox(
            key: const ValueKey('eco-disclaimer'),
            color: k.warningWeak,
            child: Text(
              '${context.t(notCertification)} ${context.t('상품이 친환경이라는 보증도 아니에요.')}',
              style: OreumType.caption.copyWith(color: k.fg),
            ),
          ),
          const SizedBox(height: 10),
          RulesDisclosure(
            open: readOpen,
            onTap: () => setState(() => readOpen = !readOpen),
            label: context.t('뱃지 읽는 법 — 단계 · 상태 · 기준'),
          ),
          if (readOpen)
            DefaultTextStyle.merge(
              style: OreumType.caption.copyWith(color: k.fgMuted),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Text(
                    '${context.t('상품이 어떤 규제를 확인했고 무엇을 실천하는지를 근거와 함께 보여 주는 표시예요.')} ${context.t('뱃지의 이름과 모양이 법령이 정한 「인증과 유사한 표시」에 해당하는지는 소관 부서에 확인하기 전이에요.')}',
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.t(
                      '아이템은 아이디어 수준의 제안이에요. 판정은 카드를 보고 사람이 적은 예비 판정이고 검수하지 않았어요. 수요·수익·혼잡 완화 효과는 근거가 없어 적지 않아요.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  BulletList(
                    spacing: 2,
                    items: [
                      for (final p in jsl(jm(theme['theme'])?['principles']))
                        Original(p),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _strongLine(context, context.t('단계 — 무엇을 실천하는가')),
                  for (final l in const [1, 2, 3])
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ToneBadge(
                            context.t(ecoLevelLabel[l]!),
                            tone: Tone.blue,
                          ),
                          if (levelRule(l) case final rule?) Original(rule),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  _strongLine(context, context.t('상태 — 근거가 얼마나 확실한가')),
                  for (final s in EcoState.values)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ToneBadge(
                            context.t(ecoStateLabel[s]!),
                            tone: ecoStateTone[s]!,
                          ),
                          if (stateRule(s) case final rule?) Original(rule),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  _strongLine(context, context.t('뱃지 기준')),
                  for (final c in jml(badges['criteria']))
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                ecoCriterionName.containsKey(c['id'])
                                    ? context.t(ecoCriterionName[c['id']]!)
                                    : originalLabel(
                                        context,
                                        js(c['name']) ?? '',
                                      ),
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: k.fg,
                                ),
                              ),
                              if (c['required'] == true)
                                ToneBadge(context.t('필수'), tone: Tone.blue),
                              if (c['can_evaluate_now'] != true)
                                ToneBadge(context.t('아직 확인할 수단이 없음')),
                            ],
                          ),
                          Original(js(c['meaning']) ?? ''),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );

    final children = <Widget>[
      header,
      for (final g in groups)
        group(
          'eco-group-${g.id}',
          Original(g.name),
          Original(g.summary),
          cards(g.items),
        ),
      if (jml(theme['excluded']).isNotEmpty)
        group(
          'eco-excluded',
          Text(context.t('테마에 넣지 않은 아이템')),
          Text(context.t('「제한됨」 판정이 있으면 뱃지를 붙이지 않고 테마에서도 빼요.')),
          cards(jml(theme['excluded'])),
        ),
      KeyedSubtree(
        key: widget.stampsKey,
        child: EcoStampsView(
          today: widget.today,
          onOpenCard: widget.onOpenCard,
        ),
      ),
      Text(
        context.t(
          '테마·뱃지 정의 갱신 {date} · 정의와 계산 규칙은 {repo}의 data/eco 와 docs/12 에 있어요.',
          {'date': js(theme['updated']) ?? '', 'repo': rulesData.repo},
        ),
        style: OreumType.micro.copyWith(color: k.fgSubtle),
      ),
    ];
    return Column(
      key: const ValueKey('rules-eco'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 24),
          children[i],
        ],
      ],
    );
  }
}

Widget _strongLine(BuildContext context, String text) => Text(
  text,
  style: TextStyle(fontWeight: FontWeight.w600, color: context.tokens.fg),
);
