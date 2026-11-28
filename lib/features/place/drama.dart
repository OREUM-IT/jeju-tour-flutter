/// 🎬 제주 드라마 배경 (Drama.tsx) — text helpers, the clip lookup (data clips
/// first, GET /api/course/drama/clips/:id only when none were curated), the
/// YouTube scene-segment player (youtube-nocookie, start/end, loaded only
/// after a tap) and the place-sheet DramaSection.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../core/api/api_client.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/course_place.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/pressable.dart';
import 'links.dart';
import 'media.dart';

/// pickText — the language's text → (yue) zh-TW → (non-ko) en → ko.
String pickText(Object? x, AppLocale locale) {
  final m = asMap(x);
  String s(String k) => asString(m[k]);
  final own = s(locale.code);
  if (own.isNotEmpty) return own;
  if (locale == AppLocale.yue && s('zh-TW').isNotEmpty) return s('zh-TW');
  if (locale != AppLocale.ko && s('en').isNotEmpty) return s('en');
  return s('ko');
}

/// dramaDesc — ko/en from the theme, others through t() (or English).
String dramaDesc(CourseDrama d, AppLocale locale, Translate t) {
  if (locale == AppLocale.ko) return d.desc;
  if (locale == AppLocale.en) return d.descEn.isNotEmpty ? d.descEn : d.desc;
  final tr = t(d.desc);
  return tr != d.desc ? tr : (d.descEn.isNotEmpty ? d.descEn : d.desc);
}

/// workTitle — 「폭싹 속았수다 (2025)」 in the screen language.
String workTitle(JsonMap? theme, String? key, AppLocale locale) {
  if (key == null || key.isEmpty) return '';
  for (final w in asMaps(theme?['works'])) {
    if (w['key'] == key) return '${pickText(w, locale)} (${w['year']})';
  }
  return key;
}

String sceneSearchUrl(String query) =>
    'https://www.youtube.com/results?search_query=${Uri.encodeComponent(query)}';
String clipThumb(String id) => 'https://i.ytimg.com/vi/$id/hqdefault.jpg';

/// clipEmbedUrl — only the scene segment plays (start/end).
String clipEmbedUrl(DramaClip c) =>
    'https://www.youtube-nocookie.com/embed/${c.id}?autoplay=1&rel=0&playsinline=1'
    '${(c.start ?? 0) != 0 ? '&start=${c.start}' : ''}'
    '${c.end != null && c.end! > (c.start ?? 0) ? '&end=${c.end}' : ''}';

String _mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

final _clipCache = <String, List<DramaClip>>{};

/// useClips — curated clips (an empty list = none suitable) or one server
/// lookup per place for the session.
Future<List<DramaClip>> loadClips(
  ApiClient api,
  String placeId,
  CourseDrama d,
) async {
  final pre = d.clips;
  if (pre != null) return pre;
  if (d.scene == null) return const [];
  final c = _clipCache[placeId];
  if (c != null) return c;
  try {
    final x = asMap(
      await api.get('/course/drama/clips/${Uri.encodeComponent(placeId)}'),
    );
    final clips = asMaps(x['clips']).map(DramaClip.new).toList();
    _clipCache[placeId] = clips;
    return clips;
  } catch (_) {
    return const [];
  }
}

/// Holds the clips of one place (loading while the lookup runs).
class ClipsLoader extends ConsumerStatefulWidget {
  const ClipsLoader({
    super.key,
    required this.placeId,
    required this.drama,
    required this.builder,
  });
  final String placeId;
  final CourseDrama drama;
  final Widget Function(BuildContext, List<DramaClip> clips, bool loading)
  builder;
  @override
  ConsumerState<ClipsLoader> createState() => _ClipsLoaderState();
}

class _ClipsLoaderState extends ConsumerState<ClipsLoader> {
  List<DramaClip>? _clips;

