/// 공공데이터 · 허브 API 목록 (HubDirectory.tsx PublicDataDirectory ·
/// HubApiDirectory · PublicRecord).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/kst.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/course_place.dart';
import '../../models/hub.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../ui/common.dart' show openLink;
import '../../ui/feedback.dart';
import '../../ui/inputs.dart';
import '../../ui/selection.dart';
import 'course_ctx.dart';
import 'engine/schedule.dart';
import 'widgets.dart';

const _kinds = {
  'places': '위치 확인된 여행장소',
  'lodging': '숙박 등록정보',
  'hygiene': '음식점 위생등급',
  'festivals': '축제·행사 자료',
  'markets': '전통시장',
  'beaches': '해수욕장',
  'parking': '공영주차장',
  'food': '음식점·착한가격',
  'payment': '탐나는전 가맹점',
  'oreum': '오름',
  'attractions': '관광지·박물관',
  'info': '관광안내소',
  'accessibility': '접근성 시설',
  'family': '수유실',
  'safety': '결빙 취약구간',
  'history': '과거 교통·한라산 통계',
  'photos': '관광 사진 원본',
};
const _apiKinds = {
  HubKind.oreum: '오름',
  HubKind.camping: '캠핑',
  HubKind.lodging: '숙박',
  HubKind.charging: '충전소',
  HubKind.fuel: '주유소',
};

/// public-facts.ts publicFactValue.
String publicFactValue(String label, String value) {
  final v = value.trim();
  if (RegExp(r'^[yn]$', caseSensitive: false).hasMatch(v)) {
    return v.toLowerCase() == 'y' ? '있음' : '없음';
  }
  const unit = {
    '주차가능수': '대', '주차장(대)': '대', '주차구획수': '면', '화장실(동)': '동', //
    '샤워장': '곳', '식수대': '곳', '수용인원수': '명', '2025년 이용객': '명',
    '가격1': '원', '가격2': '원', '가격3': '원', '가격4': '원', '어른관람료': '원',
    '주차기본요금': '원', '추가단위요금': '원', '1일주차권요금': '원',
  };
  final u = unit[label];
  if (u != null && RegExp(r'^\d+$').hasMatch(value)) {
    return '${groupThousands(int.parse(value))}$u';
  }
  return value;
}

String _mapUrl(HubRecord r) => r.lat != null && r.lon != null
    ? 'https://map.kakao.com/link/to/${Uri.encodeComponent(r.name)},${r.lat},${r.lon}'
    : 'https://map.kakao.com/link/search/${Uri.encodeComponent('${r.address} ${r.name}')}';

class PublicRecord extends ConsumerStatefulWidget {
  const PublicRecord({
    super.key,
    required this.r,
    required this.sources,
    this.ctx,
  });
  final HubRecord r;
  final List<HubSource> sources;
  final CourseCtx? ctx;
  @override
  ConsumerState<PublicRecord> createState() => _PublicRecordState();
}

class _PublicRecordState extends ConsumerState<PublicRecord> {
  bool _busy = false;
  String _failure = '';
  String? _resolved;

