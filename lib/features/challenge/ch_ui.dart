/// 챌린지 · 인증 화면이 같이 쓰는 모양 (challenge/Checkin.tsx CH) — 오류 상자 ·
/// 지도 틀 · 결과 머리 · 시험 체크 · 측정값 칸 · 기록 카드 · 회색 안내 ·
/// 검사 목록 (cert/CertPage.tsx CheckList). Token colours only, no shadows.
library;

import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/pressable.dart';
import 'models.dart';

const tabular = [FontFeature.tabularFigures()];

/// Equal columns with [gap]; rows grow to the tallest cell.
class GridCols extends StatelessWidget {
  const GridCols({
    super.key,
    required this.cols,
    required this.children,
    this.gap = 12,
    this.rowGap,
    this.stretch = true,
  });
  final int cols;
  final List<Widget> children;
  final double gap;
  final double? rowGap;
  final bool stretch;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += cols) {
      final cells = <Widget>[];
      for (var j = 0; j < cols; j++) {
        if (j > 0) cells.add(SizedBox(width: gap));
        final idx = i + j;
        cells.add(
          Expanded(
            child: idx < children.length ? children[idx] : const SizedBox(),
          ),
        );
      }
      if (rows.isNotEmpty) rows.add(SizedBox(height: rowGap ?? gap));
      rows.add(
        stretch
            ? IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: cells,
                ),
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: cells,
              ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: rows,
    );
  }
}

/// CH.stats — 숫자 칸 격자: 1 px lines between cells, ring outside, radius 16.
class LineGrid extends StatelessWidget {
  const LineGrid({super.key, required this.cols, required this.children});
  final int cols;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.line,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: GridCols(
        cols: cols,
        gap: 1,
        children: [
          for (final c in children) ColoredBox(color: k.surface, child: c),
        ],
      ),
    );
  }
}

/// CH.measure — 측정값 네 칸 in a fill-weak box (2 cols, 4 from sm).
class MeasureGrid extends StatelessWidget {
  const MeasureGrid({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final sm = MediaQuery.sizeOf(context).width >= 640;
    return Container(
      decoration: BoxDecoration(
        color: k.fillWeak,
        borderRadius: BorderRadius.circular(12),
      ),
      child: GridCols(cols: sm ? 4 : 2, gap: 0, children: children),
    );
  }
}

/// CH.note — 회색 안내 한 줄 (icon + text).
class ChNote extends StatelessWidget {
  const ChNote({
    super.key,
    this.icon = 'info',
    required this.child,
    this.iconColor,
  });
  final String icon;
  final Widget child;
  final Color? iconColor;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: k.fillWeak,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: k.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: OreumIcon(icon, size: 16, color: iconColor ?? k.fgSubtle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DefaultTextStyle.merge(
              style: OreumType.caption.copyWith(color: k.fgMuted),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

/// CH.error — 오류 · 실패 안내 (role=alert).
class ChError extends StatelessWidget {
  const ChError(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: k.dangerWeak,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(text, style: OreumType.label.copyWith(color: k.danger)),
      ),
    );
  }
}

/// CH.check — 「집에서 시험하기」 체크 줄 (min height 44).
class ChCheck extends StatelessWidget {
  const ChCheck({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.sub,
    this.small = false,
  });
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;
  final String? sub;
  final bool small;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final style = (small ? OreumType.caption : OreumType.label).copyWith(
      color: sub != null ? k.fg : k.fgMuted,
    );
    return MergeSemantics(
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: small ? 40 : 44),
          child: Row(
            crossAxisAlignment: sub != null
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: small ? 16 : 20,
                height: small ? 16 : 20,
                child: Checkbox(
                  value: value,
                  onChanged: onChanged == null
                      ? null
                      : (v) => onChanged!(v ?? false),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  activeColor: k.primary,
                ),
              ),
              SizedBox(width: small ? 8 : 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: style),
                    if (sub != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          sub!,
                          style: OreumType.caption.copyWith(color: k.fgSubtle),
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

/// App-only addition kept on purpose (plan.json portingNotes §5): nothing is
/// sent until the person ticks this.
class ConsentCheck extends StatelessWidget {
  const ConsentCheck({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => ChCheck(
    value: value,
    onChanged: onChanged,
    label: context.t('닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.'),
    sub: context.t('사진과 위치는 인증 버튼을 누를 때 전송됩니다.'),
  );
}

/// Web `Stat` — label 13 fg-subtle, value 17 bold, optional sub (padding 16×12).
class ChStat extends StatelessWidget {
  const ChStat({super.key, required this.label, required this.value, this.sub});
  final String label;
  final String value;
  final String? sub;
  @override
  Widget build(BuildContext context) =>
      StatTile(label: label, value: value, sub: sub);
}

/// CH.cardHead — 제목 + 오른쪽 배지.
class ChCardHead extends StatelessWidget {
  const ChCardHead({super.key, required this.title, this.badge});
  final String title;
  final Widget? badge;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: OreumType.bodyLg
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
          ),
        ),
        if (badge != null) ...[const SizedBox(width: 8), badge!],
      ],
    );
  }
}

/// Section title (CH.sectionTitle — mb-4).
class ChSectionTitle extends StatelessWidget {
  const ChSectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Semantics(
      header: true,
      child: Text(text, style: UiText.sectionTitle(context.tokens)),
    ),
  );
}

