/// 규제 확인 화면의 작은 부품 (client/features/rules/parts.tsx) — 판정 뱃지 ·
/// 결과 한 줄 · 카드 원문(번역 / 고유명사·인용문은 원문 + 번역) · 인용 상자 ·
/// 고르는 칸 · 입력 묶음 · 결과 묶음.
library;

import 'package:flutter/material.dart';

import '../../../i18n/i18n.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/containers.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/pressable.dart';
import '../engine/udo_visit.dart' show Choice;
import '../engine/verdict.dart';

const _ko = Locale('ko', 'KR');

/// A [Msg] rendered with the screen language.
String msgText(BuildContext context, Msg m) =>
    formatMsg(context.translator.fn, m);

/// A [Msg] or a raw value (MsgOr).
String msgOr(BuildContext context, Object value) =>
    value is Msg ? msgText(context, value) : '$value';

BadgeTone badgeToneOf(Tone t) => switch (t) {
  Tone.red => BadgeTone.red,
  Tone.amber => BadgeTone.amber,
  Tone.green => BadgeTone.green,
  Tone.blue => BadgeTone.blue,
  Tone.slate => BadgeTone.slate,
};

/// The translation of card text for non-Korean screens ('' on ko or while
/// no translation exists).
String originalTranslation(BuildContext context, String text) {
  if (context.appLocale == AppLocale.ko) return '';
  return translationOf(context.translator.fn, text);
}

/// The plain string a screen shows for card text (Original) — ko: the
/// original; else the translation, or 「원문 (번역)」 with [pair].
String originalLabel(BuildContext context, String text, {bool pair = false}) {
  final tr = originalTranslation(context, text);
  if (tr.isEmpty) return text;
  return pair ? '$text ($tr)' : tr;
}

/// TextSpans for card text (inline Original).
List<InlineSpan> originalSpans(
  BuildContext context,
  String text, {
  bool pair = false,
  TextStyle? style,
}) {
  final tr = originalTranslation(context, text);
  if (tr.isEmpty) return [TextSpan(text: text, locale: _ko, style: style)];
  if (!pair) return [TextSpan(text: tr, style: style)];
  return [
    TextSpan(text: text, locale: _ko, style: style),
    TextSpan(text: ' ($tr)', style: style),
  ];
}

/// 카드 · 수집 대상 목록에서 온 한국어 원문 (Original).
class Original extends StatelessWidget {
  const Original(
    this.text, {
    super.key,
    this.block = false,
    this.pair = false,
    this.style,
    this.maxLines,
  });
  final String text;
  final bool block;
  final bool pair;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final tr = originalTranslation(context, text);
    if (block && pair && tr.isNotEmpty) {
      final base = style ?? DefaultTextStyle.of(context).style;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, locale: _ko, style: base),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              tr,
              style: base.copyWith(color: context.tokens.fgMuted),
            ),
          ),
        ],
      );
    }
    return Text.rich(
      TextSpan(children: originalSpans(context, text, pair: pair)),
      style: style,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}

enum VerdictSize { sm, md, lg }

/// 판정 값 — 색과 쉬운 이름. The raw value is kept in the semantics value.
class VerdictPill extends StatelessWidget {
  const VerdictPill(this.value, {super.key, this.size = VerdictSize.md});
  final String value;
  final VerdictSize size;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final tone = verdictInfo[value]?.tone ?? Tone.slate;
    final c = k.badge(badgeToneOf(tone));
    final (padH, padV, radius, text) = switch (size) {
      VerdictSize.sm => (
        8.0,
        2.0,
        8.0,
        OreumType.micro.weight(FontWeight.w600),
      ),
      VerdictSize.md => (
        10.0,
        4.0,
        8.0,
        OreumType.label.weight(FontWeight.w600),
      ),
      VerdictSize.lg => (
        14.0,
        6.0,
        12.0,
        OreumType.bodyLg.weight(FontWeight.w700),
      ),
    };
    return Semantics(
      value: value,
      child: Container(
        key: ValueKey('verdict-$value'),
        padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
        decoration: BoxDecoration(
          color: c.bg,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Text(
          context.t(verdictLabel(value)),
          softWrap: false,
          style: text.copyWith(color: c.fg),
        ),
      ),
    );
  }
}