  Future<void> _add() async {
    final ctx = widget.ctx, r = widget.r;
    if (ctx == null || _busy) return;
    setState(() {
      _busy = true;
      _failure = '';
    });
    try {
      var id = r.placeId;
      if (r.apiKind != null) {
        final res = asMap(
          await ref
              .read(apiClientProvider)
              .get(
                '/course/hub/${r.apiKind!.name}/places/${Uri.encodeComponent(r.id)}',
              ),
        );
        final place = CoursePlace.tryParse(res['place']);
        if (place == null) {
          throw StateError(asString(res['message'], '장소 위치를 확인하지 못했습니다.'));
        }
        id = place.id;
        if (id.startsWith('hub-')) {
          await ref.read(hubPlacesStoreProvider).retain(place);
        }
      }
      if (id == null) return;
      ctx.store.store.add(id);
      if (!mounted) return;
      setState(() => _resolved = id);
      ctx.flash(
        context.t(
          r.apiKind == HubKind.lodging
              ? '숙소로 지정했어요: {name}'
              : '코스에 담았어요: {name}',
          {'name': r.name},
        ),
      );
    } catch (e) {
      setState(
        () => _failure = e is StateError
            ? e.message
            : '장소를 담지 못했습니다. 잠시 후 다시 시도하세요.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final r = widget.r, ctx = widget.ctx;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final tr = context.translator;
    HubSource? source;
    for (final s in widget.sources) {
      if (s.id == r.source) source = s;
    }
    final added =
        ctx?.draft.placeIds.contains(_resolved ?? r.placeId ?? r.id) ?? false;
    String? status;
    for (final f in r.facts) {
      if (f.label == '자료상 영업 상태') status = f.value;
    }
    final closed = r.apiKind == HubKind.lodging && status != '영업/정상';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t(r.name), style: label(context, w: FontWeight.w700)),
          if (r.address.isNotEmpty)
            Text(
              translatePublicText(tr.call, r.address),
              style: label(context, color: k.fgMuted),
            ),
          if (r.kind == 'festivals')
            Text(
              '${r.start ?? t('날짜 미등록')} ~ ${r.end ?? t('날짜 미등록')}'
              '${ctx != null && r.end != null && r.end!.compareTo(ctx.today) < 0 ? ' · ${t('종료된 행사')}' : ''}',
              style: label(context, w: FontWeight.w500),
            ),
          if (r.historical)
            Text(
              t('과거 기록입니다. 현재 운항·예약 가능 여부가 아닙니다.'),
              style: label(context, color: k.fgMuted, w: FontWeight.w500),
            ),
          for (final f in r.facts)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 10,
                    child: Text(
                      t(f.label),
                      style: label(context, color: k.fgSubtle),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 12,
                    child:
                        f.url != null && RegExp(r'^https?://').hasMatch(f.url!)
                        ? TextLink(
                            translatePublicText(tr.call, f.value),
                            small: true,
                            external: true,
                            onPressed: () => openLink(context, f.url!),
                          )
                        : Text(
                            translatePublicText(
                              tr.call,
                              publicFactValue(f.label, f.value),
                            ),
                            style: label(context),
                          ),
                  ),
                ],
              ),
            ),
          if (r.phone != null)
            TextLink(
              r.phone!,
              color: k.fg,
              onPressed: () => openLink(
                context,
                'tel:${r.phone!.replaceAll(RegExp(r'[^\d+\-]'), '')}',
              ),
            ),
          Wrap(
            spacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!const ['festivals', 'history', 'photos'].contains(r.kind))
                ExternalLink(t('지도'), _mapUrl(r), small: false),
              if ((r.placeId != null || r.apiKind != null) && ctx != null)
                MiniChip(
                  filled: false,
                  label: t(
                    added
                        ? '담김'
                        : _busy
                        ? '위치 확인 중…'
                        : closed
                        ? '정상 영업 미확인'
                        : r.apiKind == HubKind.lodging
                        ? '숙소로 담기'
                        : '코스에 담기',
                  ),
                  onPressed: added || _busy || closed ? null : _add,
                ),
              if (source != null) ExternalLink(t(source.title), source.url),
            ],
          ),
          if (_failure.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                t(_failure),
                style: caption(context, color: k.danger),
              ),
            ),
          if (r.asOf.isNotEmpty)
            Text(
              t('자료 기준·수집일 {date}', {'date': r.asOf}),
              style: micro(context),
            ),
        ],
      ),
    );
  }
}

Widget _cards(List<Widget> xs) => LayoutBuilder(
  builder: (context, box) {
    final two = box.maxWidth >= 560;
    if (!two) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, x) in xs.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            x,
          ],
        ],
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final x in xs) SizedBox(width: (box.maxWidth - 8) / 2, child: x),
      ],
    );
  },
);

