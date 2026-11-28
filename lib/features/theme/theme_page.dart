/// 🎨 테마 (client/features/theme/ThemePage.tsx) — 쪽 머리 · 맞춤 여행 설문 띠 ·
/// 테마 포스터 8 · 나만의 테마 · 분류로 찾기.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/intents.dart';
import '../../app/locations.dart';
import '../../app/menus.dart';
import '../../i18n/i18n.dart';
import '../../models/categories.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/containers.dart';
import '../../ui/icons/cat_icons.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/page_scroll.dart';
import '../../ui/pressable.dart';
import '../home/home_parts.dart';
import '../home/places_view.dart';
import '../questionnaire/entry.dart';
import 'custom_themes_section.dart';
import 'themes.dart';

/// 포스터에 없는 장소 분류 — 「분류로 찾기」 칸.
final restCats = [
  for (final c in cats)
    if (!themeCats.contains(c.key)) c,
];

/// 제목의 줄바꿈 — 일본어 · 중국어 · 광둥어는 붙이고, 나머지는 띄어 잇는다.
String posterTitle(String title, AppLocale locale) => title.replaceAll(
  '\n',
  const {
        AppLocale.ja,
        AppLocale.zh,
        AppLocale.zhTW,
        AppLocale.yue,
      }.contains(locale)
      ? ''
      : ' ',
);

class ThemePage extends ConsumerStatefulWidget {
  const ThemePage({
    super.key,
    this.openQuiz = false,
    this.createRequest = 0,
    required this.onCreateRequestHandled,
  });
  final bool openQuiz;
  final int createRequest;
  final VoidCallback onCreateRequestHandled;

  @override
  ConsumerState<ThemePage> createState() => _ThemePageState();
}

class _ThemePageState extends ConsumerState<ThemePage> {
  bool _quizOpen = false;

  @override
  void initState() {
    super.initState();
    if (widget.openQuiz) _scheduleQuiz();
  }

  @override
  void didUpdateWidget(ThemePage old) {
    super.didUpdateWidget(old);
    // ?quiz=1 arriving on an already mounted 테마 (ThemePage.tsx:76-78).
    if (widget.openQuiz && !old.openQuiz) _scheduleQuiz();
  }