/// 결과 한 줄 — 결과 값, 규정대로 읽은 값이 다르면 「규정대로라면」 뒤에.
class VerdictLine extends StatelessWidget {
  const VerdictLine({
    super.key,
    required this.finalValue,
    required this.preliminary,
    this.referenceOnly = false,
    this.size = VerdictSize.sm,
  });
  final String finalValue;
  final String preliminary;
  final bool referenceOnly;
  final VerdictSize size;

  @override
  Widget build(BuildContext context) {
    final subtle = OreumType.caption.copyWith(color: context.tokens.fgSubtle);
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        VerdictPill(finalValue, size: size),
        if (preliminary != finalValue) ...[
          Text(context.t('규정대로라면'), style: subtle),
          VerdictPill(preliminary, size: size),
          if (referenceOnly) Text(context.t('(기간 밖이라 참고만)'), style: subtle),
        ],
      ],
    );
  }
}

/// 근거 한 건 — 요약 · 인용문(원문 + 번역) · 문서 · 위치.
class CitationBox extends StatelessWidget {
  const CitationBox({
    super.key,
    required this.c,
    this.index,
    this.hideDocument = false,
  });
  final Citation c;
  final int? index;
  final bool hideDocument;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final meta = OreumType.micro.copyWith(color: k.fgSubtle);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: lineRing(k),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (index != null || c.summary.isNotEmpty)
            Text.rich(
              TextSpan(
                children: [
                  if (index != null)
                    TextSpan(
                      text: '[$index] ',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: k.fgSubtle,
                      ),
                    ),
                  if (c.summary.isNotEmpty)
                    ...originalSpans(context, c.summary),
                ],
              ),
              style: OreumType.caption
                  .weight(FontWeight.w500)
                  .copyWith(color: k.fgMuted),
            ),
          const SizedBox(height: 8),
          if (c.quote != null)
            Container(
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
                '“${c.quote}”',
                block: true,
                pair: true,
                style: OreumType.label.copyWith(color: k.fg, height: 1.625),
              ),
            )
          else
            Text(
              context.t('카드에 인용문이 없는 항목이에요.'),
              style: OreumType.caption.copyWith(color: k.fgSubtle),
            ),
          if (!hideDocument || c.locator != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text.rich(
                TextSpan(
                  children: [
                    if (!hideDocument)
                      ...originalSpans(context, c.document, pair: true),
                    if (!hideDocument && c.locator != null)
                      const TextSpan(text: ' · '),
                    if (c.locator != null)
                      ...originalSpans(context, c.locator!),
                  ],
                ),
                style: meta,
              ),
            ),
        ],
      ),
    );
  }
}

/// 근거 묶음 — 모두 같은 문서에서 왔으면 문서 이름을 맨 위에 한 번.
class Citations extends StatelessWidget {
  const Citations({super.key, required this.list});
  final List<Citation> list;

  @override
  Widget build(BuildContext context) {
    final docs = {for (final c in list) c.document};
    final one = docs.length == 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (one)
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${context.t('출처')}: '),
                ...originalSpans(context, docs.first, pair: true),
              ],
            ),
            style: OreumType.caption.copyWith(color: context.tokens.fgSubtle),
          ),
        for (final c in list) ...[
          const SizedBox(height: 12),
          CitationBox(c: c, hideDocument: one),
        ],
      ],
    );
  }
}

/// 고르는 칸 — 라디오 · 체크박스를 카드처럼. [columnsNarrow] below 640 px,
/// [columnsSm] from 640 (sm:grid-cols-*).
class ChoiceGrid extends StatelessWidget {
  const ChoiceGrid({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.checkbox = false,
    this.columnsNarrow = 1,
    this.columnsSm = 2,
    this.name,
  });
  final List<Choice> options;
  final Set<String> selected;
  final void Function(String value, bool checked) onChanged;
  final bool checkbox;
  final int columnsNarrow;
  final int columnsSm;

  /// Group name (test keys `choice-<name>-<value>`).
  final String? name;

