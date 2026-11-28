/// 섬 배편 카드 — 성산–우도 (UdoFerry.tsx: the published timetable bundled in
/// assets/data/udo-ferry-data.json) and 가파도 · 마라도 · 추자도
/// (IslandFerry.tsx: KOMSA forecast today/tomorrow automatically, the 2–6 day
/// schedule only after the button press — the provider quota is small).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/kst.dart';
import '../../data/providers.dart';
import '../../data/static/island_ferry.dart';
import '../../data/static/udo_ferry.dart';
import '../../i18n/i18n.dart';
import '../../models/json.dart';
import '../../models/transport.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/bilingual.dart';
import '../../ui/buttons.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/pressable.dart';
import 'links.dart';

BoxDecoration _card(OreumTokens k) => BoxDecoration(
  color: k.surface,
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: k.line),
);

/// `<input type=date>` — FIELD style; [min] (ISO) limits the picker.
class IsoDateBox extends StatelessWidget {
  const IsoDateBox({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min,
  });
  final String label;
  final String value;
  final String? min;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: OreumType.caption.copyWith(color: k.fg)),
        const SizedBox(height: 4),
        Pressable(
          semanticLabel: '$label $value',
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final first = Kst.parseDate(min ?? '2020-01-01')!;
            final cur = Kst.parseDate(value) ?? first;
            final picked = await showDatePicker(
              context: context,
              initialDate: cur.isBefore(first) ? first : cur,
              firstDate: first,
              lastDate: Kst.parseDate(Kst.addDays(Kst.today(), 730))!,
            );
            if (picked != null) onChanged(Kst.isoDate(picked));
          },
          builder: (_, _) => Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: k.fill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: OreumType.body.copyWith(
                      color: k.fg,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                OreumIcon('calendar', size: 18, color: k.fgSubtle),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

Widget _toggleButton(
  BuildContext context, {
  required String label,
  required bool on,
  required VoidCallback onTap,
}) {
  final k = context.tokens;
  return Pressable(
    onTap: onTap,
    toggled: on,
    borderRadius: BorderRadius.circular(12),
    builder: (_, _) => Container(
      constraints: const BoxConstraints(minHeight: 44),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: on ? k.primaryWeak : k.fillWeak,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: k.line),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: OreumType.caption
            .weight(FontWeight.w600)
            .copyWith(color: on ? k.primaryStrong : k.fg),
      ),
    ),
  );
}