  void _scheduleQuiz() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openQuiz();
    });
  }

  /// ThemePage.tsx:79-83 changeQuiz(false) — closing drops 'quiz' from the
  /// address without a new history entry (history.replaceState).
  Future<void> _openQuiz() async {
    if (_quizOpen) return;
    _quizOpen = true;
    try {
      await openThemeQuiz(context);
    } finally {
      _quizOpen = false;
    }
    if (!mounted) return;
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    final uri = router.routerDelegate.currentConfiguration.uri;
    if (uri.path == AppPaths.theme && uri.queryParameters.containsKey('quiz')) {
      final rest = {...uri.queryParameters}..remove('quiz');
      final next = Uri(
        path: AppPaths.theme,
        queryParameters: rest.isEmpty ? null : rest,
      ).toString();
      if (!mounted) return;
      Router.neglect(context, () => router.go(next));
    }
  }

  @override
  Widget build(BuildContext context) {
    final intents = ref.read(appIntentsProvider);
    final screen = context.screen;
    final t = context.t;
    final k = context.tokens;
    return PlacesBuilder(
      builder: (context, res) {
        String count(int? n) => t('{n}곳', {'n': n ?? '…'});
        final gap = SizedBox(height: screen.lg ? 56 : 40);
        return PageScroll(
          padding: EdgeInsets.only(top: screen.md ? 32 : 24, bottom: 64),
          children: [
            PageHeader(
              kicker: t('테마'),
              title: t('테마로 고르는 제주 여행'),
              desc: t('레저·스포츠부터 문화·역사, 예술·전시까지 — 끌리는 테마로 제주를 여행하세요.'),
            ),
            const SizedBox(height: 24),
            SoftBanner(
              title: t('맞춤 여행 설문'),
              sub: t('일정과 여행 조건, 관심 테마를 고르고 내 여행을 준비해요.'),
              onPressed: _openQuiz,
            ),
            SizedBox(height: screen.lg ? 48 : 40),
            Section(
              title: t('테마 고르기'),
              meta: t('{n}개', {'n': jejuThemes.length}),
              child: SimpleGrid(
                columns: screen.md ? 3 : 2,
                gap: screen.lg ? 24 : (screen.md ? 16 : 12),
                rowGap: screen.md ? 32 : 28,
                children: [
                  for (final th in jejuThemes)
                    ThemePoster(
                      theme: th,
                      meta: th.to is ThemeToCat
                          ? count(
                              res.data == null
                                  ? null
                                  : res.byCat[(th.to as ThemeToCat).cat.name] ??
                                        0,
                            )
                          : t(th.meta ?? th.kicker),
                      onPressed: () => openTheme(th, intents, BackTarget.theme),
                    ),
                ],
              ),
            ),
            gap,
            CustomThemesSection(
              places: res.places,
              placesLoading: res.loading && res.data == null,
              placesError: res.error,
              createRequest: widget.createRequest,
              onCreateRequestHandled: widget.onCreateRequestHandled,
            ),
            gap,
            Section(
              title: t('분류로 찾기'),
              desc: t('분류를 누르면 코스 빌더 지도에서 그 장소들을 보고 바로 코스에 담아요'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SimpleGrid(
                    columns: screen.md ? 3 : 2,
                    gap: screen.md ? 12 : 10,
                    children: [
                      for (final c in restCats)
                        ThemeTile(
                          onPressed: () => intents.openPlaces(cat: c.key),
                          label: t(c.label),
                          sub: count(
                            res.data == null
                                ? null
                                : res.byCat[c.key.name] ?? 0,
                          ),
                          icon: HomeCircle(child: CatGlyph(c.key, size: 18)),
                        ),
                      ThemeTile(
                        onPressed: () => intents.openPlaces(allCats: true),
                        label: t('전체 장소'),
                        sub: count(res.count),
                        icon: HomeCircle(
                          child: OreumIcon('map', size: 18, color: k.fgMuted),
                        ),
                      ),
                    ],
                  ),
                  if (res.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        '${t('장소 목록을 불러오지 못했습니다')}: ${t(res.error!)}',
                        style: OreumType.label.copyWith(color: k.danger),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 테마 포스터 — 사진 위 흰 상자 윗글(짧은 테마 이름), 아래 제목 · 설명 · 곳 수.
/// 사진이 없으면 테마색 그라데이션 위 선 아이콘.
class ThemePoster extends StatelessWidget {
  const ThemePoster({
    super.key,
    required this.theme,
    required this.meta,
    required this.onPressed,
  });
  final JejuTheme theme;
  final String meta;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final screen = context.screen;
    final th = theme;
    final title = posterTitle(t(th.title), context.appLocale);
    final src = th.thumb ?? th.img;
    final ratio = screen.lg ? 4 / 3 : (screen.md ? 4 / 5 : 3 / 4);
    Widget photo() {
      final fit = BoxFit.cover;
      final align = th.pos ?? Alignment.center;
      Widget fallback() => _Gradient(theme: th);
      if (src == null) return fallback();
      return src.startsWith('http')
          ? Image.network(
              src,
              fit: fit,
              alignment: align,
              errorBuilder: (_, _, _) => fallback(),
            )
          : Image.asset(
              src,
              fit: fit,
              alignment: align,
              errorBuilder: (_, _, _) => fallback(),
            );
    }

    return Pressable(
      onTap: onPressed,
      pressScale: .98,
      borderRadius: BorderRadius.circular(16),
      semanticLabel: '${t(th.tab)} $title, ${t(th.sub)}, $meta',
      builder: (_, s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: ratio,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ColoredBox(
                color: OreumTokens.ink,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: s.hovered ? 1.03 : 1,
                      duration: const Duration(milliseconds: 300),
                      child: photo(),
                    ),
                    Positioned(
                      left: screen.md ? 12 : 10,
                      top: screen.md ? 12 : 10,
                      child: PhotoKicker(t(th.tab)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: (screen.md ? OreumType.bodyLg : OreumType.label)
                .weight(FontWeight.w700)
                .copyWith(
                  color: k.fg,
                  height: 1.375,
                  decoration: s.hovered ? TextDecoration.underline : null,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            t(th.sub),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
          const SizedBox(height: 8),
          Text(
            meta,
            style: OreumType.caption
                .weight(FontWeight.w500)
                .copyWith(
                  color: k.fgSubtle,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
        ],
      ),
    );
  }
}

class _Gradient extends StatelessWidget {
  const _Gradient({required this.theme});
  final JejuTheme theme;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [theme.tint ?? const Color(0xFF3182F6), OreumTokens.ink],
      ),
    ),
    child: theme.glyph == null
        ? null
        : Center(
            child: Opacity(
              opacity: .9,
              child: OreumIcon(
                theme.glyph!,
                size: 56,
                strokeWidth: 1.5,
                color: Colors.white,
              ),
            ),
          ),
  );
}
