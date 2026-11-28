/// 🧪 데이터 출처 (client/features/misc/DataPage.tsx). The long static lists
/// (sources, data files, public CSVs, environment variables, photo credits)
/// are bundled (assets/data/data-sources.json, public-service-inventory.json);
/// the live parts come from GET /api/meta (storage / OpenWeather status, the
/// 현장 적용 gaps, trails, olle, 하영올레 and the Hallasan time rules).
/// Environment variables are operator documentation: they open on the web.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/intents.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/json.dart';
import '../../models/meta.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/page_scroll.dart';
import '../../ui/pressable.dart';
import '../../ui/selection.dart';
import '../account/form_kit.dart';

/// Only strings with Hangul go through t() — English proper names and
/// licence texts stay as they are (tk()).
String tk(Translate t, String s) => RegExp('[가-힣]').hasMatch(s) ? t(s) : s;

/// courseLabel — '01코스' / '하영올레 1코스' through the template keys.
String courseLabel(Translate t, String s) {
  final m = RegExp(r'^(하영올레 )?([\dA-Z-]+)코스$').firstMatch(s);
  if (m == null) return tk(t, s);
  return t(m.group(1) != null ? '하영올레 {n}코스' : '{n}코스', {'n': m.group(2)});
}

/// duration — '4-5시간' / '약 1시간 30분' through the template keys.
String olleDuration(Translate t, String s) {
  var m = RegExp(r'^(\d+)-(\d+)시간$').firstMatch(s);
  if (m != null) return t('{a}-{b}시간', {'a': m.group(1), 'b': m.group(2)});
  m = RegExp(r'^약 (\d+)시간(?: (\d+)분)?$').firstMatch(s);
  if (m != null) {
    return m.group(2) != null
        ? t('약 {h}시간 {m}분', {'h': m.group(1), 'm': m.group(2)})
        : t('약 {h}시간', {'h': m.group(1)});
  }
  return tk(t, s);
}

String _hm(int m) => '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';

const _howLabel = {
  'live': '실행 중 호출',
  'file': '파일로 받아 둠',
  'both': '파일 + 실행 중 호출',
};
const _statusLabel = {'done': '반영', 'partial': '일부 반영', 'key': '키·제휴 필요'};
const _statusTone = {
  'done': BadgeTone.green,
  'partial': BadgeTone.amber,
  'key': BadgeTone.red,
};

/// The bundled lists (data-sources.json, extracted from DataPage.tsx).
class DataCatalogue {
  const DataCatalogue(this.raw, this.inventory);
  final JsonMap raw;
  final List<JsonMap> inventory;
  List<JsonMap> get sourceGroups => asMaps(raw['sourceGroups']);
  List<JsonMap> get files => asMaps(raw['files']);
  List<JsonMap> get rawFiles => asMaps(raw['rawFiles']);
  List<JsonMap> get envGroups => asMaps(raw['envGroups']);
  JsonMap get cc => asMap(raw['cc']);
  List<JsonMap> get photos => asMaps(raw['photos']);
  String get cop30 => asString(raw['cop30']);
  String get cop30Liability => asString(raw['cop30Liability']);
  String get cop90 => asString(raw['cop90']);
  String get googleMt => asString(raw['googleMt']);
  int get sourceCount =>
      sourceGroups.fold(0, (n, g) => n + asList(g['items']).length);
  int get envCount =>
      envGroups.fold(0, (n, g) => n + asList(g['items']).length);
}

final dataCatalogueProvider = FutureProvider<DataCatalogue>((ref) async {
  final raw = jsonDecode(
    await rootBundle.loadString('assets/data/data-sources.json'),
  );
  final inv = jsonDecode(
    await rootBundle.loadString('assets/data/public-service-inventory.json'),
  );
  return DataCatalogue(asMap(raw), asMaps(inv));
});

/// The live status line of a source (/api/meta storage · weather).
String? liveStatus(JsonMap source, Meta meta, Translate t) {
  final live = asString(source['live']);
  if (live == 'storage') {
    return t(
      asString(meta.storage?['mode']) == 'supabase'
          ? '서버 저장소 연결됨'
          : '서버 저장소 연결 확인 필요',
    );
  }
  if (live == 'openWeather') {
    final ow = asMapOrNull(meta.weather?['openWeather']);
    if (ow == null) return null;
    if (ow['configured'] != true) return t('이 서버: 꺼짐(키 없음)');
    if (ow['error'] != null) return t('이 서버: 키 있음 · 최근 호출 실패');
    return t('이 서버: 켜짐');
  }
  return null;
}

class DataPage extends ConsumerStatefulWidget {
  const DataPage({super.key});

  @override
  ConsumerState<DataPage> createState() => _DataPageState();
}

