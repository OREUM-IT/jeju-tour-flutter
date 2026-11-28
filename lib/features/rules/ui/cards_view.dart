/// 규제 카드 — 목록과 상세 (client/features/rules/CardsView.tsx). Blocks differ
/// per card, so the detail is drawn by a generic recursive value renderer
/// with block/field labels (i18n keys).
library;

import 'package:flutter/material.dart';

import '../../../i18n/i18n.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/buttons.dart';
import '../../../ui/common.dart' show openLink;
import '../../../ui/containers.dart';
import '../../../ui/pressable.dart';
import '../../../ui/selection.dart';
import '../engine/data.dart';
import '../engine/format.dart';
import '../engine/json.dart';
import '../engine/verdict.dart';
import '../engine/wide.dart';
import 'parts.dart';

/// 카드의 인용문 수 — "quote" 키의 문자열.
int countQuotes(Object? node) {
  if (node is List) return node.fold(0, (n, v) => n + countQuotes(v));
  if (node is Map) {
    var n = 0;
    node.forEach(
      (k, v) => n += k == 'quote' && v is String ? 1 : countQuotes(v),
    );
    return n;
  }
  return 0;
}

/// 블록 이름(번역 키).
const blockLabel = {
  'place_types': '장소 유형',
  'legal_basis': '법적 근거',
  'target_area': '대상 지역',
  'designation': '지정',
  'validity': '기간',
  'restricted': '제한 대상',
  'permitted_entry': '반입 허용(운행 제한 제외 대상)',
  'permit_exceptions': '허가를 받으면 할 수 있는 행위',
  'permit_procedure': '허가 절차',
  'grandfathering': '기존 사업',
  'penalties': '벌칙',
  'delegations': '조례 위임',
  'related': '관련',
  'open_questions': '열린 질문',
  'exceptions': '예외',
  'measures': '관리청의 조치',
  'permitted_means': '쓸 수 있는 어구와 장비',
  'duties': '준수사항(노력 의무)',
  'other_provisions': '그 밖의 조문',
  'figures': '수치',
  'instances': '지정 사례',
  'history': '연혁',
  'no_show_rules': '예약 부도 시 제한',
  'repeal': '폐지',
  'current_law': '현행 법령',
};

/// 블록 안의 칸 이름(번역 키).
const fieldLabel = {
  'conditions': '세부 조건',
  'exclusions': '단서(제외)',
  'definitions': '정의',
  'acts': '금지 행위',
  'items': '항목',
  'who': '대상',
  'proof': '증빙',
  'detail': '세부',
  'period': '기간',
  'scope': '범위',
  'violation': '위반',
  'type': '종류',
  'basis': '근거',
  'provisions': '조문',
  'application': '신청',
  'processing': '처리',
  'refusal': '불허가',
  'note': '메모',
  'relation': '관계',
  'criteria': '지정 기준',
  'procedure': '절차',
  'authority': '권한',
  'designated_areas': '지정 면적',
  'udo': '우도면',
  'jeju_total': '제주 전체',
  'udo_first_designation': '우도면 최초 지정',
  'notice_requirements': '고시 사항',
  'history': '이력',
  'valid_from': '시작',
  'valid_until': '끝',
  'until': '끝',
  'repealed_on': '폐지일',
  'value': '값',
  'unit': '단위',
  'previous': '이전 값',
  'location': '위치',
  'area_m2': '넓이(㎡)',
  'method': '방법',
  'status': '상태',
  'text_read': '본문 읽음',
  'provision': '조문',
  'term': '용어',
  'amount_krw': '금액(원)',
  'amount_krw_max': '상한(원)',
  'fine_max_krw': '벌금 상한(원)',
  'imprisonment_max_years': '징역 상한(년)',
  'matters': '위임 사항',
  'law': '법률',
  'ordinance': '조례',
  'document': '문서',
  'days': '처리 기한(일)',
  'refers_to': '가져온 항목',
  'card_id': '카드',
  'resolvable_from_text': '조문만으로 지역을 정할 수 있음',
  'date': '날짜',
  'previous_quote': '이전 값 인용',
  'effective': '시행',
  'tourism_relevant': '관광·탐방 관련',
  'gear': '어구·방법',
  'equipment': '장비',
  'fishing_line': '외줄낚시',
  'users': '이용자',
  'rental_operators': '대여 사업자',
  'applies_quote': '적용 대상',
  'areas': '대상 장소',
  'item_count': '원문의 호 수',
  'tourism_relevant_note': '관광·탐방 관련 표시',
  'needs_table_check': '원본 표 확인 필요',
  'periods': '이행기간',
  'cases': '구분',
  'months': '개월',
};

