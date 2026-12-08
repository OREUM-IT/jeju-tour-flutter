/// 🚴 코스 그리기 (route/RoutePlannerPage.tsx, Ride with GPS 스타일).
library;

import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_client.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/plan.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/page_scroll.dart';
import '../../ui/pressable.dart';
import '../challenge/ch_ui.dart';
import '../challenge/checkin.dart' show distLabel;
import '../challenge/my_progress.dart' show thousands;
import 'elevation_profile.dart';
import 'planner_map.dart';
import 'route_logic.dart';
import 'saved_routes.dart';

/// The 61st-point hint (stored untranslated in `error`).
const maxPointsKey = '지점은 최대 {n}개까지 넣을 수 있어요';

enum SegTab { climbs, descents, cues }

/// Test hooks.
@visibleForTesting
Future<({String text, String name})?> Function()? debugPickGpx;
@visibleForTesting
Future<void> Function(String fileName, String content)? debugShareFile;
@visibleForTesting
Future<void> Function(String text)? debugShareText;

/// 코스 그리기 draft outside the widget (App.tsx keeps HikeHub mounted but
/// hidden once opened, so a drawn route survives leaving the hub). The next
/// RoutePlannerPage starts from this copy.
class RouteMemory {
  ({
    String name,
    RpMode mode,
    Color color,
    History hist,
    List<Pair>? track,
    RouteResult? res,
    ProfileView profView,
    SegTab tab,
  })?
  draft;
}

final routeMemoryProvider = Provider<RouteMemory>((ref) => RouteMemory());

class RoutePlannerPage extends ConsumerStatefulWidget {
  const RoutePlannerPage({super.key, this.lastPlan});
  final Plan? lastPlan;
  @override
  ConsumerState<RoutePlannerPage> createState() => RoutePlannerPageState();
}

class RoutePlannerPageState extends ConsumerState<RoutePlannerPage> {
  late final ApiClient api = ref.read(apiClientProvider);
  late final RouteMemory _memory;
  final nameCtl = TextEditingController();
  final searchCtl = TextEditingController();
  RpMode mode = RpMode.bike;
  Color color = rpColors.first;
  History hist = History.empty;
  List<Pair>? track;
  RouteResult? res;
  bool loading = false;
  String? error;
  int? hover;
  ({Pair at, int nonce})? focus;
  Segment? hl;
  ProfileView profView = ProfileView.ele;
  int fitKey = 0;
  bool _visible = true;
  SegTab tab = SegTab.climbs;
  List<({String name, double lat, double lon})> hits = [];
  String? msg;
  List<PresetItem> presets = [];
  Timer? _planTimer, _searchTimer, _msgTimer;
  int _gen = 0;
  bool _named = false;

  List<Pair> get points => hist.now;
  bool get editable => track == null;