  @override
  void initState() {
    super.initState();
    _clips = widget.drama.clips ?? _clipCache[widget.placeId];
    if (_clips == null && widget.drama.scene != null) {
      loadClips(ref.read(apiClientProvider), widget.placeId, widget.drama).then(
        (c) {
          if (mounted) setState(() => _clips = c);
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _clips ?? const [],
    widget.drama.scene != null && _clips == null,
  );
}

/// ClipPlayer — the thumbnail first; a tap loads the player (or [autoPlay]).
class ClipPlayer extends StatefulWidget {
  const ClipPlayer({
    super.key,
    required this.clips,
    this.autoPlay = false,
    this.media,
  });
  final List<DramaClip> clips;
  final bool autoPlay;

  /// The sheet's media hub (closing the sheet stops the video).
  final PlaceMedia? media;
  @override
  State<ClipPlayer> createState() => _ClipPlayerState();
}

class _ClipPlayerState extends State<ClipPlayer> {
  int _i = 0;
  late bool _play = widget.autoPlay;
  YoutubePlayerController? _c;

  DramaClip get _clip =>
      widget.clips[_i.clamp(0, widget.clips.length - 1).toInt()];

  @override
  void initState() {
    super.initState();
    widget.media?.registerVideo(this, _stop);
    if (_play) _start();
  }

  @override
  void dispose() {
    widget.media?.unregisterVideo(this);
    final c = _c;
    _c = null;
    if (c != null) unawaited(c.close());
    super.dispose();
  }

  void _stop() {
    final c = _c;
    if (c != null) unawaited(c.pauseVideo());
  }

  void _start() {
    final c = _clip;
    final start = (c.start ?? 0).toDouble();
    final seg = c.end != null && c.end! > (c.start ?? 0);
    final old = _c;
    _c = YoutubePlayerController.fromVideoId(
      videoId: c.id,
      autoPlay: true,
      startSeconds: start == 0 ? null : start,
      endSeconds: seg ? c.end!.toDouble() : null,
      params: const YoutubePlayerParams(
        strictRelatedVideos: true,
        playsInline: true,
        showFullscreenButton: true,
        privacyEnhancedMode: true,
      ),
    );
    if (old != null) unawaited(old.close());
    unawaited(widget.media?.videoStarted(this));
  }

  void _replay() {
    final c = _clip;
    unawaited(
      _c?.loadVideoById(
        videoId: c.id,
        startSeconds: (c.start ?? 0).toDouble(),
        endSeconds: c.end?.toDouble(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final c = _clip;
    final seg = c.end != null && c.end! > (c.start ?? 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: ColoredBox(
            color: Colors.black,
            child: _play && _c != null
                ? YoutubePlayer(controller: _c!, aspectRatio: 16 / 9)
                : Pressable(
                    onTap: () => setState(() {
                      _play = true;
                      _start();
                    }),
                    semanticLabel: '${t('영상 재생')}: ${c.title}',
                    builder: (_, s) => Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          webHtmlElementStrategy:
                              WebHtmlElementStrategy.fallback,
                          clipThumb(c.id),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                        Center(
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: s.hovered
                                  ? const Color(0xFFE62117)
                                  : Colors.black.withValues(alpha: .7),
                            ),
                            child: const Center(
                              child: OreumIcon(
                                'play',
                                size: 24,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        if (seg)
                          Positioned(
                            left: 8,
                            bottom: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: .75),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${t('장면 구간')} ${_mmss(c.start ?? 0)}–${_mmss(c.end!)}',
                                style: OreumType.micro
                                    .weight(FontWeight.w600)
                                    .copyWith(color: Colors.white),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (c.kind != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: c.kind == 'scene' ? k.primaryWeak : k.fill,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    t(c.kind == 'scene' ? '드라마 장면' : '촬영지 소개'),
                    style: OreumType.micro
                        .weight(FontWeight.w600)
                        .copyWith(
                          color: c.kind == 'scene'
                              ? k.primaryStrong
                              : k.fgMuted,
                        ),
                  ),
                ),
              if (c.seen != null)
                Text(
                  t(c.seen!),
                  style: OreumType.caption.copyWith(color: k.fg),
                ),
              Text(
                c.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: OreumType.label
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fg),
              ),
              Text.rich(
                TextSpan(
                  children: [
                    if (c.official)
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: k.dangerWeak,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            t('공식'),
                            style: OreumType.micro
                                .weight(FontWeight.w600)
                                .copyWith(color: k.danger),
                          ),
                        ),
                      ),
                    TextSpan(
                      text:
                          '${c.channel}${c.date != null ? ' · ${c.date}' : ''} · YouTube',
                    ),
                  ],
                ),
                style: OreumType.caption.copyWith(color: k.fgSubtle),
              ),
              if (seg)
                Wrap(
                  spacing: 16,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (_play)
                      Pressable(
                        onTap: _replay,
                        borderRadius: BorderRadius.circular(6),
                        builder: (_, _) => ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 36),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OreumIcon(
                                'replay',
                                size: 16,
                                color: k.textPrimary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                t('구간 다시 보기'),
                                style: OreumType.caption
                                    .weight(FontWeight.w600)
                                    .copyWith(color: k.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    SheetLink(
                      label: t('전체 영상 보기'),
                      url:
                          'https://www.youtube.com/watch?v=${c.id}&t=${c.start ?? 0}s',
                      newTabLabel: t('새 창'),
                      style: OreumType.caption.weight(FontWeight.w400),
                    ),
                  ],
                ),
              if (widget.clips.length > 1)
                SizedBox(
                  height: 60,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: widget.clips.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, j) => Pressable(
                      onTap: () => setState(() {
                        _i = j;
                        _play = true;
                        _start();
                      }),
                      toggled: j == _i,
                      semanticLabel: widget.clips[j].title,
                      borderRadius: BorderRadius.circular(8),
                      builder: (_, _) => Container(
                        width: 80,
                        height: 48,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: j == _i
                                ? k.primaryBright
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: Image.network(
                          webHtmlElementStrategy:
                              WebHtmlElementStrategy.fallback,
                          clipThumb(widget.clips[j].id),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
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

/// 장소 시트 안의 드라마 정보.
class DramaSection extends StatelessWidget {
  const DramaSection({
    super.key,
    required this.placeId,
    required this.d,
    this.theme,
    this.media,
  });
  final String placeId;
  final CourseDrama d;
  final JsonMap? theme;
  final PlaceMedia? media;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final locale = context.appLocale;
    return ClipsLoader(
      placeId: placeId,
      drama: d,
      builder: (context, clips, loading) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: k.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: k.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (clips.isNotEmpty) ClipPlayer(clips: clips, media: media),
            if (loading)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: ColoredBox(
                  color: k.fill,
                  child: Center(
                    child: Text(
                      t('장면 영상을 찾는 중…'),
                      style: OreumType.caption.copyWith(color: k.fgSubtle),
                    ),
                  ),
                ),
              ),
            if (clips.isEmpty && !loading && d.img != null)
              SizedBox(
                height: 160,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: k.fill,
                      child: Center(
                        child: OreumIcon(
                          'camera',
                          size: 32,
                          color: k.fgDisabled,
                          strokeWidth: 1.6,
                        ),
                      ),
                    ),
                    Image.network(
                      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                      d.img!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                    if (d.imgCredit != null)
                      Positioned(
                        right: 8,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .55),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            d.imgCredit!,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Kicker(
                    d.work != null
                        ? '${workTitle(theme, d.work, locale)}${d.scene != null ? ' · ${t('장면 {n}', {'n': d.scene!.replaceAll(RegExp(r'\D'), '')})}' : ''}'
                        : t('제주 드라마 배경 테마 추천 장소'),
                  ),
                  if (d.sceneTitle != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      '“${t(d.sceneTitle!)}”',
                      style: OreumType.body
                          .weight(FontWeight.w700)
                          .copyWith(color: k.fg),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    dramaDesc(d, locale, t.call),
                    style: OreumType.label.copyWith(color: k.fgMuted),
                  ),
                  if (d.query != null)
                    SheetLink(
                      label: t(
                        clips.isNotEmpty ? '유튜브에서 다른 영상 더 보기' : '유튜브에서 장면 찾아보기',
                      ),
                      url: sceneSearchUrl(d.query!),
                      newTabLabel: t('새 창'),
                      minHeight: 44,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