bool _empty(Object? v) =>
    v == null || (v is List && v.isEmpty) || (v is Map && v.isEmpty);

const _skip = {
  'quote',
  'locator',
  'summary',
  'id',
  'no',
  'name',
  'act',
  'label',
  'src',
  'source_id',
  'local_text',
  'text_sha256',
};
const _headerKeys = {
  'schema_version',
  'card_id',
  'title',
  'evidence_grade',
  'extracted_by',
  'extracted_at',
  'reviewed_at',
  'source',
  'additional_sources',
  'obligation_type',
  'target_activity',
  'enforcement_status',
  'status_note',
};
final _hangul = RegExp('[가-힣]');
final _url = RegExp(r'^https?://');

class _ValueText extends StatelessWidget {
  const _ValueText(this.value);
  final String value;

  @override
  Widget build(BuildContext context) {
    if (_url.hasMatch(value)) {
      return GestureDetector(
        onTap: () => openLink(context, value),
        child: Text(
          value,
          style: TextStyle(
            color: context.tokens.textPrimary,
            decoration: TextDecoration.underline,
          ),
        ),
      );
    }
    return _hangul.hasMatch(value) ? Original(value) : Text(value);
  }
}

/// 모양을 모르는 값 — 제목(이름 · 요약) · 인용문 · 위치, 나머지는 이름표와 값.
class CardValue extends StatelessWidget {
  const CardValue(this.value, {super.key, this.depth = 0});
  final Object? value;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final v = value;
    if (v == null) return Text('—', style: TextStyle(color: k.fgSubtle));
    if (v is String) return _ValueText(v);
    if (v is num) return Text(enNumber(v));
    if (v is bool) return Text(context.t(v ? '예' : '아니요'));
    if (v is List) {
      if (v.every((e) => e is! Map && e is! List)) {
        if (v.any((e) => e is String && e.length > 30)) {
          return BulletList(
            spacing: 4,
            items: [for (final e in v) CardValue(e)],
          );
        }
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final e in v)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: k.fill,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: DefaultTextStyle.merge(
                  style: OreumType.micro
                      .weight(FontWeight.w500)
                      .copyWith(color: k.fgMuted),
                  child: CardValue(e),
                ),
              ),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, e) in v.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            NoteBox(
              color: k.fillWeak,
              child: CardValue(e, depth: depth + 1),
            ),
          ],
        ],
      );
    }
    if (v is! Map) return const SizedBox.shrink();
    final m = v.cast<String, dynamic>();
    final names = [
      for (final key in const ['name', 'act', 'label'])
        if (m[key] is String) m[key] as String,
    ];
    final summary = js(m['summary']);
    final rest = [
      for (final e in m.entries)
        if (!_skip.contains(e.key) && !_empty(e.value)) e,
    ];
    final sm = context.screen.sm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (names.isNotEmpty || summary != null)
          Text.rich(
            TextSpan(
              children: [
                for (final n in names)
                  TextSpan(
                    children: [
                      ...(_hangul.hasMatch(n)
                          ? originalSpans(context, n)
                          : [TextSpan(text: n)]),
                      const TextSpan(text: '  '),
                    ],
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                if (summary != null) ...originalSpans(context, summary),
              ],
            ),
            style: TextStyle(color: k.fg),
          ),
        if (m['quote'] is String)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: k.primaryBright.withValues(alpha: .4),
                  width: 2,
                ),
              ),
            ),
            child: Original(
              '“${m['quote']}”',
              block: true,
              pair: true,
              style: OreumType.caption.copyWith(color: k.fgMuted),
            ),
          ),
        if (m['locator'] is String)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Original(
              m['locator'] as String,
              style: OreumType.micro.copyWith(color: k.fgSubtle),
            ),
          ),
        for (final e in rest)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: _Field(
              label: fieldLabel.containsKey(e.key)
                  ? Text(context.t(fieldLabel[e.key]!))
                  : Text(
                      e.key,
                      style: const TextStyle(fontFamily: 'monospace'),
                    ),
              value: CardValue(e.value, depth: depth + 1),
              row: sm,
            ),
          ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value, required this.row});
  final Widget label;
  final Widget value;
  final bool row;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final l = DefaultTextStyle.merge(
      style: OreumType.caption
          .weight(FontWeight.w500)
          .copyWith(color: k.fgSubtle),
      child: label,
    );
    final v = DefaultTextStyle.merge(
      style: OreumType.label.copyWith(color: k.fgMuted),
      child: value,
    );
    if (!row) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [l, v],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 144, child: l),
        const SizedBox(width: 12),
        Expanded(child: v),
      ],
    );
  }
}