  @override
  void initState() {
    super.initState();
    _memory = ref.read(routeMemoryProvider);
    final d = _memory.draft;
    if (d != null) {
      _named = true;
      nameCtl.text = d.name;
      mode = d.mode;
      color = d.color;
      hist = d.hist;
      track = d.track;
      res = d.res;
      profView = d.profView;
      tab = d.tab;
      // A plan/analysis still running when the page left: run it again.
      if (res == null && (track != null || points.length >= 2)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _recompute();
        });
      }
    }
    _loadPresets();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // RoutePlannerPage fitKey is `${fitKey}-${active}`: refit the map when
    // the kept-alive tab (HikeHub IndexedStack) becomes visible again.
    final visible = Visibility.of(context);
    if (visible && !_visible) fitKey++;
    _visible = visible;
    if (!_named) {
      _named = true;
      nameCtl.text = context.t('새 경로');
    }
  }

  @override
  void dispose() {
    _memory.draft = (
      name: nameCtl.text,
      mode: mode,
      color: color,
      hist: hist,
      track: track,
      res: loading ? null : res,
      profView: profView,
      tab: tab,
    );
    _planTimer?.cancel();
    _searchTimer?.cancel();
    _msgTimer?.cancel();
    nameCtl.dispose();
    searchCtl.dispose();
    super.dispose();
  }

  Future<void> _loadPresets() async {
    try {
      final d = await api.get('/route/presets');
      if (!mounted) return;
      setState(() {
        presets = [
          for (final m in (d is List ? d : const []))
            if (m is Map) PresetItem(Map<String, dynamic>.from(m)),
        ];
      });
    } catch (_) {}
  }

  // ── route computation ───────────────────────────────────────────────
  void _recompute() {
    _planTimer?.cancel();
    final g = ++_gen;
    final t = track;
    if (t != null) {
      _analyze(t, g);
      return;
    }
    if (points.length < 2) {
      setState(() {
        res = null;
        error = null;
        loading = false;
      });
      return;
    }
    final pts = points;
    final m = mode;
    _planTimer = Timer(const Duration(milliseconds: 500), () async {
      setState(() {
        loading = true;
        error = null;
      });
      try {
        final r = await api.post('/route/plan', {
          'points': pairsJson(pts),
          'mode': m.name,
        });
        if (!mounted || g != _gen) return;
        setState(() => res = RouteResult(Map<String, dynamic>.from(r as Map)));
      } on ApiException catch (e) {
        if (mounted && g == _gen) setState(() => error = e.message);
      } finally {
        if (mounted && g == _gen) setState(() => loading = false);
      }
    });
  }

  Future<void> _analyze(List<Pair> coords, int g) async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await api.post('/route/analyze', {
        'coords': pairsJson(coords),
        'mode': mode == RpMode.line ? 'foot' : mode.name,
      });
      if (!mounted || g != _gen) return;
      setState(() => res = RouteResult(Map<String, dynamic>.from(r as Map)));
    } on ApiException catch (e) {
      if (mounted && g == _gen) setState(() => error = e.message);
    } finally {
      if (mounted && g == _gen) setState(() => loading = false);
    }
  }

  void update(VoidCallback f) => setState(f);

  void _setHist(History h) {
    setState(() => hist = h);
    _recompute();
  }

  void commit(List<Pair> next) => _setHist(hist.commit(next));

  void flash(String m) {
    _msgTimer?.cancel();
    setState(() => msg = m);
    _msgTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted) setState(() => msg = null);
    });
  }

  /// 지도 탭 — 지점 추가 (60개까지; 61번째는 막고 알린다).
  void onMapTap(Pair p) {
    if (!editable) return;
    final next = addPoint(points, p);
    if (next == null) {
      // Korean key; translated once (with {n}) where the error renders.
      setState(() => error = maxPointsKey);
      return;
    }
    commit(next);
  }

  void clearAll() {
    _gen++;
    _planTimer?.cancel();
    setState(() {
      track = null;
      res = null;
      hl = null;
      error = null;
      loading = false;
      hist = History.empty;
      nameCtl.text = context.t('새 경로');
    });
  }

  void loadTrack(List<Pair> coords, String name, [RpMode md = RpMode.foot]) {
    setState(() {
      hist = History.empty;
      hl = null;
      mode = md;
      nameCtl.text = name;
      track = coords;
      fitKey++;
    });
    _recompute();
  }

  void reverse() {
    if (track != null) {
      setState(() {
        track = reversed(track!);
        hl = null;
      });
      _recompute();
    } else {
      setState(() => hl = null);
      commit(reversed(points));
    }
  }

  void doOutAndBack() {
    if (track != null) {
      setState(() {
        track = outAndBack(track!);
        hl = null;
      });
      _recompute();
    } else if (points.length >= 2) {
      setState(() => hl = null);
      commit(outAndBack(points));
    }
  }

  Future<void> loadPreset(String id) async {
    if (id.isEmpty) return;
    try {
      final p = Map<String, dynamic>.from(
        await api.get('/route/presets/$id') as Map,
      );
      if (!mounted) return;
      final coords = [
        for (final c in (p['coords'] is List ? p['coords'] as List : const []))
          if (c is List && c.length >= 2 && c[0] is num && c[1] is num)
            (lat: (c[0] as num).toDouble(), lon: (c[1] as num).toDouble()),
      ];
      loadTrack(
        coords,
        translatePublicText(context.translator.fn, '${p['name'] ?? ''}'),
        RpMode.parse(p['mode']) ?? RpMode.foot,
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  void loadPlanDay(int di) {
    final days = widget.lastPlan?.days ?? const <PlanDay>[];
    if (di >= days.length) return;
    final d = days[di];
    final pts = planDayPoints(d);
    _gen++;
    setState(() {
      track = null;
      hl = null;
      mode = RpMode.car; // 버스 여행도 도로 경로로 그린다
      nameCtl.text = context.t('Day {n} 일정 동선 ({date})', {
        'n': d.day,
        'date': d.date,
      });
      hist = History(now: pts);
      fitKey++;
    });
    _recompute();
  }

  Future<({String text, String name})?> _pickGpx() async {
    if (debugPickGpx != null) return debugPickGpx!();
    PlatformFile? f;
    try {
      f = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['gpx'],
      );
    } catch (_) {
      f = await FilePicker.pickFile();
    }
    if (f == null) return null;
    final bytes = await f.readAsBytes();
    return (text: utf8.decode(bytes, allowMalformed: true), name: f.name);
  }

  Future<void> importGpx() async {
    try {
      final f = await _pickGpx();
      if (f == null || !mounted) return;
      final g = parseGpx(f.text);
      final fallback = f.name.replaceAll(
        RegExp(r'\.gpx$', caseSensitive: false),
        '',
      );
      loadTrack(g.coords, g.name ?? fallback, RpMode.foot);
      flash(
        context.t('GPX {n}개 좌표를 불러왔습니다', {'n': thousands(g.coords.length)}),
      );
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'GPX 파일을 읽지 못했습니다');
    }
  }

  Future<void> exportGpx() async {
    final r = res;
    if (r == null || r.profile.isEmpty) return;
    final name = nameCtl.text;
    final gpx = buildGpx(name, r.profile, r.cues);
    final file = gpxFileName(name);
    if (debugShareFile != null) return debugShareFile!(file, gpx);
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(gpx)),
            mimeType: 'application/gpx+xml',
            name: file,
          ),
        ],
        fileNameOverrides: [file],
        title: name,
      ),
    );
  }

  String _summary(RouteStats st) => context
      .t('거리 {d}km · 획득 고도 {gain}m · 하강 {loss}m · 최대 경사 {grade}% · 예상 {est}', {
        'd': st.distanceKm,
        'gain': st.gainM,
        'loss': st.lossM,
        'grade': st.maxGrade,
        'est': fmtMin(st.estMin),
      });

  Future<void> shareCues() async {
    final r = res;
    if (r == null) return;
    final text = cueSheetText(
      name: context.t('{name} 큐시트', {'name': nameCtl.text}),
      summary: _summary(r.stats),
      cues: r.cues,
      t: (s) => context.t(s),
    );
    if (debugShareText != null) return debugShareText!(text);
    await SharePlus.instance.share(
      ShareParams(text: text, title: nameCtl.text),
    );
  }

  Future<void> save() async {
    final r = res;
    if (r == null) return;
    await ref
        .read(savedRoutesProvider)
        .save(
          name: nameCtl.text,
          mode: mode,
          color: colorHex(color),
          points: track != null ? null : points,
          track: track,
          stats: r.stats.raw,
        );
    if (mounted) flash(context.t('경로를 저장했습니다'));
  }

  void loadSaved(SavedRoute r) {
    _gen++;
    setState(() {
      color = parseHex(r.color) ?? color;
      mode = r.mode;
      nameCtl.text = r.name;
      hl = null;
      if (r.track != null) {
        hist = History.empty;
        track = r.track;
      } else {
        track = null;
        hist = History(now: r.points ?? const []);
      }
      fitKey++;
    });
    _recompute();
  }

  void onSearch(String q) {
    _searchTimer?.cancel();
    if (q.trim().isEmpty) {
      setState(() => hits = []);
      return;
    }
    _searchTimer = Timer(const Duration(milliseconds: 300), () async {
      try {
        final d = await api.get('/search', query: {'q': q.trim()});
        if (!mounted) return;
        setState(() {
          hits = [
            for (final m in (d is List ? d : const []))
              if (m is Map && m['lat'] is num && m['lon'] is num)
                (
                  name: '${m['name'] ?? ''}',
                  lat: (m['lat'] as num).toDouble(),
                  lon: (m['lon'] as num).toDouble(),
                ),
          ];
        });
      } catch (_) {
        if (mounted) setState(() => hits = []);
      }
    });
  }

  void _focus(Pair p) => setState(
    () => focus = (at: p, nonce: DateTime.now().microsecondsSinceEpoch),
  );

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final w = MediaQuery.sizeOf(context).width;
    final lg = w >= 1024, sm = w >= 640;
    final saved = ref.watch(savedRoutesProvider).items;

    final head = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.start,
      spacing: 16,
      runSpacing: 8,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 768),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(context.t('코스 그리기'), style: UiText.sectionTitle(k)),
              ),
              const SizedBox(height: 4),
              Text(
                context.t(
                  '지도를 클릭해 걷거나 자전거로 갈 코스를 그리면 도로를 따라 이어지고, 거리·고도·경사·오르막 구간·길 안내(턴바이턴)를 바로 계산합니다. 한라산 탐방로·올레 코스·내 일정 동선도 불러올 수 있습니다.',
                ),
                style: UiText.desc(k),
              ),
            ],
          ),
        ),
        if (msg != null) OreumBadge(msg!, tone: BadgeTone.green),
      ],
    );

    final aside = _Aside(page: this, saved: saved);
    final main = _Main(page: this, sm: sm);
    return PageScroll(
      padding: const EdgeInsets.only(top: 32, bottom: 48),
      children: [
        head,
        const SizedBox(height: 20),
        if (lg)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 300, child: aside),
              const SizedBox(width: 20),
              Expanded(child: main),
            ],
          )
        else ...[
          aside,
          const SizedBox(height: 20),
          main,
        ],
      ],
    );
  }
}