class _DataPageState extends ConsumerState<DataPage> {
  // Started after this build: the fetch notifies the shell's meta banner.
  late Future<Meta> _meta = Future.microtask(
    () => ref.read(metaRepositoryProvider).get(),
  );
  final _keys = {
    for (final id in [
      'data-sources',
      'data-files',
      'data-env',
      'data-gaps',
      'data-halla-olle',
      'data-credits',
    ])
      id: GlobalKey(),
  };

  void _jump(String id) {
    final c = _keys[id]?.currentContext;
    if (c == null) return;
    final reduce = MediaQuery.of(context).disableAnimations;
    Scrollable.ensureVisible(
      c,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 300),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.translator.fn;
    final k = context.tokens;
    final intents = ref.read(appIntentsProvider);
    final catalogue = ref.watch(dataCatalogueProvider);
    return FutureBuilder<Meta>(
      future: _meta,
      builder: (context, snap) {
        if (snap.hasError) {
          return PageScroll(
            children: [
              InlineNotice(t('서버 메타데이터를 불러오지 못했습니다')),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: OreumButton(
                  variant: ButtonVariant.outline,
                  onPressed: () => setState(
                    () => _meta = ref
                        .read(metaRepositoryProvider)
                        .get(force: true),
                  ),
                  child: Text(t('다시 시도')),
                ),
              ),
            ],
          );
        }
        final meta = snap.data;
        final cat = catalogue.value;
        if (meta == null || cat == null) {
          return PageScroll(
            children: [
              StatusLine(
                t('불러오는 중…'),
                center: true,
                padding: const EdgeInsets.symmetric(vertical: 64),
                style: OreumType.label.copyWith(color: k.fgSubtle),
              ),
            ],
          );
        }
        final gaps = meta.dataGaps;
        final gapsDone = gaps.where((g) => g['status'] == 'done').length;
        final lg = context.screen.lg;
        final files = KeyedSubtree(
          key: _keys['data-files'],
          child: _FilesSection(catalogue: cat),
        );
        final env = KeyedSubtree(
          key: _keys['data-env'],
          child: _EnvSection(catalogue: cat),
        );
        final children = <Widget>[
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                kicker: 'DATA',
                title: t('데이터 출처'),
                desc: t('오름잇이 쓰는 데이터의 출처, 이용 조건, 갱신 방법과 아직 부족한 데이터입니다.'),
                actions: [
                  OreumButton(
                    variant: ButtonVariant.outline,
                    size: context.screen.sm ? ButtonSize.sm : ButtonSize.md,
                    icon: 'arrow-left',
                    onPressed: intents.goHome,
                    child: Text(t('홈으로 돌아가기')),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Semantics(
                container: true,
                label: t('이 페이지에서'),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final l in [
                      ('data-sources', t('출처'), '${cat.sourceCount}'),
                      ('data-files', t('데이터 파일'), '${cat.files.length}'),
                      ('data-env', t('환경변수'), '${cat.envCount}'),
                      (
                        'data-gaps',
                        t('현장 적용'),
                        t('반영 {a}/{b}', {'a': gapsDone, 'b': gaps.length}),
                      ),
                      ('data-halla-olle', t('한라산·올레 기준'), ''),
                      ('data-credits', t('출처 표기'), ''),
                    ])
                      _JumpLink(
                        label: l.$2,
                        count: l.$3,
                        onTap: () => _jump(l.$1),
                      ),
                  ],
                ),
              ),
            ],
          ),
          KeyedSubtree(
            key: _keys['data-sources'],
            child: Section(
              title: t('어디서 가져오나요'),
              meta: t('{n}개', {'n': cat.sourceCount}),
              desc: t('묶음을 누르면 출처별 쓰임, 이용 조건, 가져오는 방식과 키가 펼쳐져요.'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final g in cat.sourceGroups) ...[
                    _Fold(
                      title: t(asString(g['title'])),
                      count: asList(g['items']).length,
                      preview: asMaps(
                        g['items'],
                      ).map((s) => tk(t, asString(s['name']))).join(' · '),
                      child: _SourceGrid(items: asMaps(g['items']), meta: meta),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
          if (lg)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: files),
                const SizedBox(width: 32),
                Expanded(child: env),
              ],
            )
          else ...[
            files,
            env,
          ],
          KeyedSubtree(
            key: _keys['data-gaps'],
            child: Section(
              title: t('현장 적용을 위해 필요한 데이터'),
              meta: t('{n}개', {'n': gaps.length}),
              desc: t('현재 프로토타입이 근사·대체하고 있는 부분과, 상용 상품으로 가기 위해 확보해야 할 데이터입니다.'),
              child: _GapList(gaps: gaps),
            ),
          ),
          KeyedSubtree(
            key: _keys['data-halla-olle'],
            child: _HallaOlle(meta: meta),
          ),
          KeyedSubtree(
            key: _keys['data-credits'],
            child: Container(
              padding: const EdgeInsets.only(top: 32),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: k.line)),
              ),
              child: Section(
                title: t('출처 표기'),
                desc: t('이용 조건이 정한 출처 문구예요. 라이선스가 영어로 정한 문구는 번역하지 않고 그대로 둡니다.'),
                child: _Credits(catalogue: cat),
              ),
            ),
          ),
        ];
        final gap = lg ? 48.0 : 40.0;
        return PageScroll(
          padding: EdgeInsets.only(
            top: context.screen.md ? 32 : 24,
            bottom: 64,
          ),
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) SizedBox(height: gap),
              children[i],
            ],
          ],
        );
      },
    );
  }
}

