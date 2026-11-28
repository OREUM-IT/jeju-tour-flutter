/// 한국관광공사 TourAPI · 오디(Odii) — GET /api/course/tour/status (once per
/// session) and /api/course/tour/:id?lang= (per place|locale), drawn as the
/// overview (TourOverview) and 「더 알아보기」 (TourMore: 세부 이용안내 ·
/// 오디오 해설 with 읽어 주기). Hub places (hub-*) are never asked (404).
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../i18n/i18n.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/pressable.dart';
import 'media.dart';

class TourImage {
  const TourImage(this.url, this.thumb, this.name, this.license);
  final String url, thumb;
  final String? name, license;
}

class TourInfoRow {
  const TourInfoRow(this.key, this.label, this.value, this.note);
  final String key, label, value;
  final String? note;
}

class TourAudio {
  const TourAudio(this.title, this.url, this.script, this.playTime, this.lang);
  final String title;

  /// '' = script only (read by the device voice).
  final String url;
  final String? script;
  final int? playTime;
  final String lang;
}

/// PlaceTour.
class PlaceTour {
  const PlaceTour(this.raw, this.images, this.info, this.audio);
  final JsonMap raw;
  final List<TourImage> images;
  final List<TourInfoRow> info;
  final List<TourAudio> audio;

  bool get configured => asBool(raw['configured']);
  bool get matched => asBool(raw['matched']);
  String get lang => asString(raw['lang'], 'ko');
  String? get contentId => asStringOrNull(raw['contentId']);
  String? get title => asStringOrNull(raw['title']);
  String? get overview => asText(raw['overview']);
  String? get homepage => asText(raw['homepage']);
  String? get error => asText(raw['error']);

  factory PlaceTour.fromJson(Object? json) {
    final m = asMap(json);
    return PlaceTour(
      m,
      [
        for (final i in asMaps(m['images']))
          if (asText(i['url']) != null)
            TourImage(
              asString(i['url']),
              asString(i['thumb'], asString(i['url'])),
              asStringOrNull(i['name']),
              asStringOrNull(i['license']),
            ),
      ],
      [
        for (final r in asMaps(m['info']))
          TourInfoRow(
            asString(r['key']),
            asString(r['label']),
            asString(r['value']),
            asText(r['note']),
          ),
      ],
      [
        for (final a in asMaps(m['audio']))
          TourAudio(
            asString(a['title']),
            asString(a['url']),
            asText(a['script']),
            asIntOrNull(a['playTime']),
            asString(a['lang'], 'ko'),
          ),
      ],
    );
  }

  /// tourRow.
  TourInfoRow? row(String key) {
    for (final r in info) {
      if (r.key == key) return r;
    }
    return null;
  }
}

/// TOUR_TOP_KEYS — rows shown higher up, left out of 세부 이용안내.
const tourTopKeys = [
  'usetime',
  'opentime',
  'restdate',
  'usefee',
  'parking',
  'parkingfee',
  'chkcreditcard',
  'reservation',
  'reservationurl',
  'spendtime',
];

/// The session caches (status once; matched results per place|locale).
class TourRepository {
  TourRepository(this._api);
  final ApiClient _api;
  Future<bool>? _configured;
  final _cache = <String, PlaceTour>{};

  /// Shared instance per API client.
  static final _byApi = Expando<TourRepository>();
  static TourRepository of(ApiClient api) => _byApi[api] ??= TourRepository(api);

  Future<bool> configured() => _configured ??= _api
      .get('/course/tour/status')
      .then((s) => asBool(asMap(s)['configured']))
      .catchError((Object _) {
        _configured = null;
        return false;
      });

  PlaceTour? peek(String placeId, String locale) => _cache['$placeId|$locale'];

