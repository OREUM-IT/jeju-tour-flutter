/// 첫 방문 · 새로고침 때 뜨는 안내 (components/Guide.tsx WelcomeModal) —
/// 이렇게 사용하세요 3단계, 메뉴 한눈에, 닫기 / 오늘 하루 안 보기
/// ('oreum-welcome-hide-until' = today in KST).
library;

import 'package:flutter/material.dart';

import '../i18n/i18n.dart';
import '../theme/breakpoints.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../ui/buttons.dart';
import '../ui/containers.dart';
import '../ui/icons/oreum_icons.dart';
import '../ui/modal.dart';
import 'menus.dart';

const welcomeSteps = <(String, String)>[
  ('테마 고르기', '홈에서 끌리는 테마나 인기 관광지·추천 코스를 고르세요. 1분 설문으로 나에게 맞는 코스를 추천받을 수도 있어요.'),
  (
    '코스 만들기',
    '일정 정보를 입력하고 추천이나 지도에서 장소를 담으세요. 「담은 장소」에서 「일정 생성」을 누르면 날짜별 동선과 시간표를 볼 수 있어요.',
  ),
  ('내 여행에 저장', '코스 빌더 플랜과 한라산 등반 일정을 저장해 두고, 여행 중에 다시 불러와요.'),
];

/// ROW_ICON — 데이터 출처 uses the list icon (실시간 기상 has the chart).
String menuRowIcon(AppView v) =>
    v == AppView.data ? 'list' : (navIcon[v.id] ?? 'planner');

/// Opens the welcome modal. [onGo] navigates (the caller closes popups);
/// [onHideToday] stores the KST hide-until date.
Future<void> showWelcomeModal(
  BuildContext context, {
  required void Function(AppView view) onGo,
  required VoidCallback onHideToday,
}) => showOreumModal<void>(
  context,
  title: context.t('오름잇 이용 안내'),
  size: ModalSize.lg,
  routeSettings: const RouteSettings(name: 'welcome'),
  builder: (ctx) => WelcomeBody(
    onGo: (v) {
      Navigator.of(ctx).pop();
      onGo(v);
    },
    onClose: () => Navigator.of(ctx).pop(),
    onHideToday: () {
      onHideToday();
      Navigator.of(ctx).pop();
    },
  ),
);

class WelcomeBody extends StatelessWidget {
  const WelcomeBody({
    super.key,
    required this.onGo,
    required this.onClose,
    required this.onHideToday,
  });
  final void Function(AppView view) onGo;
  final VoidCallback onClose;
  final VoidCallback onHideToday;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final sm = context.screen.sm;
    Widget step(int i) {
      final (title, desc) = welcomeSteps[i];
      return Container(
        color: k.surface,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Rank(i + 1),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.t(title),
                    style: OreumType.body
                        .weight(FontWeight.w600)
                        .copyWith(color: k.fg),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    context.t(desc),
                    style: OreumType.caption.copyWith(color: k.fgMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget row(MenuItem m) => ListRow(
      onTap: () => onGo(m.view),
      children: [
        ExcludeSemantics(
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: k.fill, shape: BoxShape.circle),
            child: OreumIcon(menuRowIcon(m.view), size: 18, color: k.fgMuted),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.t(m.label),
                style: OreumType.body
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fg),
              ),
              const SizedBox(height: 2),
              Text(
                context.t(m.desc),
                style: OreumType.caption.copyWith(color: k.fgMuted),
              ),
            ],
          ),
        ),
        OreumIcon('chevron-right', size: 20, color: k.fgSubtle),
      ],
    );

    final title = OreumType.bodyLg
        .weight(FontWeight.w700)
        .copyWith(color: k.fg);
    final steps = [for (var i = 0; i < welcomeSteps.length; i++) step(i)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.t(
            '제주 여행을 테마로 고르고 코스로 엮어 주는 여행 앱이에요. 한라산 등반과 0 to 1947 챌린지는 하나의 테마로 들어 있어요.',
          ),
          style: OreumType.label.copyWith(color: k.fgMuted),
        ),
        const SizedBox(height: 24),
        Text(context.t('이렇게 사용하세요'), style: title),
        const SizedBox(height: 12),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: k.line,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: k.line),
          ),
          child: sm
              ? IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < steps.length; i++) ...[
                        if (i > 0) const SizedBox(width: 1),
                        Expanded(child: steps[i]),
                      ],
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < steps.length; i++) ...[
                      if (i > 0) const SizedBox(height: 1),
                      steps[i],
                    ],
                  ],
                ),
        ),
        const SizedBox(height: 24),
        Text(context.t('메뉴 한눈에'), style: title),
        const SizedBox(height: 12),
        ListCard(
          children: [
            for (final m in [...menus, ...footerViews]) row(m),
          ],
        ),
        const SizedBox(height: 24),
        OreumButton(
          onPressed: onClose,
          size: ButtonSize.lg,
          block: true,
          child: Text(context.t('닫기')),
        ),
        const SizedBox(height: 4),
        OreumButton(
          onPressed: onHideToday,
          variant: ButtonVariant.ghost,
          block: true,
          child: Text(context.t('오늘 하루 안 보기')),
        ),
      ],
    );
  }
}
