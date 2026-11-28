/// 등반일 현장 정보 (client/features/plan/HikeField.tsx) — 탐방예약 잔여 ·
/// 실시간 탐방로 현황 · 버스 시간표 · 주차 · 구간 통과 시각 · 고도 프로파일.
library;

import 'package:flutter/material.dart';

import '../../../i18n/i18n.dart';
import '../../../models/json.dart';
import '../../../models/plan.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../widgets.dart';

/// ISO time → KST 'HH:MM'.
String kstHM(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return '';
  final k = d.toUtc().add(const Duration(hours: 9));
  return '${k.hour.toString().padLeft(2, '0')}:${k.minute.toString().padLeft(2, '0')}';
}

const resvStateLabel = {
  'open': '예약 가능',
  'full': '예약 마감',
  'closed': '예약 불가',
  'today': '당일',
  'past': '지난 날짜',
  'notopen': '예약 오픈 전',
};
const resvStatusUrl = 'https://visithalla.jeju.go.kr/reservation/status.do';

String _md(String date) =>
    date.length >= 10 ? date.substring(5).replaceFirst('-', '/') : date;

class HikeField extends StatelessWidget {
  const HikeField({super.key, required this.f});
  final HikeFieldInfo f;

  static bool hasContent(HikeFieldInfo f) =>
      f.reservation != null ||
      f.reservationError != null ||
      f.status != null ||
      f.bus != null ||
      f.parking != null ||
      f.sections.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    if (!hasContent(f)) return const SizedBox.shrink();
    final k = context.tokens;
    final t = context.translator.fn;
    final r = f.reservation, re = f.reservationError, st = f.status;
    final bus = f.bus, park = f.parking;
    final up = f.sections.where((s) => s['dir'] == 'up').toList();
    final down = f.sections.where((s) => s['dir'] == 'down').toList();
    final cap = OreumType.caption.copyWith(color: k.fgMuted);
    final subtle = OreumType.caption.copyWith(color: k.fgSubtle);
    final micro = OreumType.micro.copyWith(color: k.fgSubtle);
    Color stateTone(String s) => s == 'open'
        ? k.success
        : s == 'notopen'
        ? k.warning
        : k.danger;