  /// null when the server has no key or the id is a Hub place.
  Future<PlaceTour?> load(String placeId, String locale) async {
    if (placeId.isEmpty || placeId.startsWith('hub-')) return null;
    final key = '$placeId|$locale';
    final c = _cache[key];
    if (c != null) return c;
    if (!await configured()) return null;
    try {
      final x = PlaceTour.fromJson(
        await _api.get(
          '/course/tour/${Uri.encodeComponent(placeId)}',
          query: {'lang': locale},
        ),
      );
      if (x.error == null) _cache[key] = x;
      return x;
    } catch (e) {
      return PlaceTour({
        'configured': true,
        'matched': false,
        'lang': 'ko',
        'error': '$e',
      }, const [], const [], const []);
    }
  }
}

String _mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

/// LOCALE_TAG of a TourLang.
String localeTag(String lang) {
  for (final l in AppLocale.values) {
    if (l.code == lang) return l.tag;
  }
  return 'ko-KR';
}

Widget _moreButton(BuildContext context, bool more, VoidCallback onTap) {
  final k = context.tokens;
  return Pressable(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    builder: (_, s) {
      final c = s.hovered ? k.primaryStrong : k.textPrimary;
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.t(more ? '접기' : '더 보기'),
              style: OreumType.caption
                  .weight(FontWeight.w600)
                  .copyWith(color: c),
            ),
            const SizedBox(width: 2),
            OreumIcon(more ? 'chevron-up' : 'chevron-down', size: 16, color: c),
          ],
        ),
      );
    },
  );
}

String? _otherTextNote(BuildContext context, PlaceTour d) {
  final locale = context.appLocale;
  final other = locale != AppLocale.ko && d.lang != locale.code ? d.lang : null;
  if (other == null) return null;
  return context.t(
    other == 'en'
        ? '이 언어 자료가 없어 영어 자료를 보여 드려요'
        : '이 언어 자료가 없어 한국어 원문을 보여 드려요',
  );
}

/// 소개글 — three lines, 「더 보기」 opens.
class TourOverview extends StatefulWidget {
  const TourOverview({super.key, required this.d});
  final PlaceTour d;
  @override
  State<TourOverview> createState() => _TourOverviewState();
}

class _TourOverviewState extends State<TourOverview> {
  bool _more = false;

  @override
  void didUpdateWidget(TourOverview old) {
    super.didUpdateWidget(old);
    if (old.d.contentId != widget.d.contentId) _more = false;
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final o = widget.d.overview;
    if (o == null) return const SizedBox.shrink();
    final note = _otherTextNote(context, widget.d);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.translator.krw(o),
          maxLines: _more ? null : 3,
          overflow: _more ? null : TextOverflow.ellipsis,
          style: OreumType.body.copyWith(color: k.fgMuted, height: 1.625),
        ),
        const SizedBox(height: 4),
        _moreButton(context, _more, () => setState(() => _more = !_more)),
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(note, style: OreumType.micro.copyWith(color: k.fgSubtle)),
        ],
      ],
    );
  }
}

/// 더 알아보기 — 세부 이용안내 (folded) · 오디오 해설.
class TourMore extends StatefulWidget {
  const TourMore({
    super.key,
    required this.d,
    required this.media,
    this.overview = false,
  });
  final PlaceTour d;
  final PlaceMedia media;
  final bool overview;
  @override
  State<TourMore> createState() => _TourMoreState();
}

class _TourMoreState extends State<TourMore> {
  bool _open = false;
  final _speakable = <String, bool>{};

  @override
  void initState() {
    super.initState();
    widget.media.addListener(_changed);
    _checkSpeech();
  }

  @override
  void didUpdateWidget(TourMore old) {
    super.didUpdateWidget(old);
    if (old.media != widget.media) {
      old.media.removeListener(_changed);
      widget.media.addListener(_changed);
    }
    if (old.d.contentId != widget.d.contentId) {
      _open = false;
      unawaited(widget.media.stopSpeech());
      _checkSpeech();
    }
  }