  @override
  Widget build(BuildContext context) {
    final cols = context.screen.sm ? columnsSm : columnsNarrow;
    final tiles = [
      for (final o in options)
        _ChoiceTile(
          key: name == null ? null : ValueKey('choice-$name-${o.value}'),
          option: o,
          on: selected.contains(o.value),
          checkbox: checkbox,
          onTap: () => onChanged(o.value, !selected.contains(o.value)),
        ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        if (cols <= 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                tiles[i],
              ],
            ],
          );
        }
        final w = (box.maxWidth - 8 * (cols - 1)) / cols;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      },
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    super.key,
    required this.option,
    required this.on,
    required this.checkbox,
    required this.onTap,
  });
  final Choice option;
  final bool on;
  final bool checkbox;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      checked: checkbox ? on : null,
      inMutuallyExclusiveGroup: !checkbox,
      selected: !checkbox && on,
      child: Pressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        builder: (context, s) => AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: on ? k.primaryWeak : (s.hovered ? k.fillWeak : k.surface),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: on ? k.primaryBright.withValues(alpha: .5) : k.line,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: _Mark(on: on, checkbox: checkbox),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.t(option.label),
                      style: OreumType.label
                          .weight(on ? FontWeight.w600 : FontWeight.w500)
                          .copyWith(color: on ? k.primaryStrong : k.fg),
                    ),
                    if (option.hint != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          context.t(option.hint!),
                          style: OreumType.caption.copyWith(color: k.fgMuted),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.on, required this.checkbox});
  final bool on;
  final bool checkbox;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: on ? k.primary : k.surface,
        shape: checkbox ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: checkbox ? BorderRadius.circular(4) : null,
        border: Border.all(color: on ? k.primary : k.fgDisabled, width: 1.5),
      ),
      alignment: Alignment.center,
      child: !on
          ? null
          : checkbox
          ? const OreumIcon(
              'check',
              size: 12,
              color: Colors.white,
              strokeWidth: 3,
            )
          : Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
    );
  }
}

/// 입력 묶음 — 제목 · 한 줄 설명.
class FieldGroup extends StatelessWidget {
  const FieldGroup({
    super.key,
    required this.legend,
    this.hint,
    required this.child,
  });
  final String legend;
  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            context.t(legend),
            style: OreumType.label
                .weight(FontWeight.w600)
                .copyWith(color: k.fg),
          ),
        ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              context.t(hint!),
              style: OreumType.caption.copyWith(color: k.fgMuted),
            ),
          ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

/// 결과 화면의 한 묶음 (Panel) — body bold title + optional note.
class RulesPanel extends StatelessWidget {
  const RulesPanel({
    super.key,
    required this.title,
    required this.children,
    this.note,
  });
  final String title;
  final String? note;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return OreumCard.compact(
      child: DefaultTextStyle.merge(
        style: OreumType.label.copyWith(color: k.fgMuted, height: 1.625),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: context.t(title)),
                  if (note != null)
                    TextSpan(
                      text: '  ${context.t(note!)}',
                      style: OreumType.caption.copyWith(
                        color: k.fgSubtle,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                ],
              ),
              style: OreumType.body
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
            for (final c in children) ...[const SizedBox(height: 12), c],
          ],
        ),
      ),
    );
  }
}

/// A small badge with a [Tone].
class ToneBadge extends StatelessWidget {
  const ToneBadge(
    this.text, {
    super.key,
    this.tone = Tone.slate,
    this.icon,
    this.bold = false,
  });
  final String text;
  final Tone tone;
  final String? icon;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final c = context.tokens.badge(badgeToneOf(tone));
    return OreumBadge(
      text,
      tone: badgeToneOf(tone),
      leading: icon == null ? null : OreumIcon(icon!, size: 12, color: c.fg),
    );
  }
}

/// A purple/blue/… badge with an arbitrary tone.
class KindBadge extends StatelessWidget {
  const KindBadge(this.text, this.tone, {super.key, this.icon});
  final String text;
  final BadgeTone tone;
  final String? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.tokens.badge(tone);
    return OreumBadge(
      text,
      tone: tone,
      leading: icon == null ? null : OreumIcon(icon!, size: 12, color: c.fg),
    );
  }
}

/// A rounded tinted note box (warning-weak / fill / danger-weak …).
class NoteBox extends StatelessWidget {
  const NoteBox({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.radius = 12,
  });
  final Widget child;
  final Color? color;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? context.tokens.fill,
      borderRadius: BorderRadius.circular(radius),
    ),
    child: child,
  );
}