    final rows = <Widget>[
      Container(
        color: k.fillWeak,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          t('현장 확인'),
          style: OreumType.caption
              .weight(FontWeight.w700)
              .copyWith(color: k.fg),
        ),
      ),
    ];

    if (r != null) {
      final state = asString(r['state']);
      final remain = asIntOrNull(r['remain']);
      final capacity = asIntOrNull(r['capacity']);
      final other = asMapOrNull(r['other']);
      final otherState = asString(other?['state']);
      final otherRemain = asIntOrNull(other?['remain']);
      rows.add(
        _Row(
          icon: 'calendar',
          child: HikeLinkedText(
            (_, link) => TextSpan(
              style: cap,
              children: [
                TextSpan(
                  text:
                      '${t('탐방예약')} · ${t(asString(r['trail']))} ${_md(asString(r['date']))}: ',
                ),
                TextSpan(
                  text:
                      '${t(resvStateLabel[state] ?? state)}${state == 'open' && remain != null ? ' · ${t('잔여 {n}명', {'n': grouped(remain)})}${capacity != null && capacity > 0 ? ' / ${grouped(capacity)}' : ''}' : ''}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: stateTone(state),
                  ),
                ),
                if (state == 'notopen')
                  TextSpan(
                    text: ' · ${t('오픈 일정은 예약시스템 공지에서 확인하세요')}',
                    style: subtle,
                  ),
                if (other != null)
                  TextSpan(
                    text:
                        ' · ${t(asString(other['trail']))} ${t(resvStateLabel[otherState] ?? otherState)}${otherRemain != null && otherState == 'open' ? ' ${grouped(otherRemain)}' : ''}',
                    style: subtle,
                  ),
                TextSpan(
                  text:
                      ' · ${t('조회 {hm}', {'hm': kstHM(asString(r['checkedAt']))})} · ',
                  style: subtle,
                ),
                link(
                  t('예약시스템'),
                  () => hikeOpenUrl(resvStatusUrl),
                  color: k.textPrimary,
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (r == null && re != null) {
      rows.add(
        _Row(
          icon: 'calendar',
          tooltip: translatePublicText(t, asString(re['error'])),
          child: HikeLinkedText(
            (_, link) => TextSpan(
              style: cap,
              children: [
                TextSpan(
                  text:
                      '${t('탐방예약')} · ${t(asString(re['trail']))} ${_md(asString(re['date']))}: ',
                ),
                TextSpan(
                  text: t('예약 현황을 확인하지 못했습니다'),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: k.warning,
                  ),
                ),
                TextSpan(text: ' · ${t('예약시스템에서 직접 확인하세요')} · ', style: subtle),
                link(
                  t('예약시스템'),
                  () => hikeOpenUrl(resvStatusUrl),
                  color: k.textPrimary,
                ),
              ],
            ),
          ),
        ),
      );
    }
    final trails = asMaps(st?['trails']);
    if (st != null && trails.isNotEmpty) {
      rows.add(
        _Row(
          icon: 'hike',
          child: Text.rich(
            TextSpan(
              style: cap,
              children: [
                TextSpan(
                  text:
                      '${t('탐방로 현황')} (${_md(asString(st['date']))} ${kstHM(asString(st['checkedAt']))}): ',
                ),
                for (final x in trails)
                  TextSpan(
                    text:
                        '${t(asString(x['trail']))} ${t(asString(x['status']))} ',
                    style: TextStyle(
                      color: asBool(x['open']) ? k.success : k.danger,
                      fontWeight: asBool(x['open'])
                          ? FontWeight.w400
                          : FontWeight.w600,
                    ),
                  ),
                TextSpan(text: t('— 등반 당일 06시 재확인'), style: subtle),
              ],
            ),
          ),
        ),
      );
    }
    final go = asMapOrNull(bus?['go']);
    final back = asMaps(bus?['back']);
    if (go != null || (bus != null && back.isNotEmpty)) {
      rows.add(
        _Row(
          icon: 'bus',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (go != null) ...[
                Text(
                  '${t('{r}번 {from} {dep} 출발 → {stop} {arr} 도착', {'r': go['route'], 'from': withTranslation(t, asString(go['from'])), 'dep': go['dep'], 'stop': withTranslation(t, asString(go['stop'])), 'arr': go['arr']})}'
                  '${asInt(go['taxiMin']) > 0
                      ? ' → ${t('택시 약 {n}분', {'n': go['taxiMin']})}'
                      : asInt(go['walkMin']) > 5
                      ? ' → ${t('도보 약 {n}분', {'n': go['walkMin']})}'
                      : ''}',
                  style: cap,
                ),
                Text(
                  '${translatePublicText(t, asString(go['note']))}${asBool(go['early']) ? ' · ${t('계획보다 늦은 첫차에 맞춰 입산 시각을 조정했습니다')}' : ''}',
                  style: micro,
                ),
              ],
              if (back.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(top: go != null ? 4 : 0),
                  child: Text(
                    '${t('하산 후')}: ${back.map((b) => '${js(b['route'])} ${js(b['dep'])}→${withTranslation(t, asString(b['to']))}').join(' · ')}',
                    style: cap,
                  ),
                ),
            ],
          ),
        ),
      );
    }
    if (bus != null) {
      rows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(38, 8, 12, 8),
          child: Text(
            t('제주 버스정보시스템 노선별 시간표 (수집 {d})', {
              'd': asText(bus['generated']) ?? '-',
            }),
            style: micro,
          ),
        ),
      );
    }
    if (park != null) {
      final spaces = park['spaces'];
      final alt = asMapOrNull(park['alt']);
      rows.add(
        _Row(
          icon: 'car',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${spaces != null ? t('{trail} 주차장 {n}면', {'trail': t(asString(park['trail'])), 'n': spaces}) : t('{trail} 주차장', {'trail': t(asString(park['trail']))})} — ${translatePublicText(t, asString(park['note']))}',
                style: cap,
              ),
              if (asText(park['fee']) != null)
                Text(
                  '${t('주차료')}: ${translatePublicText(t, asString(park['fee']))}',
                  style: micro,
                ),
              if (alt != null)
                Text(
                  '${t('대체')}: ${t(asString(alt['name']))} (${translatePublicText(t, asString(alt['fee']))} ${js(alt['spaces'])}${t('면')}) · ${translatePublicText(t, asString(alt['bus']))}',
                  style: micro,
                ),
              if (asText(park['bus']) != null)
                Text(
                  translatePublicText(t, asString(park['bus'])),
                  style: micro,
                ),
              if (asText(park['enforcement']) != null)
                Text(
                  translatePublicText(t, asString(park['enforcement'])),
                  style: micro,
                ),
            ],
          ),
        ),
      );
    }
    if (up.isNotEmpty || down.isNotEmpty) {
      final head = OreumType.micro
          .weight(FontWeight.w600)
          .copyWith(color: k.fgSubtle);
      Widget cell(String s, TextStyle style) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(s, style: style),
      );
      rows.add(
        LayoutBuilder(
          builder: (context, box) => _scrollWide(
            box.maxWidth,
            300,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: Text(
                    t('구간 통과 시각 (공식 안내시간을 고도·경사로 배분)'),
                    style: OreumType.caption
                        .weight(FontWeight.w700)
                        .copyWith(color: k.fg),
                  ),
                ),
                Table(
                  defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
                  children: [
                    TableRow(
                      decoration: BoxDecoration(color: k.fillWeak),
                      children: [
                        cell(t('지점'), head),
                        cell(t('거리'), head),
                        cell(t('고도'), head),
                        cell(t('시각'), head),
                      ],
                    ),
                    for (final s in [...up, ...down])
                      () {
                        final style = OreumType.micro.copyWith(
                          color: s['dir'] == 'down' ? k.fgSubtle : k.fg,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        );
                        return TableRow(
                          decoration: BoxDecoration(
                            border: Border(top: BorderSide(color: k.line)),
                          ),
                          children: [
                            cell(
                              '${s['dir'] == 'up' ? '↑' : '↓'} ${t(asString(s['name']))}',
                              style,
                            ),
                            cell('${js(s['km'])}km', style),
                            cell(
                              s['elev'] != null ? '${js(s['elev'])}m' : '-',
                              style,
                            ),
                            cell(asString(s['time']), style),
                          ],
                        );
                      }(),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }
    final profile = f.profile;
    if (profile != null) {
      final downP = asMapOrNull(profile['down']);
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ElevationProfile(
                profile: profile,
                color: const Color(0xFFD9480F),
                label:
                    '${t(asString(profile['trail']))} ${js(profile['minElev'])}–${js(profile['maxElev'])}m',
              ),
              Text(
                t(
                  '{trail} 고도 {a}–{b}m · 오르막 누적 {g}m · {km}km (Copernicus DEM)',
                  {
                    'trail': t(asString(profile['trail'])),
                    'a': profile['minElev'],
                    'b': profile['maxElev'],
                    'g': profile['gain'],
                    'km': profile['km'],
                  },
                ),
                style: micro,
              ),
              if (downP != null) ...[
                ElevationProfile(
                  profile: downP,
                  color: const Color(0xFF1971C2),
                  label:
                      '${t(asString(downP['trail']))} ${js(downP['minElev'])}–${js(downP['maxElev'])}m',
                ),
                Text(
                  t('하산 {trail} {km}km', {
                    'trail': t(asString(downP['trail'])),
                    'km': downP['km'],
                  }),
                  style: micro,
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: k.line),
            rows[i],
          ],
        ],
      ),
    );
  }
}

