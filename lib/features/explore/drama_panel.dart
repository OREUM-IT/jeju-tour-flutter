/// 드라마 배경 테마 패널 (Drama.tsx DramaPanel) — the theme intro, one scene
/// rail per work (‹ › buttons, at most one inline player: playingId) and
/// 「촬영지 n곳 코스에 모두 담기」.
library;

import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../models/course_place.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/pressable.dart';
import '../place/drama.dart';
import '../place/links.dart';

class DramaPanel extends StatefulWidget {
  const DramaPanel({
    super.key,
    required this.theme,
    required this.places,
    required this.inCourse,
    required this.onOpen,
    required this.onToggle,
    required this.onAddAll,
  });
  final JsonMap? theme;
  final List<CoursePlace> places;
  final bool Function(String id) inCourse;
  final ValueChanged<String> onOpen;
  final ValueChanged<CoursePlace> onToggle;
  final ValueChanged<List<CoursePlace>> onAddAll;
  @override
  State<DramaPanel> createState() => _DramaPanelState();
}

class _DramaPanelState extends State<DramaPanel> {
  String? _playing;
  final _rails = <String, ScrollController>{};

  @override
  void dispose() {
    for (final c in _rails.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _slide(String key, int dir) {
    final c = _rails[key];
    if (c == null || !c.hasClients) return;
    setState(() => _playing = null);
    final target = (c.offset + dir * (320 + 12)).clamp(
      0.0,
      c.position.maxScrollExtent,
    );
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      c.jumpTo(target);
    } else {
      c.animateTo(
        target,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final locale = t.locale;
    final theme = widget.theme;
    final scenes =
        widget.places.where((p) => p.drama?.scene != null).toList()
          ..sort((a, b) => a.drama!.order.compareTo(b.drama!.order));
    final works = [
      for (final w in asMaps(theme?['works']))
        (w: w, list: scenes.where((p) => p.drama!.work == w['key']).toList()),
    ].where((x) => x.list.isNotEmpty).toList();
    final missing = scenes.where((p) => !widget.inCourse(p.id)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (theme != null) ...[
          Kicker(pickText(theme['label'], locale)),
          const SizedBox(height: 4),
          Text(
            pickText(theme['title'], locale),
            style: UiText.sectionTitle(k),
          ),
          const SizedBox(height: 6),
          Text(
            pickText(theme['body'], locale),
            style: OreumType.label.copyWith(color: k.fgMuted),
          ),
          const SizedBox(height: 20),
        ],
        for (final (:w, :list) in works) ...[
          _rail(context, w, list),
          const SizedBox(height: 24),
        ],
        OreumButton(
          size: ButtonSize.lg,
          block: true,
          icon: missing.isNotEmpty ? 'plus' : 'check',
          onPressed: missing.isEmpty ? null : () => widget.onAddAll(missing),
          child: Text(
            missing.isNotEmpty
                ? t('촬영지 {n}곳 코스에 모두 담기', {'n': missing.length})
                : t('촬영지를 모두 담았어요'),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${t('아래 목록은 촬영지와 테마 동선 추천 장소예요')} · Tour Navigator',
          style: OreumType.caption.copyWith(color: k.fgSubtle),
        ),
      ],
    );
  }

  Widget _rail(BuildContext context, JsonMap w, List<CoursePlace> list) {
    final k = context.tokens;
    final t = context.translator;
    final key = asString(w['key']);
    final title = pickText(w, t.locale);
    final rail = _rails.putIfAbsent(key, ScrollController.new);
    Widget arrow(int dir) => Pressable(
      onTap: () => _slide(key, dir),
      semanticLabel: '$title ${t(dir < 0 ? '이전 장면' : '다음 장면')}',
      borderRadius: BorderRadius.circular(40),
      builder: (_, s) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: s.hovered ? k.line : k.fill,
        ),
        child: Center(
          child: OreumIcon(
            dir < 0 ? 'chevron-left' : 'chevron-right',
            size: 20,
            color: k.fg,
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(title, style: UiText.cardTitle(k)),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${w['year']} · ${t('장면 {n}개', {'n': list.length})}',
                  style: UiText.meta(k),
                ),
                const SizedBox(width: 8),
                arrow(-1),
                const SizedBox(width: 8),
                arrow(1),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, c) {
            final cardW = math320(c.maxWidth);
            return SingleChildScrollView(
              controller: rail,
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < list.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    SizedBox(width: cardW, child: _card(context, list[i])),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  /// w-[320px] max-w-[85%].
  static double math320(double width) => width * .85 < 320 ? width * .85 : 320;

  Widget _card(BuildContext context, CoursePlace p) {
    final k = context.tokens;
    final t = context.translator;
    final d = p.drama!;
    final on = widget.inCourse(p.id);
    final playing = _playing == p.id;
    final firstClip = d.clips != null && d.clips!.isNotEmpty ? d.clips!.first : null;
    final thumb = firstClip != null ? clipThumb(firstClip.id) : d.img;
    Widget small(String label, String icon, bool filled, VoidCallback onTap, {bool? pressed, String? semantic}) =>
        Pressable(
          onTap: onTap,
          toggled: pressed,
          semanticLabel: semantic,
          borderRadius: BorderRadius.circular(12),
          builder: (_, s) => Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: filled
                  ? k.primary
                  : (icon == 'play'
                        ? (s.hovered ? k.line : k.fill)
                        : k.primaryWeak),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OreumIcon(
                  icon,
                  size: 14,
                  strokeWidth: 2.4,
                  color: filled
                      ? Colors.white
                      : icon == 'play'
                      ? k.fg
                      : k.primaryStrong,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OreumType.caption
                        .weight(FontWeight.w600)
                        .copyWith(
                          color: filled
                              ? Colors.white
                              : icon == 'play'
                              ? k.fg
                              : k.primaryStrong,
                        ),
                  ),
                ),
              ],
            ),
          ),
        );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (playing)
            ClipsLoader(
              key: ValueKey('inline-${p.id}'),
              placeId: p.id,
              drama: d,
              builder: (context, clips, loading) => clips.isNotEmpty
                  ? ClipPlayer(clips: clips, autoPlay: true)
                  : AspectRatio(
                      aspectRatio: 16 / 9,
                      child: ColoredBox(
                        color: k.fill,
                        child: Center(
                          child: loading
                              ? Text(
                                  t('장면 영상을 찾는 중…'),
                                  style: OreumType.caption.copyWith(
                                    color: k.fgMuted,
                                  ),
                                )
                              : d.query != null
                              ? SheetLink(
                                  label: '${t('유튜브에서 장면 찾아보기')} (${t('새 창')})',
                                  url: sceneSearchUrl(d.query!),
                                  external: false,
                                )
                              : Text(
                                  t('등록된 영상이 없어요'),
                                  style: OreumType.caption.copyWith(
                                    color: k.fgMuted,
                                  ),
                                ),
                        ),
                      ),
                    ),
            )
          else
            Pressable(
              onTap: () => setState(() => _playing = p.id),
              semanticLabel: '${p.name} ${t('장면 영상 보기')}',
              builder: (_, _) => AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: k.fill,
                      child: Center(
                        child: OreumIcon(
                          'camera',
                          size: 28,
                          strokeWidth: 1.6,
                          color: k.fgDisabled,
                        ),
                      ),
                    ),
                    if (thumb != null)
                      Image.network(
                        thumb,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    if (firstClip != null)
                      Center(
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black.withValues(alpha: .7),
                          ),
                          child: const Center(
                            child: OreumIcon(
                              'play',
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Kicker(
                  t('장면 {n}', {'n': (d.scene ?? '').replaceAll(RegExp(r'\D'), '')}),
                ),
                const SizedBox(height: 2),
                Text(
                  d.sceneTitle != null ? t(d.sceneTitle!) : p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OreumType.label
                      .weight(FontWeight.w600)
                      .copyWith(color: k.fg),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    OreumIcon('map-pin', size: 14, color: k.fgSubtle),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: OreumType.caption.copyWith(color: k.fgSubtle),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Pressable(
                onTap: () {
                  setState(() => _playing = null);
                  widget.onOpen(p.id);
                },
                builder: (_, _) => ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 32),
                  child: Align(
                    widthFactor: 1,
                    child: Text(
                      t('장소 상세 보기'),
                      style: OreumType.caption.copyWith(color: k.textPrimary),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: small(
                    t(playing ? '영상 닫기' : '장면'),
                    'play',
                    false,
                    () => setState(() => _playing = playing ? null : p.id),
                    pressed: playing,
                    semantic: '${p.name} ${t(playing ? '영상 닫기' : '장면 영상 보기')}',
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: small(
                    on ? t('담음') : t('담기'),
                    on ? 'check' : 'plus',
                    on,
                    () => widget.onToggle(p),
                    pressed: on,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