class _SourceBox extends StatelessWidget {
  const _SourceBox({required this.src, this.primary = false});
  final Json src;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final url = js(src['url']);
    return NoteBox(
      key: ValueKey('source-${src['source_id']}'),
      color: k.fillWeak,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: DefaultTextStyle.merge(
        style: OreumType.caption.copyWith(color: k.fgMuted),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Original(
                  js(src['document']) ?? '',
                  pair: true,
                  style: TextStyle(fontWeight: FontWeight.w600, color: k.fg),
                ),
                if (primary) OreumBadge(context.t('기본 원문')),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 12,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (js(src['published']) case final p?)
                  Text('${context.t('게재')} $p'),
                if (js(src['version']) case final v?) Original(v),
                Text('${context.t('수집')} ${js(src['retrieved_at']) ?? '—'}'),
                if (url != null)
                  TextLinkButton(
                    minHeight: 28,
                    small: true,
                    onTap: () => openLink(context, url),
                    child: Text(context.t('출처 열기')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class CardDetail extends StatelessWidget {
  const CardDetail({super.key, required this.card, required this.onBack});
  final RCard card;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final blocks = [
      for (final e in card.raw.entries)
        if (!_empty(e.value) &&
            (blockLabel.containsKey(e.key) || !_headerKeys.contains(e.key)))
          e,
    ];
    final from = card.validFrom, until = card.validUntil;
    final parts = <Widget>[
      Align(
        alignment: Alignment.centerLeft,
        child: OreumButton.icon(
          key: const ValueKey('rules-card-back'),
          icon: 'arrow-left',
          variant: ButtonVariant.outline,
          size: ButtonSize.sm,
          onPressed: onBack,
          child: Text(context.t('카드 목록')),
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Original(
              card.title,
              pair: true,
              style: UiText.sectionTitle(k),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ToneBadge(
                msgOr(context, labelMsg(gradeLabel, card.evidenceGrade)),
                tone: card.evidenceGrade == 'verified'
                    ? Tone.green
                    : Tone.amber,
              ),
              ToneBadge(
                msgOr(context, labelMsg(statusLabel, card.enforcementStatus)),
              ),
              ToneBadge(
                (from != null && from.isNotEmpty) ||
                        (until != null && until.isNotEmpty)
                    ? dateRange(from, until)
                    : context.t('기간 없음'),
              ),
              ToneBadge(
                context.t('인용문 {n}개', {'n': countQuotes(card.raw)}),
                key: const ValueKey('rules-quote-count'),
              ),
            ],
          ),
          if (card.evidenceGrade != 'verified') ...[
            const SizedBox(height: 8),
            NoteBox(
              color: k.warningWeak,
              child: Text(
                context.t('아직 사람이 원문과 대조하지 않은 자료예요. 이 자료로 본 결과는 「확인 필요」로 나와요.'),
                style: OreumType.label.copyWith(color: k.fg),
              ),
            ),
          ],
        ],
      ),
      OreumCard.compact(
        child: DefaultTextStyle.merge(
          style: OreumType.label.copyWith(color: k.fgMuted),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (card.obligationType != null)
                _labelled(context, context.t('의무 유형'), card.obligationType!),
              if (card.targetActivity != null)
                _labelled(context, context.t('대상 행위'), card.targetActivity!),
              if (card.statusNote != null)
                NoteBox(child: Original(card.statusNote!)),
            ],
          ),
        ),
      ),
      OreumCard.compact(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t('원문'),
              style: OreumType.body
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
            const SizedBox(height: 12),
            _SourceBox(src: card.source, primary: true),
            for (final s in card.additionalSources) ...[
              const SizedBox(height: 8),
              _SourceBox(src: s),
            ],
            const SizedBox(height: 8),
            Text(
              context.t('원문 사본은 재배포 조건을 확인하기 전이라 공개하지 않아요.'),
              style: OreumType.micro.copyWith(color: k.fgSubtle),
            ),
          ],
        ),
      ),
      for (final e in blocks)
        OreumCard.compact(
          key: ValueKey('block-${e.key}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              blockLabel.containsKey(e.key)
                  ? Text(
                      context.t(blockLabel[e.key]!),
                      style: OreumType.body
                          .weight(FontWeight.w700)
                          .copyWith(color: k.fg),
                    )
                  : Text(
                      e.key,
                      style: OreumType.body
                          .weight(FontWeight.w700)
                          .copyWith(color: k.fg, fontFamily: 'monospace'),
                    ),
              const SizedBox(height: 12),
              DefaultTextStyle.merge(
                style: OreumType.label.copyWith(color: k.fgMuted),
                child: e.key == 'place_types' && e.value is List
                    ? Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final id in e.value as List)
                            ToneBadge(
                              context.t(
                                js(rulesData.getPlaceType('$id')?['name']) ??
                                    '$id',
                              ),
                              tone: Tone.blue,
                            ),
                        ],
                      )
                    : CardValue(e.value),
              ),
            ],
          ),
        ),
    ];
    return Column(
      key: const ValueKey('rules-card-detail'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) const SizedBox(height: 20),
          parts[i],
        ],
      ],
    );
  }
}