class _JumpLink extends StatelessWidget {
  const _JumpLink({
    required this.label,
    required this.count,
    required this.onTap,
  });
  final String label, count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      focusInset: true,
      builder: (_, s) => Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: s.hovered ? k.fillWeak : null,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: k.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: OreumType.label
                    .weight(FontWeight.w500)
                    .copyWith(color: s.hovered ? k.fg : k.fgMuted),
              ),
            ),
            if (count.isNotEmpty) ...[
              const SizedBox(width: 6),
              Text(count, style: OreumType.label.copyWith(color: k.fgMuted)),
            ],
            const SizedBox(width: 6),
            Transform.rotate(
              angle: 1.5708,
              child: OreumIcon(
                'arrow-right',
                size: 14,
                strokeWidth: 2.2,
                color: k.fgSubtle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 접는 묶음 — title, count and (closed) a one-line preview.
class _Fold extends StatefulWidget {
  const _Fold({
    required this.title,
    required this.count,
    required this.child,
    this.preview,
  });
  final String title;
  final int count;
  final String? preview;
  final Widget child;

  @override
  State<_Fold> createState() => _FoldState();
}

class _FoldState extends State<_Fold> {
  bool _open = false;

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
        children: [
          Pressable(
            onTap: () => setState(() => _open = !_open),
            focusInset: true,
            selected: _open,
            builder: (_, s) => Container(
              constraints: const BoxConstraints(minHeight: 48),
              color: s.hovered ? k.fillWeak : null,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          children: [
                            Text(
                              widget.title,
                              style: OreumType.label
                                  .weight(FontWeight.w600)
                                  .copyWith(color: k.fg),
                            ),
                            Text(
                              context.t('{n}개', {'n': widget.count}),
                              style: UiText.meta(k),
                            ),
                          ],
                        ),
                        if (widget.preview != null && !_open)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              widget.preview!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: OreumType.caption.copyWith(
                                color: k.fgSubtle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  AnimatedRotation(
                    turns: _open ? .5 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: OreumIcon(
                      'chevron-down',
                      size: 20,
                      color: k.fgSubtle,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: k.line)),
              ),
              child: widget.child,
            ),
        ],
      ),
    );
  }
}

class _SourceGrid extends StatelessWidget {
  const _SourceGrid({required this.items, required this.meta});
  final List<JsonMap> items;
  final Meta meta;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    Widget item(JsonMap s) {
      final how = asString(s['how']);
      final key = asStringOrNull(s['key']) ?? (how == 'file' ? null : '키 없음');
      final live = liveStatus(s, meta, t);
      final parts = <InlineSpan>[
        TextSpan(text: t(_howLabel[how] ?? how)),
        if (key != null)
          TextSpan(
            text: tk(t, key),
            style: RegExp(r'[_.]').hasMatch(key)
                ? const TextStyle(fontFamily: 'monospace')
                : null,
          ),
        if (asStringOrNull(s['note']) != null)
          TextSpan(text: t(asString(s['note']))),
        if (asStringOrNull(s['ref']) != null)
          TextSpan(text: tk(t, asString(s['ref']))),
        if (live != null)
          TextSpan(
            text: live,
            style: OreumType.micro
                .weight(FontWeight.w500)
                .copyWith(color: k.fgMuted),
          ),
      ];
      final joined = <InlineSpan>[];
      for (var i = 0; i < parts.length; i++) {
        if (i > 0) joined.add(const TextSpan(text: ' · '));
        joined.add(parts[i]);
      }
      return Container(
        color: k.surface,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  tk(t, asString(s['name'])),
                  style: OreumType.label
                      .weight(FontWeight.w600)
                      .copyWith(color: k.fg),
                ),
                if (asStringOrNull(s['license']) != null)
                  OreumTag(tk(t, asString(s['license']))),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              t(asString(s['use'])),
              style: OreumType.caption.copyWith(color: k.fgMuted),
            ),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(children: joined),
              style: OreumType.micro.copyWith(color: k.fgSubtle),
            ),
          ],
        ),
      );
    }

    final two = context.screen.sm;
    final rows = <Widget>[];
    if (!two) {
      for (var i = 0; i < items.length; i++) {
        if (i > 0) rows.add(Divider(height: 1, color: k.line));
        rows.add(item(items[i]));
      }
    } else {
      for (var i = 0; i < items.length; i += 2) {
        if (i > 0) rows.add(Divider(height: 1, color: k.line));
        final last = i + 1 >= items.length;
        rows.add(
          last
              ? item(items[i])
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: item(items[i])),
                      VerticalDivider(width: 1, color: k.line),
                      Expanded(child: item(items[i + 1])),
                    ],
                  ),
                ),
        );
      }
    }
    return ColoredBox(
      color: k.line,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      ),
    );
  }
}