  @override
  void dispose() {
    widget.media.removeListener(_changed);
    // 시트를 닫거나 다른 장소로 바꾸면 읽기를 멈춘다.
    unawaited(widget.media.stopSpeech());
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _checkSpeech() {
    for (final a in widget.d.audio) {
      if (a.url.isNotEmpty || a.script == null) continue;
      final tag = localeTag(a.lang);
      if (_speakable.containsKey(tag)) continue;
      _speakable[tag] = false;
      widget.media.speech.available(tag).then((ok) {
        if (mounted) setState(() => _speakable[tag] = ok);
      });
    }
  }

  bool _canSpeak(TourAudio a) => _speakable[localeTag(a.lang)] ?? false;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final d = widget.d;
    final locale = context.appLocale;
    final rest = d.info.where((r) => !tourTopKeys.contains(r.key)).toList();
    final showOverview = widget.overview && d.overview != null;
    if (!showOverview && rest.isEmpty && d.audio.isEmpty) {
      return const SizedBox.shrink();
    }
    String? audioOther;
    if (locale != AppLocale.ko) {
      for (final a in d.audio) {
        if (a.lang != locale.code) {
          audioOther = a.lang;
          break;
        }
      }
    }
    final ttsOnly = d.audio.any(
      (a) => a.url.isEmpty && a.script != null && _canSpeak(a),
    );
    final micro = OreumType.micro.copyWith(color: k.fgSubtle);
    return Semantics(
      container: true,
      label: context.t('한국관광공사 관광정보'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showOverview) ...[
            TourOverview(d: d),
            const SizedBox(height: 16),
          ],
          if (rest.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: k.fill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Pressable(
                    onTap: () => setState(() => _open = !_open),
                    toggled: _open,
                    builder: (_, _) => ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.t('세부 이용안내'),
                              style: OreumType.caption
                                  .weight(FontWeight.w600)
                                  .copyWith(color: k.fg),
                            ),
                          ),
                          OreumIcon(
                            _open ? 'chevron-up' : 'chevron-down',
                            size: 16,
                            color: k.fgSubtle,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_open)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        children: [
                          for (final r in rest)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 96,
                                    child: Text(
                                      context.t(r.label),
                                      style: OreumType.caption.copyWith(
                                        color: k.fgSubtle,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          context.translator.krw(r.value),
                                          style: OreumType.caption.copyWith(
                                            color: k.fg,
                                          ),
                                        ),
                                        if (r.note != null)
                                          Text(
                                            context.t(r.note!),
                                            style: micro,
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (d.audio.isNotEmpty) ...[
            Wrap(
              spacing: 12,
              runSpacing: 2,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                Text(
                  context.t('오디오 해설'),
                  style: OreumType.label
                      .weight(FontWeight.w700)
                      .copyWith(color: k.fg),
                ),
                Text(context.t('한국관광공사 오디(Odii)'), style: micro),
              ],
            ),
            if (audioOther != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  context.t(
                    audioOther == 'en'
                        ? '이 언어 해설이 없어 영어 해설을 들려 드려요'
                        : audioOther == 'zh'
                        ? '이 언어 해설이 없어 중국어(간체) 해설을 들려 드려요'
                        : '이 언어 해설이 없어 한국어 해설을 들려 드려요',
                  ),
                  style: micro,
                ),
              ),
            if (ttsOnly)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  context.t('음성 파일이 없는 해설은 기기 음성으로 읽어 드려요'),
                  style: micro,
                ),
              ),
            const SizedBox(height: 8),
            for (var i = 0; i < d.audio.length; i++) ...[
              if (i > 0) Divider(height: 1, color: k.line),
              _AudioItem(
                index: i,
                a: d.audio[i],
                media: widget.media,
                canSpeak: _canSpeak(d.audio[i]),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _AudioItem extends StatefulWidget {
  const _AudioItem({
    required this.index,
    required this.a,
    required this.media,
    required this.canSpeak,
  });
  final int index;
  final TourAudio a;
  final PlaceMedia media;
  final bool canSpeak;
  @override
  State<_AudioItem> createState() => _AudioItemState();
}

class _AudioItemState extends State<_AudioItem> {
  bool _script = false;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final a = widget.a;
    final reading = widget.media.reading == widget.index;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  a.title,
                  style: OreumType.label
                      .weight(FontWeight.w600)
                      .copyWith(color: k.fg),
                ),
              ),
              if (a.playTime != null && a.playTime! > 0)
                Text(
                  _mmss(a.playTime!),
                  style: OreumType.micro.copyWith(
                    color: k.fgSubtle,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          if (a.url.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _Mp3Player(
                index: widget.index,
                url: a.url,
                media: widget.media,
                fallback: a.playTime,
              ),
            )
          else if (a.script != null && widget.canSpeak)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Pressable(
                  onTap: () => widget.media.toggleRead(
                    widget.index,
                    a.script!,
                    localeTag(a.lang),
                  ),
                  toggled: reading,
                  borderRadius: BorderRadius.circular(12),
                  builder: (_, _) => Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: reading ? k.primary : k.primaryWeak,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OreumIcon(
                          reading ? 'pause' : 'play',
                          size: 16,
                          color: reading ? Colors.white : k.primaryStrong,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          context.t(reading ? '멈추기' : '읽어 주기'),
                          style: OreumType.caption
                              .weight(FontWeight.w600)
                              .copyWith(
                                color: reading
                                    ? Colors.white
                                    : k.primaryStrong,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (a.script != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Pressable(
                onTap: () => setState(() => _script = !_script),
                toggled: _script,
                borderRadius: BorderRadius.circular(6),
                builder: (_, _) => ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 36),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.t('대본 보기'),
                        style: OreumType.caption
                            .weight(FontWeight.w600)
                            .copyWith(color: k.textPrimary),
                      ),
                      OreumIcon(
                        _script ? 'chevron-up' : 'chevron-down',
                        size: 16,
                        color: k.textPrimary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_script)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  a.script!,
                  style: OreumType.caption.copyWith(color: k.fgMuted),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// The `<audio controls>` replacement: play/pause, position bar, time.
class _Mp3Player extends StatefulWidget {
  const _Mp3Player({
    required this.index,
    required this.url,
    required this.media,
    this.fallback,
  });
  final int index;
  final String url;
  final PlaceMedia media;
  final int? fallback;
  @override
  State<_Mp3Player> createState() => _Mp3PlayerState();
}

class _Mp3PlayerState extends State<_Mp3Player> {
  final _subs = <StreamSubscription<Object?>>[];
  bool _playing = false;
  Duration _pos = Duration.zero;
  Duration? _dur;

  void _bind() {
    if (_subs.isNotEmpty) return;
    final p = widget.media.player(widget.index);
    _subs
      ..add(p.playingStream.listen((v) => setState(() => _playing = v)))
      ..add(p.positionStream.listen((v) => setState(() => _pos = v)))
      ..add(p.durationStream.listen((v) => setState(() => _dur = v)));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  Future<void> _toggle() async {
    _bind();
    if (_playing) {
      await widget.media.pauseAudio(widget.index);
    } else {
      await widget.media.playAudio(widget.index, widget.url);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final total = _dur ?? Duration(seconds: widget.fallback ?? 0);
    final frac = total.inMilliseconds <= 0
        ? 0.0
        : (_pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    final label = context.t(_playing ? '멈추기' : '재생');
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Pressable(
            onTap: _toggle,
            semanticLabel: label,
            toggled: _playing,
            borderRadius: BorderRadius.circular(18),
            builder: (_, _) => SizedBox(
              width: 36,
              height: 36,
              child: Center(
                child: OreumIcon(
                  _playing ? 'pause' : 'play',
                  size: 18,
                  color: k.fg,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '${_mmss(_pos.inSeconds)} / ${_mmss(total.inSeconds)}',
            style: OreumType.micro.copyWith(
              color: k.fgMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Expanded(
            child: Slider(
              value: frac,
              onChanged: total.inMilliseconds <= 0 || !_subs.isNotEmpty
                  ? null
                  : (v) => widget.media
                        .player(widget.index)
                        .seek(total * v),
            ),
          ),
        ],
      ),
    );
  }
}