Widget _labelled(BuildContext context, String label, String text) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: '$label ',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: context.tokens.fg,
          ),
        ),
        ...originalSpans(context, text),
      ],
    ),
  ),
);

class _GapsPanel extends StatelessWidget {
  const _GapsPanel({required this.typeId});
  final String typeId;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final gaps = gapsOf(typeId);
    final total = gaps.sources.length + gaps.candidates.length;
    if (total == 0) return const SizedBox.shrink();
    return OreumCard.compact(
      key: const ValueKey('rules-gaps'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${context.t('아직 카드가 없는 규제')} '),
                TextSpan(text: '$total', style: UiText.meta(k)),
              ],
            ),
            style: OreumType.body.weight(FontWeight.w700).copyWith(color: k.fg),
          ),
          const SizedBox(height: 4),
          Text(
            context.t(
              '이 유형에 걸리는 것으로 보고 모았지만 카드로 만들지 않은 문서예요. 이 화면은 이 문서들로 판정하지 않아요. 규제가 없다는 뜻이 아니에요.',
            ),
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
          for (final s in gaps.sources)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ToneBadge(
                    context.t(coverageStatusLabel[s['status']] ?? ''),
                    tone: s['status'] == 'missing' ? Tone.red : Tone.slate,
                  ),
                  Original(
                    js(s['name']) ?? '',
                    pair: true,
                    style: OreumType.label.copyWith(color: k.fg),
                  ),
                  OreumTag(originalLabel(context, js(s['doc_type']) ?? '')),
                ],
              ),
            ),
          for (final c in gaps.candidates)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ToneBadge(
                        candidateStatusLabel.containsKey(c['status'])
                            ? context.t(candidateStatusLabel[c['status']]!)
                            : '${c['status']}',
                        tone: Tone.amber,
                      ),
                      Original(
                        js(c['name']) ?? '',
                        pair: true,
                        style: OreumType.label.copyWith(color: k.fg),
                      ),
                    ],
                  ),
                  Original(
                    js(c['note']) ?? '',
                    style: OreumType.caption.copyWith(color: k.fgMuted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class CardsView extends StatefulWidget {
  const CardsView({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.today,
  });
  final String? selected;
  final ValueChanged<String?> onSelect;
  final String today;

  @override
  State<CardsView> createState() => _CardsViewState();
}

class _CardsViewState extends State<CardsView> {
  String type = 'all';

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final sel = widget.selected;
    final card = sel == null ? null : rulesData.getCard(sel);
    if (card != null) {
      return CardDetail(card: card, onBack: () => widget.onSelect(null));
    }
    final placeType = type == 'all' ? null : rulesData.getPlaceType(type);
    final shown = placeType != null ? cardsOfType(type) : rulesData.cards;
    final parts = <Widget>[
      Text(
        context.t(
          '조문과 공고문에서 규제의 대상·예외·벌칙을 뽑아 정리한 카드예요. 모든 항목에 원문 인용문과 위치가 있어요.',
        ),
        style: UiText.desc(k),
      ),
      if (rulesData.placeTypes.isNotEmpty)
        Column(
          key: const ValueKey('rules-type-filter'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t('장소 유형'),
              style: OreumType.caption
                  .weight(FontWeight.w600)
                  .copyWith(color: k.fg),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OreumChip(
                  key: const ValueKey('type-all'),
                  label: context.t('전체'),
                  count: '${rulesData.cards.length}',
                  active: type == 'all',
                  onPressed: () => setState(() => type = 'all'),
                ),
                for (final p in rulesData.placeTypes)
                  OreumChip(
                    key: ValueKey('type-${p['id']}'),
                    label: context.t(js(p['name']) ?? ''),
                    count: '${cardsOfType(js(p['id']) ?? '').length}',
                    active: type == p['id'],
                    onPressed: () =>
                        setState(() => type = js(p['id']) ?? 'all'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            placeType != null
                ? Original(
                    js(placeType['asks']) ?? '',
                    style: OreumType.caption.copyWith(color: k.fgMuted),
                  )
                : Text(
                    context.t('장소 유형을 고르면 그 유형의 카드와, 아직 카드가 없는 규제를 함께 보여 줘요.'),
                    style: OreumType.caption.copyWith(color: k.fgMuted),
                  ),
          ],
        ),
      if (shown.isEmpty)
        DashedBox(
          key: const ValueKey('rules-no-cards'),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Text(
            context.t('이 유형에는 아직 규제 카드가 없어요. 규제가 없다는 뜻이 아니에요.'),
            style: OreumType.label.copyWith(color: k.fgMuted),
          ),
        ),
      LayoutBuilder(
        key: const ValueKey('rules-card-list'),
        builder: (context, box) {
          final w = context.screen.md ? (box.maxWidth - 12) / 2 : box.maxWidth;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final c in shown)
                SizedBox(
                  width: w,
                  child: _CardTile(
                    card: c,
                    today: widget.today,
                    onTap: () => widget.onSelect(c.cardId),
                  ),
                ),
            ],
          );
        },
      ),
      if (placeType != null) _GapsPanel(typeId: type),
      Text(
        context.t('카드 출처: {repo} · 커밋 {commit} ({date})', {
          'repo': rulesData.repo,
          'commit': rulesData.shortCommit,
          'date': rulesData.committed ?? '—',
        }),
        style: OreumType.caption.copyWith(color: k.fgSubtle),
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

class _CardTile extends StatelessWidget {
  const _CardTile({
    required this.card,
    required this.today,
    required this.onTap,
  });
  final RCard card;
  final String today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final exp = cardExpiry(card.cardId, today);
    return Pressable(
      key: ValueKey('card-${card.cardId}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      builder: (context, s) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: s.hovered ? k.fillWeak : k.surface,
          borderRadius: BorderRadius.circular(16),
          border: lineRing(k),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Original(card.title, pair: true, style: UiText.cardTitle(k)),
            const SizedBox(height: 8),
            Original(
              js(card.source['document']) ?? '',
              pair: true,
              style: OreumType.caption.copyWith(color: k.fgMuted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ToneBadge(
                  msgOr(context, labelMsg(gradeLabel, card.evidenceGrade)),
                  tone: card.evidenceGrade == 'verified'
                      ? Tone.green
                      : Tone.amber,
                ),
                ToneBadge(
                  msgOr(context, labelMsg(statusLabel, card.enforcementStatus)),
                ),
                ToneBadge(context.t('인용문 {n}개', {'n': countQuotes(card.raw)})),
                if (exp != null)
                  ToneBadge(
                    '${context.t(expiryLabel[exp.state]!)} ${exp.validUntil ?? ''}',
                    key: ValueKey('expiry-${exp.state.id}'),
                    tone: expiryTone[exp.state]!,
                  ),
                for (final id in card.placeTypes)
                  if (rulesData.getPlaceType(id) case final p?)
                    ToneBadge(context.t(js(p['name']) ?? ''), tone: Tone.blue),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