Widget _scrollWide(double width, double minWidth, Widget child) {
  final w = width.isFinite ? width : minWidth;
  if (w >= minWidth) return SizedBox(width: w, child: child);
  return SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: SizedBox(width: minWidth, child: child),
  );
}

/// 현장 정보 한 줄 — 왼쪽 선 아이콘 + 내용.
class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.child, this.tooltip});
  final String icon;
  final Widget child;
  final String? tooltip;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    Widget row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: OreumIcon(icon, size: 16, color: k.fgSubtle),
          ),
          const SizedBox(width: 10),
          Expanded(child: child),
        ],
      ),
    );
    if (tooltip != null && tooltip!.isNotEmpty) {
      row = Tooltip(message: tooltip!, child: row);
    }
    return row;
  }
}

/// 고도 프로파일 — the [km, elev] points as a filled line (300 × 70).
class ElevationProfile extends StatelessWidget {
  const ElevationProfile({
    super.key,
    required this.profile,
    required this.color,
    required this.label,
  });
  final JsonMap profile;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: label,
    child: SizedBox(
      height: 64,
      width: double.infinity,
      child: CustomPaint(
        painter: _ProfilePainter([
          for (final q in asList(profile['pts']))
            if (q is List && q.length >= 2 && q[0] is num && q[1] is num)
              ((q[0] as num).toDouble(), (q[1] as num).toDouble()),
        ], color),
      ),
    ),
  );
}

class _ProfilePainter extends CustomPainter {
  _ProfilePainter(this.pts, this.color);
  final List<(double, double)> pts;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (pts.length < 2) return;
    const pad = 4.0;
    final xs = pts.map((p) => p.$1), ys = pts.map((p) => p.$2);
    final x0 = xs.reduce((a, b) => a < b ? a : b);
    final x1 = xs.reduce((a, b) => a > b ? a : b);
    final y0 = ys.reduce((a, b) => a < b ? a : b);
    final y1 = ys.reduce((a, b) => a > b ? a : b);
    double sx(double x) =>
        pad +
        ((x - x0) / ((x1 - x0) == 0 ? 1 : (x1 - x0))) * (size.width - pad * 2);
    double sy(double y) =>
        size.height -
        pad -
        ((y - y0) / ((y1 - y0) == 0 ? 1 : (y1 - y0))) * (size.height - pad * 2);
    final line = Path();
    for (var i = 0; i < pts.length; i++) {
      final p = Offset(sx(pts[i].$1), sy(pts[i].$2));
      i == 0 ? line.moveTo(p.dx, p.dy) : line.lineTo(p.dx, p.dy);
    }
    final area = Path.from(line)
      ..lineTo(sx(x1), size.height - pad)
      ..lineTo(sx(x0), size.height - pad)
      ..close();
    canvas.drawPath(area, Paint()..color = color.withValues(alpha: .15));
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_ProfilePainter old) =>
      old.pts != pts || old.color != color;
}