/// A wrapping segment / chip cell (SEG_CELL).
class _Cell extends StatelessWidget {
  const _Cell({
    required this.label,
    required this.on,
    required this.onTap,
    this.chip = false,
    this.tooltip,
  });
  final String label;
  final bool on;
  final VoidCallback onTap;
  final bool chip;
  final String? tooltip;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final cell = Pressable(
      onTap: onTap,
      selected: on,
      borderRadius: BorderRadius.circular(12),
      builder: (_, s) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: chip
              ? (on ? k.primaryWeak : (s.hovered ? k.line : k.fill))
              : (on ? k.surface : Colors.transparent),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: chip
                ? (on ? k.primary : Colors.transparent)
                : (on ? k.line : Colors.transparent),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: OreumType.label
              .weight(on ? FontWeight.w600 : FontWeight.w500)
              .copyWith(
                height: 1.25,
                color: chip
                    ? (on ? k.primaryStrong : k.fg)
                    : (on ? k.fg : k.fgMuted),
              ),
        ),
      ),
    );
    return tooltip == null ? cell : Tooltip(message: tooltip!, child: cell);
  }
}

class SegTabs<T> extends StatelessWidget {
  const SegTabs({
    super.key,
    required this.value,
    required this.onChanged,
    required this.tabs,
  });
  final T value;
  final ValueChanged<T> onChanged;
  final List<(T, String)> tabs;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < tabs.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: _Cell(
                  label: tabs[i].$2,
                  on: tabs[i].$1 == value,
                  onTap: () => onChanged(tabs[i].$1),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.icon, this.text);
  final String icon, text;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Row(
      children: [
        OreumIcon(icon, size: 16, color: k.fgSubtle),
        const SizedBox(width: 6),
        Text(
          text,
          style: OreumType.label.weight(FontWeight.w700).copyWith(color: k.fg),
        ),
      ],
    );
  }
}