Widget _summary(
  BuildContext context,
  String label,
  bool open,
  VoidCallback onTap,
) {
  final k = context.tokens;
  return Pressable(
    onTap: onTap,
    toggled: open,
    builder: (_, _) => ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          OreumIcon(
            open ? 'chevron-down' : 'chevron-right',
            size: 16,
            color: k.textPrimary,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: OreumType.caption
                  .weight(FontWeight.w600)
                  .copyWith(color: k.textPrimary),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _tel(BuildContext context, String name, String phone) => SheetLink(
  label: '${context.t(name)} $phone',
  url: telUrl(phone),
  external: false,
  underline: true,
  minHeight: 44,
  style: OreumType.caption.weight(FontWeight.w600),
);

/// 성산–우도 배편.
class UdoFerryCard extends StatefulWidget {
  const UdoFerryCard({
    super.key,
    required this.date,
    this.chooseDate = false,
    this.data,
  });

  /// Trip day or Jeju today ('YYYY-MM-DD').
  final String date;
  final bool chooseDate;

  /// Injected timetable (tests); otherwise the bundled asset.
  final UdoFerryData? data;
  @override
  State<UdoFerryCard> createState() => _UdoFerryCardState();
}

class _UdoFerryCardState extends State<UdoFerryCard> {
  String? _picked;
  bool _seongsan = true;
  bool _full = false;
  UdoFerryData? _data;

  @override
  void initState() {
    super.initState();
    _data = widget.data;
    if (_data == null) {
      UdoFerryData.load().then((d) {
        if (mounted) setState(() => _data = d);
      }, onError: (_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final shown = widget.chooseDate ? _picked ?? widget.date : widget.date;
    final data = _data;
    final table = data == null ? null : udoTimetable(data, shown);
    final cap = OreumType.caption.copyWith(color: k.fgMuted);
    final times = table == null
        ? const <String>[]
        : (_seongsan ? table.seongsan : table.udo);
    return Semantics(
      container: true,
      label: t('성산–우도 배편'),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: _card(k),
        child: DefaultTextStyle.merge(
          style: OreumType.caption.copyWith(color: k.fg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('성산–우도 배편'),
                style: OreumType.body
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg),
              ),
              const SizedBox(height: 4),
              Text(
                t('공식 게시 시간표 · 당일 운항 미확인'),
                style: OreumType.caption
                    .weight(FontWeight.w600)
                    .copyWith(color: k.textPrimary),
              ),
              if (widget.chooseDate) ...[
                const SizedBox(height: 12),
                IsoDateBox(
                  label: t('우도 방문일'),
                  value: shown,
                  onChanged: (v) => setState(() => _picked = v),
                ),
              ],
              if (data == null)
                const SizedBox(height: 8)
              else if (table == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    t('올바른 날짜를 선택해 주세요.'),
                    style: OreumType.caption.copyWith(color: k.danger),
                  ),
                )
              else ...[
                const SizedBox(height: 8),
                Text('${table.date} · ${t(table.season)}', style: cap),
                const SizedBox(height: 12),
                for (final (label, list) in [
                  ('성산 → 우도', table.seongsan),
                  ('우도 → 성산', table.udo),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(child: Text(t(label))),
                        const SizedBox(width: 12),
                        Text(
                          list.isEmpty ? '' : '${list.first} ~ ${list.last}',
                          style: OreumType.caption
                              .weight(FontWeight.w600)
                              .copyWith(
                                color: k.fg,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ],
                    ),
                  ),
                Text(
                  t('도착·출발항은 하우목동항 또는 천진항입니다. 당일 이용할 항구와 막배를 매표소에 확인하세요.'),
                  style: cap,
                ),
                const SizedBox(height: 8),
                _summary(
                  context,
                  t('전체 시간표 보기'),
                  _full,
                  () => setState(() => _full = !_full),
                ),
                if (_full) ...[
                  Semantics(
                    container: true,
                    label: t('우도 배편 방향'),
                    child: Row(
                      children: [
                        Expanded(
                          child: _toggleButton(
                            context,
                            label: t('성산 출발'),
                            on: _seongsan,
                            onTap: () => setState(() => _seongsan = true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _toggleButton(
                            context,
                            label: t('우도 출발'),
                            on: !_seongsan,
                            onTap: () => setState(() => _seongsan = false),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, c) {
                      final w = (c.maxWidth - 3 * 6) / 4;
                      return Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final time in times)
                            Container(
                              width: w,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: k.fillWeak,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                time,
                                style: const TextStyle(
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  t('기상·현장 상황에 따라 시간표가 바뀔 수 있어요. 실시간 정상 운항이나 승선 예약을 뜻하지 않습니다.'),
                  style: cap,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    for (final c in data.contacts.take(2))
                      _tel(context, c.name, c.phone),
                  ],
                ),
                SheetLink(
                  label: t('제주도청 공식 시간표·문의처'),
                  url: data.sourceUrl,
                  external: false,
                  underline: true,
                  minHeight: 44,
                  style: OreumType.caption.weight(FontWeight.w400),
                ),
                Text(
                  '${t('공식 페이지 확인일')}: ${data.verifiedOn} · ${t('원문 개정일 미표기')}',
                  style: OreumType.micro.copyWith(color: k.fgSubtle),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The island-ferry response (`TransportResult<IslandSailing>` + basis); each
/// item already carries its `direction` from the server.
class IslandFerryResult {
  const IslandFerryResult(this.raw);
  final JsonMap raw;
  TransportResult<FerryInfo> get result => TransportResult.ferries(raw);
  String direction(FerryInfo x) => asString(x.raw['direction']);
}

/// Days from [today] to [date] (UTC dates, like daysFrom).
int daysFrom(String today, String date) => Kst.daysBetween(today, date);

/// D+0..1 → automatic; D+2..6 → button only; otherwise out of range.
({bool auto, bool inRange}) ferryLookupMode(String today, String date) {
  final d = Kst.isIsoDate(date) ? daysFrom(today, date) : -1;
  return (auto: d >= 0 && d <= 1, inRange: d >= 0 && d <= 6);
}

/// FIRST — rows shown per direction before 「나머지 운항편 보기」.
const ferryFirst = 6;

/// Splits a direction's rows: a blocked sailing whose time another boat
/// still sails ('covered') is folded away; the rest show first (6 at most).
({List<FerryInfo> main, List<FerryInfo> rest}) splitSailings(
  List<FerryInfo> rows,
) {
  final sailing = {
    for (final x in rows)
      if (!x.blocked) x.time,
  };
  bool covered(FerryInfo x) => x.blocked && sailing.contains(x.time);
  final main = rows.where((x) => !covered(x)).toList();
  final rest = [...main.skip(ferryFirst), ...rows.where(covered)]
    ..sort((a, b) => (a.time ?? '99:99').compareTo(b.time ?? '99:99'));
  return (main: main.take(ferryFirst).toList(), rest: rest);
}

const _groups = <(String, Map<FerryIsland, String>)>[
  (
    'to',
    {
      FerryIsland.gapado: '가파도로 가는 배',
      FerryIsland.marado: '마라도로 가는 배',
      FerryIsland.chuja: '제주 → 추자도',
    },
  ),
  (
    'from',
    {
      FerryIsland.gapado: '가파도에서 나오는 배',
      FerryIsland.marado: '마라도에서 나오는 배',
      FerryIsland.chuja: '추자도 출발',
    },
  ),
  ('via', {FerryIsland.chuja: '추자도를 거쳐 제주로 오는 배 (출항지 출발 시각)'}),
];

/// 가파도 · 마라도 · 추자도 배편.
class IslandFerryCard extends ConsumerStatefulWidget {
  const IslandFerryCard({
    super.key,
    required this.islands,
    required this.date,
    this.chooseDate = false,
  });
  final List<FerryIsland> islands;
  final String date;
  final bool chooseDate;
  @override
  ConsumerState<IslandFerryCard> createState() => _IslandFerryCardState();
}

class _IslandFerryCardState extends ConsumerState<IslandFerryCard> {
  late FerryIsland _island = widget.islands.first;
  String? _picked;
  int _seq = 0;
  ({String key, bool loading, bool error, IslandFerryResult? data}) _state = (
    key: '',
    loading: false,
    error: false,
    data: null,
  );
  final _open = <String>{};
  bool _autoQueued = false;

  String get _today => ref.read(kstClockProvider).today;
  String get _shown => widget.chooseDate ? _picked ?? widget.date : widget.date;
  String get _key => '${_island.name}|$_shown';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAuto());
  }

  @override
  void dispose() {
    _seq++;
    super.dispose();
  }

  void _maybeAuto() {
    if (!mounted) return;
    final mode = ferryLookupMode(_today, _shown);
    if (mode.auto && _state.key != _key) _lookup();
  }

  Future<void> _lookup() async {
    final request = ++_seq;
    final key = _key;
    setState(
      () => _state = (key: key, loading: true, error: false, data: null),
    );
    try {
      final data = await ref
          .read(apiClientProvider)
          .get(
            '/course/transport/island-ferry',
            query: {'island': _island.name, 'date': _shown},
          );
      if (_seq == request && mounted) {
        setState(
          () => _state = (
            key: key,
            loading: false,
            error: false,
            data: IslandFerryResult(asMap(data)),
          ),
        );
      }
    } catch (_) {
      if (_seq == request && mounted) {
        setState(
          () => _state = (key: key, loading: false, error: true, data: null),
        );
      }
    }
  }

  String _checked(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    final k = d.toUtc().add(Kst.offset);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${k.month}. ${k.day}. ${two(k.hour)}:${two(k.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final today = ref.watch(kstClockProvider).today;
    final info = islandFerries[_island]!;
    final shown = _shown;
    final days = Kst.isIsoDate(shown) ? daysFrom(today, shown) : -1;
    final mode = ferryLookupMode(today, shown);
    // IslandFerry.tsx effect deps [key, auto]: `today` is recomputed on
    // render, so a date that becomes D+1 across KST midnight loads itself.
    if (mode.auto && _state.key != _key && !_autoQueued) {
      _autoQueued = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _autoQueued = false;
        _maybeAuto();
      });
    }
    final current = _state.key == _key ? _state : null;
    final data = current?.data;
    final res = data?.result;
    final cap = OreumType.caption.copyWith(color: k.fgMuted);
    Widget item(FerryInfo x) => Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: k.fillWeak,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.end,
        children: [
          Text(
            x.time ?? t('시각 미제공'),
            style: OreumType.caption
                .weight(FontWeight.w700)
                .copyWith(
                  color: k.fg,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
          Text(
            '${Bilingual.label(context, x.from)} · ${Bilingual.label(context, x.vessel)}',
            style: cap,
          ),
          Text(
            t(x.status),
            style: x.blocked
                ? OreumType.caption
                      .weight(FontWeight.w700)
                      .copyWith(color: k.danger)
                : cap,
          ),
          if (x.reason.isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: Text(
                translatePublicText(t.call, x.reason),
                style: OreumType.caption.copyWith(color: k.danger),
              ),
            ),
        ],
      ),
    );
    return Semantics(
      container: true,
      label: t(info.title),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: _card(k),
        child: DefaultTextStyle.merge(
          style: OreumType.caption.copyWith(color: k.fg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t(info.title),
                style: OreumType.body
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg),
              ),
              if (widget.islands.length > 1) ...[
                const SizedBox(height: 8),
                Semantics(
                  container: true,
                  label: t('섬 고르기'),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final i in widget.islands)
                        SizedBox(
                          width: 140,
                          child: _toggleButton(
                            context,
                            label: t(islandFerries[i]!.title),
                            on: _island == i,
                            onTap: () {
                              setState(() => _island = i);
                              WidgetsBinding.instance.addPostFrameCallback(
                                (_) => _maybeAuto(),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                t(
                  days <= 1
                      ? '한국해양교통안전공단 운항예보 · 확정 운항 아님'
                      : '한국해양교통안전공단 운항 스케줄 · 당일 바뀔 수 있음',
                ),
                style: OreumType.caption
                    .weight(FontWeight.w600)
                    .copyWith(color: k.textPrimary),
              ),
              if (widget.chooseDate) ...[
                const SizedBox(height: 12),
                IsoDateBox(
                  label: t('방문일'),
                  value: shown,
                  min: today,
                  onChanged: (v) {
                    setState(() => _picked = v);
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _maybeAuto(),
                    );
                  },
                ),
              ],
              if (!mode.inRange)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    t('섬 배편은 오늘부터 6일 뒤까지 조회할 수 있어요. 그 뒤 날짜는 선사·매표소에 확인해 주세요.'),
                    style: cap,
                  ),
                ),
              if (mode.inRange && !mode.auto && current == null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: OreumButton(
                    block: true,
                    onPressed: _lookup,
                    child: Text(t('이 날짜 운항 스케줄 조회')),
                  ),
                ),
              if (current?.loading ?? false)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(t('운항정보 확인 중…'), style: cap),
                  ),
                ),
              if (current?.error ?? false)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      t('운항정보를 불러오지 못했어요. 잠시 뒤 다시 시도해 주세요.'),
                      style: OreumType.caption.copyWith(color: k.danger),
                    ),
                  ),
                ),
              if (data != null && res != null) ...[
                const SizedBox(height: 12),
                Text(shown, style: cap),
                if (res.message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      t(res.message!),
                      style: OreumType.caption.copyWith(
                        color: res.stale ? k.danger : k.fgMuted,
                      ),
                    ),
                  ),
                if (res.status == TransportStatus.empty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      t('이 날짜의 제공 자료가 없어요. 운항하지 않는다는 뜻은 아니니 매표소에 확인해 주세요.'),
                      style: cap,
                    ),
                  ),
                for (final (id, labels) in _groups)
                  if (labels[_island] != null)
                    Builder(
                      builder: (context) {
                        final rows = res.items
                            .where((x) => data.direction(x) == id)
                            .toList();
                        if (rows.isEmpty) return const SizedBox.shrink();
                        final split = splitSailings(rows);
                        final key = '${_island.name}|$id';
                        return Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                t(labels[_island]!),
                                style: OreumType.caption
                                    .weight(FontWeight.w600)
                                    .copyWith(color: k.fg),
                              ),
                              const SizedBox(height: 4),
                              ...split.main.map(item),
                              if (split.rest.isNotEmpty) ...[
                                _summary(
                                  context,
                                  '${t('나머지 운항편 보기')} (${split.rest.length})',
                                  _open.contains(key),
                                  () => setState(
                                    () => _open.contains(key)
                                        ? _open.remove(key)
                                        : _open.add(key),
                                  ),
                                ),
                                if (_open.contains(key))
                                  ...split.rest.map(item),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                const SizedBox(height: 12),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SheetLink(
                      label: t(res.source),
                      url: res.sourceUrl,
                      external: false,
                      underline: true,
                      style: OreumType.micro.weight(FontWeight.w400),
                      minHeight: 24,
                    ),
                    if (res.checkedAt != null)
                      Text(
                        ' · ${_checked(res.checkedAt!)} KST',
                        style: OreumType.micro.copyWith(color: k.fgSubtle),
                      ),
                    if (res.cached)
                      Text(
                        ' · ${t('저장된 조회 결과')}',
                        style: OreumType.micro.copyWith(color: k.fgSubtle),
                      ),
                  ],
                ),
              ],
              for (final n in info.notes)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(t(n), style: cap),
                ),
              const SizedBox(height: 8),
              Text(
                t('기상·현장 상황에 따라 운항이 바뀔 수 있어요. 승선 예약을 뜻하지 않습니다.'),
                style: cap,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  for (final c in info.contacts) _tel(context, c.name, c.phone),
                ],
              ),
              SheetLink(
                label: t('제주도청 도립공원 안내·문의처'),
                url: info.infoUrl,
                external: false,
                underline: true,
                minHeight: 44,
                style: OreumType.caption.weight(FontWeight.w400),
              ),
              Text(
                '${t('문의처 확인일')}: ${info.infoVerifiedOn}',
                style: OreumType.micro.copyWith(color: k.fgSubtle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