/// Vertical stack with a fixed gap (space-y-*).
class Gap extends StatelessWidget {
  const Gap({super.key, required this.children, this.gap = 16});
  final List<Widget> children;
  final double gap;
  @override
  Widget build(BuildContext context) => Column(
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

/// `grid gap-6 lg:grid-cols-[1fr_1fr]` — two columns from 1024.
class TwoPane extends StatelessWidget {
  const TwoPane({
    super.key,
    required this.left,
    required this.right,
    this.gap = 24,
  });
  final Widget left, right;
  final double gap;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width >= 1024) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: left),
          SizedBox(width: gap),
          Expanded(child: right),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        left,
        SizedBox(height: gap),
        right,
      ],
    );
  }
}

/// Number of record-card columns (sm:2 · lg:3).
int recordCols(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  return w >= 1024
      ? 3
      : w >= 640
      ? 2
      : 1;
}

const resultLabel = {
  CheckResult.pass: '통과',
  CheckResult.review: '검토',
  CheckResult.fail: '불가',
  CheckResult.info: '참고',
};

/// CheckList — 검사 결과 목록 (통과 · 검토 · 불가 · 참고) with translated detail.
class CheckList extends StatelessWidget {
  const CheckList({super.key, required this.checks});
  final List<Check> checks;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final tr = context.translator;
    (Color, Color) tone(CheckResult r) => switch (r) {
      CheckResult.pass => (k.successWeak, k.success),
      CheckResult.review => (k.warningWeak, k.warning),
      CheckResult.fail => (k.dangerWeak, k.danger),
      CheckResult.info => (k.fill, k.fgMuted),
    };
    return ListCard(
      children: [
        for (final c in checks)
          Padding(
            key: ValueKey('check-${c.key}'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  constraints: const BoxConstraints(minWidth: 44),
                  margin: const EdgeInsets.only(top: 1),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tone(c.result).$1,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    context.t(resultLabel[c.result]!),
                    style: OreumType.micro
                        .weight(FontWeight.w600)
                        .copyWith(color: tone(c.result).$2),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: context.t(c.label),
                          style: OreumType.caption
                              .weight(FontWeight.w600)
                              .copyWith(color: k.fg),
                        ),
                        TextSpan(
                          text: ' — ${translatePublicText(tr.call, c.detail)}',
                          style: OreumType.caption.copyWith(color: k.fgMuted),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// CH.record — 기록 카드 frame (surface, ring, radius 16, clipped).
class RecordCard extends StatelessWidget {
  const RecordCard({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

/// CH.noPhoto — 사진 없을 때 자리.
class NoPhoto extends StatelessWidget {
  const NoPhoto(this.text, {super.key, this.height = 96});
  final String text;
  final double height;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      height: height,
      alignment: Alignment.center,
      color: k.fill,
      child: Text(text, style: OreumType.caption.copyWith(color: k.fgSubtle)),
    );
  }
}

/// A network photo from the API (relative '/api/…' URLs resolved by the
/// caller) with the no-photo fallback.
class ApiPhoto extends StatelessWidget {
  const ApiPhoto({
    super.key,
    required this.url,
    required this.height,
    required this.alt,
    this.radius = 0,
    this.width,
  });
  final String? url;
  final double height;
  final double? width;
  final String alt;
  final double radius;
  @override
  Widget build(BuildContext context) {
    if (url == null) return NoPhoto(context.t('사진 없음'), height: height);
    return Semantics(
      image: true,
      label: alt,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.network(
          url!,
          height: height,
          width: width ?? double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              NoPhoto(context.t('사진 없음'), height: height),
        ),
      ),
    );
  }
}

/// 글자 링크 버튼 (TextButton) whose label wraps on narrow screens — the kit's
/// OreumTextButton keeps one line.
class ChTextButton extends StatelessWidget {
  const ChTextButton({super.key, required this.onPressed, required this.label});
  final VoidCallback? onPressed;
  final String label;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      builder: (context, s) {
        final color = s.hovered ? k.primaryStrong : k.textPrimary;
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: OreumType.label
                      .weight(FontWeight.w600)
                      .copyWith(color: color),
                ),
              ),
              const SizedBox(width: 2),
              OreumIcon('chevron-right', size: 16, color: color),
            ],
          ),
        );
      },
    );
  }
}
