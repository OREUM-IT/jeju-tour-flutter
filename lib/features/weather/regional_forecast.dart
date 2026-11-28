import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../models/weather.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/wx_credit_widget.dart';
import 'home_weather_regions.dart';
import 'local_weather.dart';

/// schedule.ts wxLabel — WMO code → Korean label (i18n key).
String wxLabel(int? code) {
  if (code == null) return '예보';
  if (code == 0) return '맑음';
  if (code <= 2) return '구름 조금';
  if (code == 3) return '흐림';
  if (code <= 48) return '안개';
  if (code <= 57) return '이슬비';
  if (code <= 67) return '비';
  if (code <= 77) return '눈';
  if (code <= 82) return '소나기';
  if (code <= 86) return '소낙눈';
  return '뇌우';
}

/// The region's daily forecast for [date] (summit or zone).
DayWx? regionalDaily(
  WeatherData? data,
  HomeWeatherRegion? region,
  String date,
) {
  if (region == null || data == null) return null;
  return region.forecastKey == 'summit'
      ? data.summit[date]
      : data.zones[region.forecastKey]?[date];
}

String _time(String? s) {
  final m = s == null ? null : RegExp(r'(?:T|^)(\d{2}:\d{2})').firstMatch(s);
  return m?[1] ?? '–';
}

/// Daily blue / red (text-blue-700 · text-rose-600, dark #93c5fd · #fda4af).
Color minColor(OreumTokens k) =>
    k.isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8);
Color maxColor(OreumTokens k) =>
    k.isDark ? const Color(0xFFFDA4AF) : const Color(0xFFE11D48);

/// RegionalForecast.tsx — one region's daily forecast in the detail.
class RegionalForecast extends StatelessWidget {
  const RegionalForecast({
    super.key,
    required this.region,
    required this.date,
    required this.weather,
    required this.loading,
    required this.error,
    required this.onRetry,
  });
  final HomeWeatherRegion region;
  final String date;
  final DayWx? weather;
  final bool loading;
  final bool error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final w = weather;
    // Mid-range-only days: rain, wind, gust and snow are server zeros.
    final missing = w != null && w.amountsMissing;
    final muted = OreumType.micro.copyWith(color: k.fgMuted);
    final summit = region.forecastKey == 'summit';
    return Semantics(
      container: true,
      label: t('선택 날짜 예보'),
      child: Container(
        padding: const EdgeInsets.only(top: 14, bottom: 16),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: k.line)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  '${dateLabel(date, context.appLocale)} · ${t('일별 예보')}',
                  style: OreumType.label
                      .weight(FontWeight.w700)
                      .copyWith(color: k.fg),
                ),
                Text(t(region.forecastName), style: muted),
              ],
            ),
            if (w != null) ...[
              const SizedBox(height: 12),
              Text(
                t(wxLabel(w.code)),
                style: OreumType.label
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fg),
              ),
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                  style: OreumType.caption.copyWith(color: k.fg),
                  children: [
                    TextSpan(text: '${t('최저')} '),
                    TextSpan(
                      text: '${reading(w.tmin, 0)}℃',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: minColor(k),
                      ),
                    ),
                    TextSpan(text: ' · ${t('최고')} '),
                    TextSpan(
                      text: '${reading(w.tmax, 0)}℃',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: maxColor(k),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              DefGrid(
                items: [
                  (t('강수확률'), '${reading(w.prob, 0)}%'),
                  (t('일 강수량'), '${reading(missing ? null : w.rain)} mm'),
                  (t('최대 풍속'), '${reading(missing ? null : w.wind)} m/s'),
                  (t('최대 돌풍'), '${reading(missing ? null : w.gust)} m/s'),
                  (t('적설'), '${reading(missing ? null : w.snow)} cm'),
                  (t('일출 / 일몰'), '${_time(w.sunrise)} / ${_time(w.sunset)}'),
                ],
              ),
              if (w.src != null && w.src!.isNotEmpty)
                WxCredit(
                  margin: const EdgeInsets.only(top: 12),
                  spec: specFromSrc(
                    [w.src],
                    summit: summit,
                    show: const [WxShown.rain, WxShown.gust, WxShown.snow],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text('${t('예보 출처')}: ${t('출처 정보 없음')}', style: muted),
                ),
            ] else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  loading ? t('불러오는 중…') : t('예보 없음'),
                  style: OreumType.caption.copyWith(color: k.fgMuted),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              t(
                summit
                    ? '한라산 일별 예보는 정상부 기준이며, 현재 관측은 윗세오름입니다.'
                    : '일별 예보는 해당 권역의 대표 예보입니다.',
              ),
              style: muted,
            ),
            if (error)
              Align(
                alignment: Alignment.centerLeft,
                child: LinkButton(label: t('예보 다시 불러오기'), onTap: onRetry),
              ),
          ],
        ),
      ),
    );
  }
}

/// `<dl class="grid grid-cols-2 gap-3 text-caption">`.
class DefGrid extends StatelessWidget {
  const DefGrid({super.key, required this.items});
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return LayoutBuilder(
      builder: (context, c) {
        final w = ((c.maxWidth - 12) / 2).floorToDouble();
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (label, value) in items)
              SizedBox(
                width: w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: OreumType.caption.copyWith(color: k.fgMuted),
                    ),
                    Text(
                      value,
                      style: OreumType.caption
                          .weight(FontWeight.w600)
                          .copyWith(
                            color: k.fg,
                            fontFeatures: const [FontFeature.tabularFigures()],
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

/// An underlined primary text button (min-h 40).
class LinkButton extends StatelessWidget {
  const LinkButton({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Align(
            widthFactor: 1,
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              style: OreumType.caption.copyWith(
                color: k.textPrimary,
                decoration: TextDecoration.underline,
                decorationColor: k.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