/// 글자 링크형 버튼 (UI.textLink) with an optional trailing icon; the label
/// may be any widget (Original pairs).
class TextLinkButton extends StatelessWidget {
  const TextLinkButton({
    super.key,
    required this.onTap,
    required this.child,
    this.trailingIcon,
    this.leadingIcon,
    this.small = false,
    this.minHeight = 40,
  });
  final VoidCallback? onTap;
  final Widget child;
  final String? trailingIcon;
  final String? leadingIcon;
  final bool small;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      builder: (context, s) {
        final color = s.hovered ? k.primaryStrong : k.textPrimary;
        final style = (small ? OreumType.caption : OreumType.label)
            .weight(FontWeight.w600)
            .copyWith(color: color);
        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leadingIcon != null) ...[
                OreumIcon(leadingIcon!, size: 16, color: color),
                const SizedBox(width: 2),
              ],
              Flexible(
                child: DefaultTextStyle.merge(style: style, child: child),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 2),
                OreumIcon(trailingIcon!, size: small ? 14 : 16, color: color),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// A horizontally scrollable table (web overflow-x-auto + min-w-[32rem]).
class ScrollTable extends StatelessWidget {
  const ScrollTable({
    super.key,
    required this.columns,
    required this.rows,
    this.caption,
    this.minWidth = 512,
    this.highlight,
    this.numeric = const {},
    this.flex,
    this.columnWidths,
  });
  final Widget? caption;
  final List<String> columns;
  final List<List<Widget>> rows;
  final double minWidth;

  /// Row index drawn primary-weak.
  final int? highlight;

  /// Right-aligned column indexes.
  final Set<int> numeric;

  /// Relative column widths (defaults to equal).
  final List<double>? flex;

  /// Explicit column widths (wins over [flex]).
  final Map<int, TableColumnWidth>? columnWidths;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final head = OreumType.micro
        .weight(FontWeight.w500)
        .copyWith(color: k.fgSubtle);
    final body = OreumType.caption.copyWith(color: k.fg);
    final widths = flex ?? List.filled(columns.length, 1.0);
    return Container(
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: lineRing(k),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth < minWidth ? minWidth : box.maxWidth;
          Widget cell(Widget child, int i, {bool header = false}) => Container(
            alignment: numeric.contains(i)
                ? Alignment.topRight
                : Alignment.topLeft,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: DefaultTextStyle.merge(
              style: header ? head : body,
              textAlign: numeric.contains(i) ? TextAlign.right : TextAlign.left,
              child: child,
            ),
          );
          final table = Table(
            columnWidths:
                columnWidths ??
                {
                  for (var i = 0; i < widths.length; i++)
                    i: FlexColumnWidth(widths[i]),
                },
            border: TableBorder(horizontalInside: BorderSide(color: k.line)),
            children: [
              TableRow(
                decoration: BoxDecoration(color: k.fillWeak),
                children: [
                  for (var i = 0; i < columns.length; i++)
                    cell(Text(columns[i]), i, header: true),
                ],
              ),
              for (var r = 0; r < rows.length; r++)
                TableRow(
                  decoration: highlight == r
                      ? BoxDecoration(color: k.primaryWeak)
                      : null,
                  children: [
                    for (var i = 0; i < rows[r].length; i++)
                      cell(rows[r][i], i),
                  ],
                ),
            ],
          );
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: w,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (caption != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: k.line)),
                      ),
                      child: DefaultTextStyle.merge(
                        style: OreumType.micro
                            .weight(FontWeight.w600)
                            .copyWith(color: k.fgSubtle),
                        child: caption!,
                      ),
                    ),
                  table,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A bullet list of widgets (list-disc pl-5).
class BulletList extends StatelessWidget {
  const BulletList({super.key, required this.items, this.spacing = 6});
  final List<Widget> items;
  final double spacing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < items.length; i++)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : spacing),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(width: 6, child: Text('•')),
              const SizedBox(width: 10),
              Expanded(child: items[i]),
            ],
          ),
        ),
    ],
  );
}

/// A rounded box with a dashed 1 px line border (border-dashed border-line).
class DashedBox extends StatelessWidget {
  const DashedBox({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = 16,
    this.color,
    this.width = 1,
    this.circle = false,
    this.fill,
  });
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color? color;
  final double width;
  final bool circle;
  final Color? fill;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _DashPainter(
      color: color ?? context.tokens.line,
      radius: radius,
      width: width,
      circle: circle,
      fill: fill,
    ),
    child: Padding(padding: padding, child: child),
  );
}

class _DashPainter extends CustomPainter {
  _DashPainter({
    required this.color,
    required this.radius,
    required this.width,
    required this.circle,
    this.fill,
  });
  final Color color;
  final double radius;
  final double width;
  final bool circle;
  final Color? fill;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final path = Path();
    if (circle) {
      path.addOval(rect);
    } else {
      path.addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    }
    if (fill != null) canvas.drawPath(path, Paint()..color = fill!);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final dash = width * 3 + 1, gap = width * 2 + 1;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + dash), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.width != width ||
      old.fill != fill;
}