class _FilesSection extends StatelessWidget {
  const _FilesSection({required this.catalogue});
  final DataCatalogue catalogue;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final c = catalogue;
    TextStyle mono(TextStyle s) => s.copyWith(fontFamily: 'monospace');
    Widget divided(List<Widget> rows) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, color: k.line),
          rows[i],
        ],
      ],
    );
    return Section(
      title: t('데이터 파일'),
      meta: t('{n}개', {'n': c.files.length}),
      desc: t(
        '경로는 prototype/ 기준이에요. 앱이 읽는 파일만 배포본에 싣고(data/ 밖 파일은 서버·화면 코드에 묶음), 갱신은 적힌 스크립트로 다시 만들어요.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Fold(
            title: t('앱이 읽는 파일'),
            count: c.files.length,
            preview: c.files
                .map((f) => asString(f['file']).split('/').last)
                .join(' · '),
            child: divided([
              for (final f in c.files)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        asString(f['file']),
                        style: mono(
                          OreumType.caption
                              .weight(FontWeight.w600)
                              .copyWith(color: k.fg),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t(asString(f['what'])),
                        style: OreumType.label.copyWith(color: k.fgMuted),
                      ),
                      const SizedBox(height: 4),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${t('출처')} ',
                              style: TextStyle(
                                color: k.fgMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            TextSpan(text: tk(t, asString(f['source']))),
                            const TextSpan(text: '   '),
                            TextSpan(
                              text: '${t('갱신')} ',
                              style: TextStyle(
                                color: k.fgMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            TextSpan(text: tk(t, asString(f['update']))),
                          ],
                        ),
                        style: OreumType.caption.copyWith(color: k.fgSubtle),
                      ),
                    ],
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          _Fold(
            title: t('서비스에 연결한 공공 CSV'),
            count: c.inventory.length,
            preview: t('장소 상세·주변 시설·행사 검색·과거 통계'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(
                    t(
                      '원본 CSV는 빌드에서 정리하고 필요한 정보만 서버에서 제공합니다. 과거 기록은 실시간 정보로 사용하지 않습니다.',
                    ),
                    style: OreumType.caption.copyWith(color: k.fgSubtle),
                  ),
                ),
                divided([
                  for (final f in c.inventory)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            asString(f['file']),
                            style: mono(
                              OreumType.micro
                                  .weight(FontWeight.w600)
                                  .copyWith(color: k.fg),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${t(asString(f['usage']))} · ${asInt(f['records']) > 0 ? t('{a}행 → {b}건', {'a': groupThousands(asInt(f['rows'])), 'b': groupThousands(asInt(f['records']))}) : t('{a}행', {'a': groupThousands(asInt(f['rows']))})}',
                            style: OreumType.caption.copyWith(color: k.fgMuted),
                          ),
                        ],
                      ),
                    ),
                ]),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Fold(
            title: t('빌드에만 쓰는 원본'),
            count: c.rawFiles.length,
            preview: t('배포본에 싣지 않는 원본 CSV·원자료'),
            child: divided([
              for (final f in c.rawFiles)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        asString(f['file']),
                        style: mono(
                          OreumType.micro
                              .weight(FontWeight.w600)
                              .copyWith(color: k.fg),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t(asString(f['what'])),
                        style: OreumType.caption.copyWith(color: k.fgMuted),
                      ),
                    ],
                  ),
                ),
            ]),
          ),
        ],
      ),
    );
  }
}