class _Aside extends StatelessWidget {
  const _Aside({required this.page, required this.saved});
  final RoutePlannerPageState page;
  final List<SavedRoute> saved;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final tr = context.translator;
    final p = page;
    final hasRes = p.res != null;
    final caption = OreumType.caption.copyWith(color: k.fgSubtle);
    Widget btn(
      String label,
      VoidCallback? on, {
      ButtonVariant v = ButtonVariant.secondary,
    }) => OreumButton(
      size: ButtonSize.sm,
      variant: v,
      block: true,
      onPressed: on,
      child: Text(label, textAlign: TextAlign.center),
    );
    final grouped = groupPresets(p.presets);
    final sections = <Widget>[
      Gap(
        children: [
          OreumInput(label: context.t('코스 이름'), controller: p.nameCtl),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FieldLabel(context.t('경로 방식')),
              GridCols(
                cols: 2,
                gap: 6,
                children: [
                  for (final m in RpMode.values)
                    _Cell(
                      chip: true,
                      label: context.t(m.label),
                      tooltip: context.t(m.desc),
                      on: p.mode == m,
                      onTap: () {
                        p.update(() => p.mode = m);
                        p._recompute();
                      },
                    ),
                ],
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FieldLabel(context.t('경로 색상')),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final c in rpColors)
                    Semantics(
                      button: true,
                      selected: p.color == c,
                      label: context.t('색상 {c}', {'c': colorHex(c)}),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => p.update(() => p.color = c),
                        child: Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: p.color == c
                                ? Border.all(color: k.fg, width: 2)
                                : null,
                          ),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: Border.all(color: k.line),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          GridCols(
            cols: 3,
            gap: 6,
            children: [
              btn(
                context.t('↶ 되돌리기'),
                p.hist.canUndo && p.editable
                    ? () => p._setHist(p.hist.undo())
                    : null,
              ),
              btn(
                context.t('↷ 다시'),
                p.hist.canRedo && p.editable
                    ? () => p._setHist(p.hist.redo())
                    : null,
              ),
              btn(context.t('🗑 지우기'), p.clearAll),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: btn(context.t('⇄ 뒤집기'), hasRes ? p.reverse : null),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: btn(
                  context.t('↔ 왕복(Out & Back)'),
                  hasRes ? p.doOutAndBack : null,
                ),
              ),
            ],
          ),
          if (!p.editable)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: k.warningWeak,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                context.t('불러온 코스는 지점 편집이 잠겨 있습니다. 새로 그리려면 "지우기"를 누르세요.'),
                style: OreumType.caption.copyWith(color: k.warning),
              ),
            )
          else
            Text(
              context.t('지도 클릭: 지점 추가 · 지점 드래그: 이동 · 우클릭: 삭제'),
              style: caption,
            ),
        ],
      ),
      Gap(
        gap: 12,
        children: [
          _GroupTitle('download', context.t('불러오기')),
          OreumSelect<String>(
            value: '',
            options: [
              SelectOption('', context.t('단계별 코스 선택')),
              for (final e in grouped.entries)
                for (final x in e.value)
                  SelectOption(
                    x.id,
                    translatePublicText(tr.fn, x.name),
                    group: context.t(e.key),
                  ),
            ],
            onChanged: (v) => p.loadPreset(v),
          ),
          if (p.widget.lastPlan != null)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < p.widget.lastPlan!.days.length; i++)
                  OreumButton(
                    size: ButtonSize.sm,
                    variant: ButtonVariant.secondary,
                    onPressed: () => p.loadPlanDay(i),
                    child: Text(
                      context.t('일정 Day {n} 동선', {
                        'n': p.widget.lastPlan!.days[i].day,
                      }),
                    ),
                  ),
              ],
            )
          else
            Text(
              context.t('"등반 플래너"에서 일정을 만들면 그날 동선을 불러올 수 있습니다.'),
              style: caption,
            ),
          OreumButton(
            size: ButtonSize.sm,
            variant: ButtonVariant.outline,
            block: true,
            onPressed: p.importGpx,
            child: Text(context.t('⬆ GPX 파일 가져오기')),
          ),
        ],
      ),
      Gap(
        gap: 12,
        children: [
          _GroupTitle('search', context.t('장소 검색')),
          SearchField(
            controller: p.searchCtl,
            onChanged: p.onSearch,
            semanticLabel: context.t('장소 검색'),
            hint: context.t('예: 성산일출봉, 협재'),
          ),
          if (p.hits.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 192),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: k.line),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: p.hits.length,
                  separatorBuilder: (_, _) => Divider(height: 1, color: k.line),
                  itemBuilder: (_, i) {
                    final h = p.hits[i];
                    return ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () => p._focus((lat: h.lat, lon: h.lon)),
                                child: Text(
                                  h.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: OreumType.label.copyWith(color: k.fg),
                                ),
                              ),
                            ),
                            if (p.editable)
                              InkWell(
                                onTap: () {
                                  p.onMapTap((lat: h.lat, lon: h.lon));
                                  p._focus((lat: h.lat, lon: h.lon));
                                },
                                child: Text(
                                  context.t('+ 경로에'),
                                  style: OreumType.caption
                                      .weight(FontWeight.w600)
                                      .copyWith(color: k.textPrimary),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
      Gap(
        gap: 12,
        children: [
          _GroupTitle('bookmark', context.t('내 경로')),
          GridCols(
            cols: 3,
            gap: 6,
            children: [
              OreumButton(
                size: ButtonSize.sm,
                block: true,
                onPressed: hasRes ? p.save : null,
                child: Text(context.t('저장')),
              ),
              OreumButton(
                size: ButtonSize.sm,
                variant: ButtonVariant.secondary,
                block: true,
                trailingIcon: 'download',
                onPressed: hasRes ? p.exportGpx : null,
                child: const Text('GPX'),
              ),
              OreumButton(
                size: ButtonSize.sm,
                variant: ButtonVariant.secondary,
                block: true,
                trailingIcon: 'share',
                onPressed: hasRes ? p.shareCues : null,
                child: Text(context.t('큐시트')),
              ),
            ],
          ),
          if (saved.isEmpty)
            Text(context.t('저장한 경로가 없습니다'), style: caption)
          else
            ListCard(
              children: [
                for (final r in saved)
                  Padding(
                    padding: const EdgeInsets.only(left: 12, right: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => p.loadSaved(r),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 40),
                              child: Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: parseHex(r.color) ?? k.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(text: r.name),
                                          if (r.distanceKm != null)
                                            TextSpan(
                                              text: ' · ${r.distanceKm}km',
                                              style: TextStyle(
                                                color: k.fgSubtle,
                                              ),
                                            ),
                                        ],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: OreumType.label.copyWith(
                                        color: k.fg,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        OreumIconButton(
                          icon: 'x',
                          small: true,
                          label: context.t('{name} 삭제', {'name': r.name}),
                          onPressed: () =>
                              p.ref.read(savedRoutesProvider).remove(r.id),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    ];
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
          for (var i = 0; i < sections.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: k.line),
            Padding(padding: const EdgeInsets.all(16), child: sections[i]),
          ],
        ],
      ),
    );
  }
}

class _Main extends StatelessWidget {
  const _Main({required this.page, required this.sm});
  final RoutePlannerPageState page;
  final bool sm;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final p = page;
    final r = p.res;
    final st = r?.stats;
    final caption = OreumType.caption.copyWith(color: k.fgSubtle);
    final hoverPt = p.hover != null && r != null && p.hover! < r.profile.length
        ? (lat: r.profile[p.hover!].lat, lon: r.profile[p.hover!].lon)
        : null;
    List<Pair> segCoords(Segment s) => r == null
        ? const []
        : [
            for (var i = s.startIdx; i <= s.endIdx && i < r.profile.length; i++)
              (lat: r.profile[i].lat, lon: r.profile[i].lon),
          ];
    final segList = r == null
        ? const <Segment>[]
        : (p.tab == SegTab.climbs ? r.climbs : r.descents);
    final line = r != null && r.line.isNotEmpty
        ? r.line
        : p.track ?? (p.points.isNotEmpty ? p.points : null);

    Widget tabBody;
    if (r == null) {
      tabBody = Padding(
        padding: const EdgeInsets.all(16),
        child: Text(context.t('경로를 만들면 표시됩니다.'), style: caption),
      );
    } else if (p.tab == SegTab.cues) {
      tabBody = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < r.cues.length; i++) ...[
            if (i > 0) Divider(height: 1, color: k.line),
            ListRow(
              onTap: r.cues[i].lat == null
                  ? null
                  : () => p._focus((lat: r.cues[i].lat!, lon: r.cues[i].lon!)),
              children: [
                SizedBox(
                  width: 64,
                  child: Text(
                    '${r.cues[i].km} km',
                    style: caption.copyWith(fontFeatures: tabular),
                  ),
                ),
                Expanded(
                  child: Text(
                    r.cues[i].text,
                    style: OreumType.label.copyWith(color: k.fg),
                  ),
                ),
                if (r.cues[i].nextM != null)
                  Text(
                    distLabel(r.cues[i].nextM!),
                    style: caption.copyWith(fontFeatures: tabular),
                  ),
              ],
            ),
          ],
        ],
      );
    } else if (segList.isEmpty) {
      tabBody = Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          context.t(
            p.tab == SegTab.climbs
                ? '30m 이상·평균 2% 이상 오르막이 없습니다.'
                : '30m 이상·평균 2% 이상 내리막이 없습니다.',
          ),
          style: caption,
        ),
      );
    } else {
      tabBody = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < segList.length; i++) ...[
            if (i > 0) Divider(height: 1, color: k.line),
            Container(
              color: p.hl != null && p.hl!.startIdx == segList[i].startIdx
                  ? k.primaryWeak
                  : null,
              child: ListRow(
                onTap: () => p.update(
                  () => p.hl =
                      p.hl != null && p.hl!.startIdx == segList[i].startIdx
                      ? null
                      : segList[i],
                ),
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${segList[i].lengthKm} km',
                          style: OreumType.label
                              .weight(FontWeight.w700)
                              .copyWith(color: k.fg, fontFeatures: tabular),
                        ),
                        Text(
                          '${p.tab == SegTab.climbs ? '+' : '−'}${segList[i].elevM} m',
                          style: OreumType.label.copyWith(
                            color: k.fgMuted,
                            fontFeatures: tabular,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: gradeColor(segList[i].avgGrade),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              context.t('평균 {g}%', {'g': segList[i].avgGrade}),
                              style: OreumType.label
                                  .weight(FontWeight.w600)
                                  .copyWith(color: k.fg),
                            ),
                          ],
                        ),
                        Text(
                          context.t('{from}~{to} km 지점', {
                            'from': segList[i].fromKm,
                            'to': segList[i].toKm,
                          }),
                          style: caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    }

    String v(String Function(RouteStats) f) => st == null ? '-' : f(st);
    return Gap(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LineGrid(
              cols: sm ? 6 : 3,
              children: [
                ChStat(
                  label: context.t('거리'),
                  value: v((s) => '${s.distanceKm} km'),
                ),
                ChStat(
                  label: context.t('획득 고도'),
                  value: v((s) => '${thousands(s.gainM)} m'),
                ),
                ChStat(
                  label: context.t('하강 고도'),
                  value: v((s) => '${thousands(s.lossM)} m'),
                ),
                ChStat(
                  label: context.t('최대 경사'),
                  value: v((s) => '${s.maxGrade}%'),
                ),
                ChStat(
                  label: context.t('최소 경사'),
                  value: v((s) => '${s.minGrade}%'),
                ),
                ChStat(
                  label: context.t('예상 시간'),
                  value: v((s) => fmtMin(s.estMin)),
                  sub: context.t(p.mode.label),
                ),
              ],
            ),
            if (st != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  context.t(
                    '해발 {min}~{max}m · 고도: Copernicus GLO-30 DSM(약 60m 격자) · 경로: OpenStreetMap 기반 라우팅',
                    {'min': st.minEle, 'max': st.maxEle},
                  ),
                  style: caption,
                ),
              ),
            if (p.loading)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    const Spinner(size: 12),
                    const SizedBox(width: 8),
                    Text(context.t('경로·고도 계산 중…'), style: caption),
                  ],
                ),
              ),
            if (p.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OreumIcon('alert', size: 16, color: k.danger),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          context.t(
                            p.error!,
                            p.error == maxPointsKey
                                ? {'n': maxControlPoints}
                                : null,
                          ),
                          style: OreumType.caption.copyWith(color: k.danger),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        Container(
          height: 460,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: k.line),
          ),
          child: PlannerMap(
            points: p.points,
            line: line,
            color: p.color,
            editable: p.editable,
            hoverPt: hoverPt,
            highlight: p.hl == null
                ? null
                : (coords: segCoords(p.hl!), dir: p.hl!.dir),
            focus: p.focus,
            fitKey: '${p.fitKey}',
            onAdd: p.onMapTap,
            onMove: (i, q) => p.commit([
              for (var j = 0; j < p.points.length; j++)
                j == i ? q : p.points[j],
            ]),
            onRemove: (i) => p.commit([
              for (var j = 0; j < p.points.length; j++)
                if (j != i) p.points[j],
            ]),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: k.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: k.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: sm ? 224 : double.infinity,
                    child: SegTabs<ProfileView>(
                      value: p.profView,
                      onChanged: (x) => p.update(() => p.profView = x),
                      tabs: [
                        (ProfileView.ele, context.t('고도')),
                        (ProfileView.grade, context.t('경사')),
                      ],
                    ),
                  ),
                  if (p.profView == ProfileView.grade)
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final (l, c) in gradeLegend)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: c,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                context.t(l),
                                style: OreumType.micro.copyWith(
                                  color: k.fgMuted,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  if (st != null)
                    Text(
                      '${st.distanceKm} km · +${st.gainM} m / −${st.lossM} m',
                      style: caption.copyWith(fontFeatures: tabular),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 176,
                child: ElevationProfile(
                  profile: r?.profile,
                  stats: st,
                  view: p.profView,
                  highlight: p.hl,
                  onHover: (i) => p.update(() => p.hover = i),
                ),
              ),
            ],
          ),
        ),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: k.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: k.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: SegTabs<SegTab>(
                  value: p.tab,
                  onChanged: (x) => p.update(() => p.tab = x),
                  tabs: [
                    (
                      SegTab.climbs,
                      context.t('⛰ 오르막 {n}', {'n': r?.climbs.length ?? 0}),
                    ),
                    (
                      SegTab.descents,
                      context.t('⬇ 내리막 {n}', {'n': r?.descents.length ?? 0}),
                    ),
                    (
                      SegTab.cues,
                      context.t('🧭 큐시트 {n}', {'n': r?.cues.length ?? 0}),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: k.line),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 256),
                child: SingleChildScrollView(child: tabBody),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