Widget _pager(
  BuildContext context,
  int offset,
  int total,
  ValueChanged<int> onChanged,
) => Row(
  children: [
    MiniChip(
      label: context.t('이전'),
      onPressed: offset == 0
          ? null
          : () => onChanged((offset - 20).clamp(0, total)),
    ),
    Expanded(
      child: Text(
        total > 0
            ? '${offset + 1}–${(offset + 20).clamp(0, total)} / $total'
            : '0',
        textAlign: TextAlign.center,
        style: caption(context),
      ),
    ),
    MiniChip(
      label: context.t('다음'),
      onPressed: offset + 20 >= total ? null : () => onChanged(offset + 20),
    ),
  ],
);

/// 제주 공공데이터로 장소 찾기 — GET /api/course/public-data.
class PublicDataDirectory extends ConsumerStatefulWidget {
  const PublicDataDirectory({super.key, required this.ctx});
  final CourseCtx ctx;
  @override
  ConsumerState<PublicDataDirectory> createState() =>
      _PublicDataDirectoryState();
}

class _PublicDataDirectoryState extends ConsumerState<PublicDataDirectory> {
  String _kind = 'places';
  final _query = TextEditingController();
  String _q = '';
  int _offset = 0;
  bool _archive = false;
  String? _picked;
  JsonMap? _data;
  bool _error = false;
  int _seq = 0;
  String _key = '';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _maybeLoad(String date) {
    final params = <String, String>{
      'kind': _kind,
      'q': _q,
      'offset': '$_offset',
      if (_kind == 'festivals' && !_archive) 'date': date,
    };
    final key = Uri(queryParameters: params).query;
    if (key == _key) return;
    _key = key;
    final req = ++_seq;
    _data = null;
    _error = false;
    ref
        .read(apiClientProvider)
        .get('/course/public-data?$key')
        .then((d) {
          if (mounted && req == _seq) setState(() => _data = asMap(d));
        })
        .catchError((Object _) {
          if (mounted && req == _seq) setState(() => _error = true);
        });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final ctx = widget.ctx;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final dates = tripDates(ctx.draft, ctx.today);
    final date = dates.contains(_picked) ? _picked! : dates.first;
    _maybeLoad(date);
    final data = _data;
    final records = data == null
        ? const <HubRecord>[]
        : asList(data['records']).map(HubRecord.fromJson).toList();
    final sources = data == null
        ? const <HubSource>[]
        : asMaps(data['sources']).map(HubSource.new).toList();
    final total = data == null ? 0 : asInt(data['total']);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: panelBox(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('제주 공공데이터로 장소 찾기'), style: label(context, w: FontWeight.w700)),
          Text(
            t('원본 자료의 주소·등록정보를 검색합니다. 동일 장소가 확인된 경우 코스에 담을 수 있습니다.'),
            style: caption(context, color: k.fgSubtle),
          ),
          const SizedBox(height: 12),
          OreumSelect<String>(
            label: t('자료 종류'),
            value: _kind,
            options: [
              for (final e in _kinds.entries) SelectOption(e.key, t(e.value)),
            ],
            onChanged: (v) => setState(() {
              _kind = v;
              _offset = 0;
              _q = '';
              _query.clear();
            }),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OreumInput(
                  controller: _query,
                  semanticLabel: t('공공자료 이름·주소 검색'),
                  hint: t('이름 또는 주소'),
                  maxLength: 80,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (v) => setState(() {
                    _q = v.trim();
                    _offset = 0;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              MiniChip(
                label: t('검색'),
                onPressed: () => setState(() {
                  _q = _query.text.trim();
                  _offset = 0;
                }),
              ),
            ],
          ),
          if (_kind == 'places')
            _note(
              context,
              t('기존 장소와 이름·좌표가 확인된 자료만 표시합니다. 같은 이름만으로 장소를 연결하지 않습니다.'),
            ),
          _note(
            context,
            t('등록 정보는 자료 기준일 이후 달라질 수 있습니다. 가격·운영시간·접근성은 방문 전 확인하세요.'),
          ),
          if (_kind == 'markets')
            _note(
              context,
              t('중문오일시장 개설주기는 다른 공식 자료와 다릅니다. 장날 추천에는 기존에 확인한 규칙을 유지합니다.'),
            ),
          if (_kind == 'payment')
            _note(context, t('탐나는전 등록 이력이며 현재 영업·결제 가능 여부는 매장 확인이 필요합니다.')),
          if (_kind == 'festivals') ...[
            _note(context, t('자료에 명시된 행사 기간이 여행 날짜와 겹치는 행사만 표시합니다.')),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _archive,
              onChanged: (v) => setState(() {
                _archive = v ?? false;
                _offset = 0;
              }),
              title: Text(
                t('과거 행사 자료도 보기'),
                style: caption(context, color: k.fg),
              ),
            ),
            if (!_archive)
              OreumSelect<String>(
                label: t('여행 날짜'),
                value: date,
                options: [for (final d in dates) SelectOption(d, d)],
                onChanged: (v) => setState(() {
                  _picked = v;
                  _offset = 0;
                }),
              ),
          ],
          const SizedBox(height: 12),
          if (_error)
            Text(
              t('자료를 불러오지 못했습니다. 잠시 후 다시 시도하세요.'),
              style: caption(context, color: k.danger),
            )
          else if (data == null)
            StatusLine(t('불러오는 중…'))
          else ...[
            Text(
              '${t('검색 결과 {n}건', {'n': total})} · ${t('자료 기준일은 각 항목에 표시됩니다.')}',
              style: micro(context),
            ),
            const SizedBox(height: 12),
            if (total == 0)
              Text(
                t(
                  _kind == 'festivals'
                      ? '해당 날짜에 확인된 행사가 없습니다.'
                      : '검색 조건에 맞는 자료가 없습니다.',
                ),
                style: caption(context, color: k.fg),
              ),
            _cards([
              for (final r in records)
                PublicRecord(r: r, sources: sources, ctx: ctx),
            ]),
            const SizedBox(height: 12),
            _pager(context, _offset, total, (o) => setState(() => _offset = o)),
          ],
          _note(
            context,
            t('등록 객실 수는 잔여 객실이 아닙니다. 위생등급과 영업 상태는 자료 기준일 이후 달라질 수 있습니다.'),
          ),
        ],
      ),
    );
  }
}