/// 환경변수 — operator documentation (plan.json webLinkOnly): the count and
/// group names here, the list on the web data page.
class _EnvSection extends StatelessWidget {
  const _EnvSection({required this.catalogue});
  final DataCatalogue catalogue;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    return Section(
      title: t('환경변수'),
      meta: t('{n}개', {'n': catalogue.envCount}),
      desc: t(
        '키가 필요한 서비스는 .env 또는 Vercel 환경변수에 넣어요. 선택 항목은 비어 있어도 나머지 기능은 동작해요.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListCard(
            children: [
              for (final g in catalogue.envGroups)
                ListRow(
                  children: [
                    Expanded(
                      child: Text(
                        t(asString(g['title'])),
                        style: OreumType.label
                            .weight(FontWeight.w600)
                            .copyWith(color: k.fg),
                      ),
                    ),
                    Text(
                      t('{n}개', {'n': asList(g['items']).length}),
                      style: UiText.meta(k),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: OreumButton(
              variant: ButtonVariant.outline,
              trailingIcon: 'external-link',
              onPressed: () => launchUrl(
                Uri.parse('https://www.oreumit.com/'),
                mode: LaunchMode.externalApplication,
              ),
              child: const Text('www.oreumit.com'),
            ),
          ),
        ],
      ),
    );
  }
}

class _GapList extends StatefulWidget {
  const _GapList({required this.gaps});
  final List<JsonMap> gaps;

  @override
  State<_GapList> createState() => _GapListState();
}

class _GapListState extends State<_GapList> {
  String _status = 'all';
  final _open = <String>{};

  String _key(JsonMap g) => '${g['area']}|${g['item']}';

  @override
  Widget build(BuildContext context) {
    final t = context.translator.fn;
    final gaps = widget.gaps;
    final shown = _status == 'all'
        ? gaps
        : gaps.where((g) => g['status'] == _status).toList();
    final allOpen =
        shown.isNotEmpty && shown.every((g) => _open.contains(_key(g)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Semantics(
              container: true,
              label: t('상태로 거르기'),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OreumChip(
                    label: t('전체'),
                    count: '${gaps.length}',
                    active: _status == 'all',
                    onPressed: () => setState(() => _status = 'all'),
                  ),
                  for (final s in const ['done', 'partial', 'key'])
                    OreumChip(
                      label: t(_statusLabel[s]!),
                      count: '${gaps.where((g) => g['status'] == s).length}',
                      active: _status == s,
                      onPressed: () => setState(() => _status = s),
                    ),
                ],
              ),
            ),
            OreumTextButton(
              icon: null,
              label: t(allOpen ? '모두 접기' : '모두 펼치기'),
              onPressed: () => setState(() {
                for (final g in shown) {
                  allOpen ? _open.remove(_key(g)) : _open.add(_key(g));
                }
              }),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ListCard(
          children: [
            for (final g in shown)
              _GapRow(
                gap: g,
                open: _open.contains(_key(g)),
                onToggle: () => setState(() {
                  final key = _key(g);
                  _open.contains(key) ? _open.remove(key) : _open.add(key);
                }),
              ),
          ],
        ),
      ],
    );
  }
}

class _GapRow extends StatelessWidget {
  const _GapRow({
    required this.gap,
    required this.open,
    required this.onToggle,
  });
  final JsonMap gap;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final g = gap;
    final status = asStringOrNull(g['status']);
    Widget part(String label, String text, {Color? color, String? icon}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (icon != null) ...[
                    OreumIcon(icon, size: 14, strokeWidth: 2.4, color: color),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    t(label),
                    style: OreumType.micro
                        .weight(FontWeight.w600)
                        .copyWith(color: color ?? k.fgSubtle),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                t(text),
                style: OreumType.caption.copyWith(color: k.fgMuted),
              ),
            ],
          ),
        );
    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (asString(g['done']).isNotEmpty)
          part('반영 내용', asString(g['done']), color: k.success, icon: 'check'),
        if (asString(g['next']).isNotEmpty)
          part(
            '남은 일',
            asString(g['next']),
            color: k.warning,
            icon: 'arrow-right',
          ),
      ],
    );
    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        part('왜 필요한가', asString(g['why'])),
        part('확보 경로', asString(g['source'])),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Pressable(
          onTap: onToggle,
          focusInset: true,
          selected: open,
          builder: (_, s) => Container(
            constraints: const BoxConstraints(minHeight: 48),
            color: s.hovered ? k.fillWeak : null,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OreumBadge(t(asString(g['area']))),
                      if (status != null && _statusLabel[status] != null)
                        OreumBadge(
                          t(_statusLabel[status]!),
                          tone: _statusTone[status]!,
                        ),
                      Text(
                        t(asString(g['item'])),
                        style: OreumType.label
                            .weight(FontWeight.w600)
                            .copyWith(color: k.fg),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedRotation(
                  turns: open ? .5 : 0,
                  duration: const Duration(milliseconds: 150),
                  child: OreumIcon('chevron-down', size: 20, color: k.fgSubtle),
                ),
              ],
            ),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: context.screen.md
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: left),
                      const SizedBox(width: 32),
                      Expanded(child: right),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [left, right],
                  ),
          ),
      ],
    );
  }
}

