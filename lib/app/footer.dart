/// 화면 하단 (App.tsx footer) — 오름잇 (OREUM IT) + tagline, 데이터 출처 ·
/// 규제 확인 links, the 개인정보처리방침 link (external browser) and the
/// REPLAY button (intro again). Drawn at the end of every page scroll
/// through PageChrome.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/privacy.dart';
import '../i18n/i18n.dart';
import '../theme/breakpoints.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../ui/common.dart' show openLink;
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
    // `inline-flex min-h-11 items-center rounded-lg px-2`: as wide as its
    // text and padding, so the links stand side by side and go to the next
    // row only when they do not fit. (No `alignment` on the box: inside a
    // Wrap it would stretch each link to a full row.)
    Widget link(
      String label,
      VoidCallback onTap, {
      FontWeight weight = FontWeight.w500,
      bool button = true,
    }) => Pressable(
      onTap: onTap,
      button: button,
      borderRadius: BorderRadius.circular(8),
      builder: (_, s) => Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: s.hovered ? k.fill : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // A label wider than the row (long languages) wraps.
            Flexible(
              child: Text(
                context.t(label),
                style: OreumType.caption
                    .weight(weight)
                    .copyWith(
                      color: s.hovered ? k.fg : k.fgMuted,
                      decoration: s.hovered ? TextDecoration.underline : null,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
    // `<a href={PRIVACY_URL} target="_blank">` — font-semibold, opens the
    // policy outside the app. A link for a screen reader, without `linkUrl`:
    // on Flutter web that would make the browser follow it in this tab too.
    final privacy = Semantics(
      link: true,
      child: link(
        '개인정보처리방침',
        () => openLink(context, privacyUrl),
        weight: FontWeight.w600,
        button: false,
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
          privacy,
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
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: screen.md
                ? Padding(
                    padding: EdgeInsets.symmetric(horizontal: screen.gutter),
                    child: Row(
                      children: [
                        Expanded(child: about),
                        const SizedBox(width: 16),
                        nav,
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: screen.gutter,
                        ),
                        child: about,
                      ),
                      const SizedBox(height: 16),
                      // `-ml-2`: the row starts 8 px left of the text (the
                      // first link's label lines up with it) and is that
                      // much wider.
                      Padding(
                        padding: EdgeInsets.only(
                          left: screen.gutter - 8,
                          right: screen.gutter,
                        ),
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
