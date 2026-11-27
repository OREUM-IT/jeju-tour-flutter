/// 화면 하단 (App.tsx footer) — 오름잇 (OREUM IT) + tagline, 데이터 출처 ·
/// 규제 확인 links and the REPLAY button (intro again). Drawn at the end of
/// every page scroll through PageChrome.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/i18n.dart';
import '../theme/breakpoints.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../ui/icons/oreum_icons.dart';
import '../ui/pressable.dart';
import 'intents.dart';
import 'menus.dart';

class AppFooter extends ConsumerWidget {
  const AppFooter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.tokens;
    final intents = ref.read(appIntentsProvider);
    final screen = context.screen;
    final about = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '오름잇 (OREUM IT)',
          style: OreumType.label.weight(FontWeight.w700).copyWith(color: k.fg),
        ),
        const SizedBox(height: 4),
        Text(
          context.t('제주 여행을 테마로 고르고 코스로 엮어요 — 한라산 등반과 0 to 1947 챌린지까지.'),
          style: OreumType.caption.copyWith(color: k.fgSubtle),
        ),
      ],
    );
    Widget link(String label, VoidCallback onTap) => Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      builder: (_, s) => Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: s.hovered ? k.fill : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          context.t(label),
          style: OreumType.caption
              .weight(FontWeight.w500)
              .copyWith(
                color: s.hovered ? k.fg : k.fgMuted,
                decoration: s.hovered ? TextDecoration.underline : null,
              ),
        ),
      ),
    );
    final replay = Pressable(
      onTap: intents.replayIntro,
      semanticLabel: context.t('시작 화면 다시 보기'),
      borderRadius: BorderRadius.circular(8),
      builder: (_, s) => Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: s.hovered ? k.fill : k.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: k.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            OreumIcon('replay', size: 16, color: s.hovered ? k.fg : k.fgMuted),
            const SizedBox(width: 6),
            Text(
              'REPLAY',
              style: OreumType.caption
                  .weight(FontWeight.w600)
                  .copyWith(
                    color: s.hovered ? k.fg : k.fgMuted,
                    letterSpacing: 13 * .05,
                  ),
            ),
          ],
        ),
      ),
    );
    final nav = Semantics(
      container: true,
      label: context.t('하단 메뉴'),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final m in footerViews) link(m.label, () => intents.go(m.view)),
          replay,
        ],
      ),
    );
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: k.surface,
        border: Border(top: BorderSide(color: k.line)),
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: Breakpoints.contentMax),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: screen.gutter,
              vertical: 32,
            ),
            child: screen.md
                ? Row(
                    children: [
                      Expanded(child: about),
                      const SizedBox(width: 16),
                      nav,
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      about,
                      const SizedBox(height: 16),
                      Transform.translate(
                        offset: const Offset(-8, 0),
                        child: nav,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