class _HallaOlle extends StatelessWidget {
  const _HallaOlle({required this.meta});
  final Meta meta;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final locale = context.appLocale;
    final sm = context.screen.sm;
    final note = OreumType.caption.copyWith(color: k.fgSubtle);
    final head = OreumType.micro.copyWith(color: k.fgSubtle);
    final cell = OreumType.caption.copyWith(color: k.fgMuted);
    final bold = cell.weight(FontWeight.w600).copyWith(color: k.fg);
    Widget box(Widget child) => Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: child,
    );
    TableRow headRow(List<String> cells) => TableRow(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: k.line)),
      ),
      children: [
        for (var i = 0; i < cells.length; i++)
          Padding(
            padding: EdgeInsets.fromLTRB(i == 0 ? 16 : 8, 10, 8, 10),
            child: Text(cells[i], style: head),
          ),
      ],
    );
    Widget td(Widget w, {bool first = false}) => Padding(
      padding: EdgeInsets.fromLTRB(first ? 16 : 8, 10, 8, 10),
      child: w,
    );
    final line = BoxDecoration(
      border: Border(top: BorderSide(color: k.line)),
    );
    String olleName(JsonMap o) =>
        locale == AppLocale.ko ? asString(o['name']) : t(asString(o['name']));

    final trails = Section(
      level: 3,
      title: t('한라산 탐방로 (참고자료 분석)'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          box(
            Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.top,
              children: [
                headRow([
                  t('탐방로'),
                  t('거리·편도'),
                  t('평균/최대 경사'),
                  if (sm) t('20°↑ 비율'),
                ]),
                for (final r in meta.trails)
                  TableRow(
                    decoration: line,
                    children: [
                      td(
                        first: true,
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t(asString(r['name'])), style: bold),
                            if (r['summit'] == true)
                              Text(
                                '(${t('정상')})',
                                style: OreumType.micro.copyWith(
                                  color: k.fgSubtle,
                                ),
                              ),
                          ],
                        ),
                      ),
                      td(
                        Text(
                          '${jsString(r['km'])}km · ${minToHM(asInt(r['up_min']), locale)}',
                          style: cell,
                        ),
                      ),
                      td(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${r['mean_deg'] == null ? '-' : jsString(r['mean_deg'])}° / ${r['max_deg'] == null ? '-' : jsString(r['max_deg'])}°',
                              style: cell,
                            ),
                            if (!sm)
                              Text(
                                '${t('20°↑ 비율')} ${r['steep20_pc'] == null ? '-' : jsString(r['steep20_pc'])}%',
                                style: OreumType.micro.copyWith(
                                  color: k.fgSubtle,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (sm)
                        td(
                          Text(
                            '${r['steep20_pc'] == null ? '-' : jsString(r['steep20_pc'])}%',
                            style: cell,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            t(
              '(정상) = 백록담 도달 코스(탐방예약제). 경사는 Copernicus GLO-30 DSM 기반 지형 경사로 실제 보행 경사와 다를 수 있음.',
            ),
            style: note,
          ),
          const SizedBox(height: 4),
          Text(
            t(
              '거리·시간은 일정 계산에 쓰는 참고자료 값이라 한라산 누리집 실시간 탐방정보 안내와 다를 수 있음(2026-11-17 기준 성판악·영실·돈내코가 다름).',
            ),
            style: note,
          ),
        ],
      ),
    );

    final hay = meta.hayoung;
    final olle = Section(
      level: 3,
      title: t('제주올레 코스 (공식 사이트)'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          box(
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: context.screen.xl
                    ? 288
                    : MediaQuery.sizeOf(context).height * .7,
              ),
              child: SingleChildScrollView(
                child: Table(
                  columnWidths: sm
                      ? const {
                          0: IntrinsicColumnWidth(),
                          1: FlexColumnWidth(),
                          2: IntrinsicColumnWidth(),
                          3: IntrinsicColumnWidth(),
                          4: IntrinsicColumnWidth(),
                        }
                      : const {
                          0: FlexColumnWidth(),
                          1: IntrinsicColumnWidth(),
                          2: IntrinsicColumnWidth(),
                          3: IntrinsicColumnWidth(),
                        },
                  children: [
                    headRow([
                      t('코스'),
                      if (sm) t('구간'),
                      t('길이'),
                      t('시간'),
                      t('난이도'),
                    ]),
                    for (final o in meta.olle)
                      TableRow(
                        decoration: line,
                        children: [
                          td(
                            first: true,
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  courseLabel(t, asString(o['label'])),
                                  style: bold,
                                ),
                                if (!sm)
                                  Text(
                                    olleName(o),
                                    style: OreumType.micro.copyWith(
                                      color: k.fgSubtle,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (sm) td(Text(olleName(o), style: cell)),
                          td(
                            Text('${jsString(o['length_km'])}km', style: cell),
                          ),
                          td(
                            Text(
                              olleDuration(t, asString(o['time'])),
                              style: cell,
                            ),
                          ),
                          td(Text(asString(o['level']), style: cell)),
                        ],
                      ),
                    for (final h in hay)
                      () {
                        final where = t('{name} 출발·도착 (서귀포 도심)', {
                          'name': tk(t, asString(h['start_name'])),
                        });
                        return TableRow(
                          decoration: BoxDecoration(
                            color: k.fillWeak,
                            border: Border(top: BorderSide(color: k.line)),
                          ),
                          children: [
                            td(
                              first: true,
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    courseLabel(t, asString(h['label'])),
                                    style: bold,
                                  ),
                                  if (!sm)
                                    Text(
                                      where,
                                      style: OreumType.micro.copyWith(
                                        color: k.fgMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (sm) td(Text(where, style: cell)),
                            td(
                              Text(
                                '${jsString(h['length_km'])}km',
                                style: cell,
                              ),
                            ),
                            td(
                              Text(
                                olleDuration(t, asString(h['time'])),
                                style: cell,
                              ),
                            ),
                            td(Text(asString(h['level']), style: cell)),
                          ],
                        );
                      }(),
                  ],
                ),
              ),
            ),
          ),
          if (hay.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              t(
                '하영올레 1·2·3코스는 서귀포시청 SHP(제주데이터허브, CC0) 선형·길이를 쓰며 소요시간·난이도는 도심 평지 기준 추정값입니다.',
              ),
              style: note,
            ),
          ],
        ],
      ),
    );

    final rules = meta.rules.values.whereType<Map>().map(asMap).toList();
    final rulesSection = Section(
      level: 3,
      title: t('한라산 탐방 시간 통제 (적용 규칙)'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: k.line,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: k.line),
            ),
            child: TwoColumns(
              columns: sm ? 2 : 1,
              gap: 1,
              children: [
                for (final r in rules)
                  Container(
                    color: k.surface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tk(t, asString(r['label'])),
                          style: OreumType.label
                              .weight(FontWeight.w600)
                              .copyWith(color: k.fg),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          t('입산 시작 {a} · 성판악·관음사 입산 마감 {b} · 정상 하산 시작 {c}', {
                            'a':
                                '${(asInt(r['entryOpen']) ~/ 60).toString().padLeft(2, '0')}:00',
                            'b': _hm(asInt(asMap(r['entryClose'])['성판악'])),
                            'c': _hm(asInt(r['summitLeave'])),
                          }),
                          style: cell,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            t(
              '한라산국립공원 공지(2026-09-30)·공고 제2024-2290호·공공데이터포털 15056441(기준일 2025-11-10)의 같은 값. 실제 운영은 한라산국립공원 누리집에서 확인 필요.',
            ),
            style: note,
          ),
        ],
      ),
    );

    return Section(
      title: t('한라산·올레 적용 기준'),
      desc: t('일정 계산에 쓰는 탐방로·올레 코스 값과 한라산 탐방 시간 통제 규칙이에요.'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (context.screen.xl)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: trails),
                const SizedBox(width: 32),
                Expanded(child: olle),
              ],
            )
          else ...[
            trails,
            const SizedBox(height: 40),
            olle,
          ],
          const SizedBox(height: 40),
          rulesSection,
        ],
      ),
    );
  }
}