Widget _note(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.only(top: 8),
  child: Text(text, style: micro(context)),
);

final _catalogueCache = <HubKind, ({DateTime at, JsonMap data})>{};

/// 오름·캠핑·숙박·충전소·주유소 전체 검색 — GET /api/course/hub/:kind.
class HubApiDirectory extends ConsumerStatefulWidget {
  const HubApiDirectory({super.key, required this.ctx});
  final CourseCtx ctx;
  @override
  ConsumerState<HubApiDirectory> createState() => _HubApiDirectoryState();
}

class _HubApiDirectoryState extends ConsumerState<HubApiDirectory> {
  HubKind _kind = HubKind.oreum;
  JsonMap? _data;
  bool _loading = false, _error = false;
  String _q = '';
  int _offset = 0;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final req = ++_seq, kind = _kind;
    setState(() {
      _loading = true;
      _data = null;
      _error = false;
      _offset = 0;
      _q = '';
    });
    final hit = _catalogueCache[kind];
    final Future<Object?> f =
        hit != null &&
            DateTime.now().difference(hit.at) < const Duration(minutes: 10)
        ? Future.value(hit.data)
        : ref.read(apiClientProvider).get('/course/hub/${kind.name}');
    f
        .then((d) {
          final m = asMap(d);
          if (asBool(m['complete']) && !asBool(m['stale'])) {
            _catalogueCache[kind] = (at: DateTime.now(), data: m);
          }
          if (mounted && req == _seq) setState(() => _data = m);
        })
        .catchError((Object _) {
          if (mounted && req == _seq) setState(() => _error = true);
        })
        .whenComplete(() {
          if (mounted && req == _seq) setState(() => _loading = false);
        });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    final data = _data;
    final ok =
        data != null &&
        asString(data['status']) == 'ok' &&
        asBool(data['complete']);
    final records = data == null
        ? const <HubRecord>[]
        : asList(data['records']).map(HubRecord.fromJson).toList();
    final terms = _q
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((x) => x.isNotEmpty)
        .toList();
    final rows = records.where((r) {
      final hay = [
        r.name,
        r.address,
        ...r.facts.map((f) => f.value),
      ].join(' ').toLowerCase().replaceAll(RegExp(r'\s'), '');
      return terms.every(hay.contains);
    }).toList();
    final source = data == null ? null : HubSource(asMap(data['source']));
    return Semantics(
      label: t('공공자료 전체 장소 검색'),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: panelBox(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('오름·캠핑·숙박·충전소·주유소 전체 검색'),
              style: label(context, w: FontWeight.w700),
            ),
            Text(
              t(
                '전체 자료에서 이름·주소·시설 정보를 찾아 코스에 담으세요. 숙박은 주소 위치를 확인한 뒤 숙소로 지정합니다.',
              ),
              style: caption(context, color: k.fgSubtle),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in _apiKinds.entries)
                  OreumChip(
                    label: t(e.value),
                    active: _kind == e.key,
                    onPressed: () {
                      if (_kind != e.key) {
                        _kind = e.key;
                        _load();
                      }
                    },
                  ),
              ],
            ),
            if (_loading)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: StatusLine(t('전체 목록을 불러오는 중…')),
              ),
            if (_error || (data != null && !ok))
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: InlineNotice(
                  t('전체 목록 조회를 완료하지 못했습니다. 잠시 후 다시 시도하세요.'),
                  kind: NoticeKind.info,
                  action: MiniChip(
                    label: t('다시 시도'),
                    onPressed: () {
                      _catalogueCache.remove(_kind);
                      _load();
                    },
                  ),
                ),
              ),
            if (ok) ...[
              const SizedBox(height: 12),
              Text(
                '${t(source?.title ?? '')} · ${t('전체 {n}건 검색 가능', {'n': records.length})}',
                style: caption(context, color: k.fg, w: FontWeight.w600),
              ),
              Text(
                '${t('원본 {n}건 · 전체 {p}페이지 확인', {'n': asIntOrNull(data['total']) ?? records.length, 'p': asIntOrNull(data['pages']) ?? 1})}'
                '${asInt(data['excluded']) > 0 ? ' · ${t('중복·잘못된 자료 {n}건 제외', {'n': asInt(data['excluded'])})}' : ''}',
                style: micro(context),
              ),
              if (asBool(data['stale']))
                Text(
                  t('제공기관 갱신이 지연되어 마지막으로 확인한 전체 목록을 표시합니다.'),
                  style: caption(context),
                ),
              const SizedBox(height: 8),
              SearchField(
                hint: t('이름, 주소 또는 시설 정보'),
                semanticLabel: t('전체 자료 이름·주소·시설 검색'),
                onChanged: (v) => setState(() {
                  _q = v;
                  _offset = 0;
                }),
              ),
              const SizedBox(height: 8),
              Text(
                t('검색 결과 {n}건', {'n': rows.length}),
                style: caption(context, color: k.fg),
              ),
              const SizedBox(height: 8),
              _cards([
                for (final r in rows.skip(_offset).take(20))
                  PublicRecord(r: r, sources: [?source], ctx: widget.ctx),
              ]),
              if (rows.isEmpty)
                Text(
                  t('검색 조건에 맞는 자료가 없습니다.'),
                  style: caption(context, color: k.fg),
                ),
              const SizedBox(height: 8),
              _pager(
                context,
                _offset,
                rows.length,
                (o) => setState(() => _offset = o),
              ),
              Text(
                '${t('조회 시각')} ${Kst.stamp(asString(data['fetchedAt']))} KST',
                style: micro(context),
              ),
            ],
            _note(
              context,
              t(
                '위치·시설 등록자료이며 실시간 빈 객실·충전기 상태나 현재 야영 허가를 뜻하지 않습니다. 캠핑 장소는 방문 일정으로 담깁니다.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