class _Credits extends StatelessWidget {
  const _Credits({required this.catalogue});
  final DataCatalogue catalogue;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final c = catalogue;
    final base = OreumType.caption.copyWith(color: k.fgSubtle);
    Widget link(String text, String url) => Pressable(
      onTap: () =>
          launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      borderRadius: BorderRadius.circular(4),
      semanticLabel: text,
      builder: (_, s) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: context.screen.sm ? 0 : 40),
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          child: Text(
            text,
            style: base.copyWith(
              color: s.hovered ? k.fg : k.fgSubtle,
              decoration: TextDecoration.underline,
              decorationColor: k.fgSubtle,
            ),
          ),
        ),
      ),
    );
    Widget credit(String label, List<Widget> lines) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: base.weight(FontWeight.w600).copyWith(color: k.fgMuted),
          ),
          const SizedBox(height: 2),
          for (final l in lines)
            Padding(padding: const EdgeInsets.only(bottom: 4), child: l),
        ],
      ),
    );
    Text p(String s) => Text(s, style: base);
    String commons(String file) =>
        'https://commons.wikimedia.org/wiki/File:${Uri.encodeComponent(file.replaceAll(' ', '_'))}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        credit('OpenStreetMap', [
          link(
            '© OpenStreetMap contributors',
            'https://www.openstreetmap.org/copyright',
          ),
          p(
            'Contains information from OpenStreetMap, which is made available here under the Open Database License (ODbL).',
          ),
          link(
            'Open Database License (ODbL)',
            'https://opendatacommons.org/licenses/odbl/1-0/',
          ),
          p('${t('도로 경로')}: OSRM (routing.openstreetmap.de, FOSSGIS)'),
          link(t('지도 오류 알리기'), 'https://www.openstreetmap.org/fixthemap'),
        ]),
        credit('Open-Meteo', [
          p(
            'Weather data by Open-Meteo.com · CC BY 4.0 ${t('(기상청 자료와 합쳐 가공함)')}',
          ),
          link('Open-Meteo.com', 'https://open-meteo.com/'),
        ]),
        credit(t('기상청'), [
          p('${t('출처: 기상청')} (apihub.kma.go.kr)'),
          p(
            t(
              '기상청 단기·중기·산악예보, 기상특보, AWS 관측을 오름잇이 재가공해 보여 줘요(Open-Meteo 예보와 합치고 위치 고도에 맞춰 보정).',
            ),
          ),
          p(
            t(
              '기상청 자료는 무료로 쓸 수 있고, 공표하거나 다른 곳에 제공할 때는 출처를 표시해야 해요(기상법, 2026-09-18 시행).',
            ),
          ),
          link(
            t('기상청 출처표시 안내'),
            'https://apihub.kma.go.kr/notice.do?seqNotice=57',
          ),
        ]),
        credit(t('한국관광공사'), [
          p(
            '${t('관광정보·사진: 한국관광공사 TourAPI')} (api.visitkorea.or.kr). ${t('사진은 공공누리 제1유형 또는 제3유형(변경 금지)입니다.')}',
          ),
        ]),
        credit(t('제주데이터허브'), [
          p(
            '${t('무장애 여행·여행 정보 CSV·VISIT JEJU 여행장소·축제·오름·캠핑·숙박·충전소·버스 승차·외식업 이용·렌터카 체류 거점: 제주데이터허브')} (jejudatahub.net)',
          ),
        ]),
        credit(t('행정안전부'), [
          p(t('목욕장·숙박 영업·폐업 확인: 행정안전부 지방행정 인허가데이터(LOCALDATA)')),
        ]),
        credit('Copernicus DEM GLO-30', [
          p('${t('앱 고도 격자와 탐방로·올레 경사·고도 그래프')}:'),
          p('${c.cop30}.'),
          p('${c.cop30Liability}.'),
        ]),
        credit('Copernicus DEM GLO-90 (Open-Meteo)', [
          p('${t('코스 그리기에서 앱 고도 격자 밖 지점의 고도')}:'),
          p('${c.cop90}.'),
          p(
            t('GLO-90 라이선스 원문은 아직 확인하지 못해 Copernicus 자료 소개 페이지의 문구를 그대로 적었어요.'),
          ),
        ]),
        credit('Google Translate', [
          p(
            t(
              '사전에 없는 문구는 자동 번역해요(기본은 Google 번역, TRANSLATE_ENGINE 으로 Gemini·OpenAI 사용 가능).',
            ),
          ),
          p(c.googleMt),
        ]),
        credit('YouTube', [
          p(
            t(
              '드라마 촬영지 영상은 YouTube API 서비스를 씁니다. 영상을 보면 YouTube 서비스 약관에 동의하는 것으로 봅니다.',
            ),
          ),
          Wrap(
            spacing: 12,
            children: [
              link(t('YouTube 서비스 약관'), 'https://www.youtube.com/t/terms'),
              link(
                t('Google 개인정보처리방침'),
                'http://www.google.com/policies/privacy',
              ),
            ],
          ),
        ]),
        credit('Wikimedia Commons', [
          p(
            t(
              '홈·테마·플래너 사진 14장 — 앱에 둔 9장은 크기를 줄였고 원물오름 사진은 오른쪽을 잘랐어요. 나머지 5장은 Commons에서 가로 960px 사본으로 불러와요.',
            ),
          ),
          for (final ph in c.photos)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                link(asString(ph['file']), commons(asString(ph['file']))),
                p(' — ${asString(ph['author'])}, '),
                link(
                  asString(ph['license']),
                  asString(c.cc[asString(ph['license'])]),
                ),
                if (ph['stored'] == true)
                  p(' (${t(ph['cropped'] == true ? '크기 줄임·일부 자름' : '크기 줄임')})'),
              ],
            ),
          p(
            t(
              '드라마 촬영지 사진 46장은 Commons에서 가로 960px 사본으로 불러오며, 위 목록과 겹치는 6장 말고는 작성자·라이선스를 아직 앱에 기록하지 않았어요(각 사진의 Commons 파일 페이지 참고).',
            ),
          ),
        ]),
      ],
    );
  }
}
