/// 일차 날씨 칩 (client/features/plan/WeatherChips.tsx) — 정상부 · 해안 ·
/// 일출·일몰 + the KMA attribution line (정상부 / 해안 credited apart).
library;

import 'package:flutter/material.dart';

import '../../../i18n/i18n.dart';
import '../../../models/plan.dart';
import '../../../models/weather.dart';
import '../../../theme/tokens.dart';
import '../../../ui/containers.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/wx_credit_widget.dart';
import '../widgets.dart';

/// levelTone (lib/format.ts).
BadgeTone levelTone(SummitLevel? lv) => switch (lv) {
  SummitLevel.good => BadgeTone.green,
  SummitLevel.caution => BadgeTone.amber,
  SummitLevel.bad => BadgeTone.red,
  _ => BadgeTone.slate,
};

/// 예보 출처 표시 이름 (SRC_NAME).
const wxSrcName = {
  'kma': '기상청 단기예보',
  'kma-mid': '기상청 중기예보',
  'kma-mountain': '기상청 산악예보',
  'aws-bias': '산지 AWS 보정',
  'openweathermap': 'OWM',
  'open-meteo': 'Open-Meteo',
};

String wxSrcLabel(String? src, Translate t) => src == null || src.isEmpty
    ? '-'
    : src.split('+').map((x) => t(wxSrcName[x] ?? x)).join(' + ');

class WeatherChips extends StatelessWidget {
  const WeatherChips({super.key, required this.day});
  final PlanDay day;

  @override
  Widget build(BuildContext context) {
    final t = context.translator.fn;
    final s = day.summit, sr = day.summitRaw, c = day.coast, cr = day.coastRaw;
    final summitText = StringBuffer('${t('정상부')} ');
    if (s != null && s.label.isNotEmpty) summitText.write(t(s.label));
    if (sr != null && sr.isComplete) {
      summitText.write(' · ${js(sr.tmin)}~${js(sr.tmax)}℃');
      if (!sr.amountsMissing) summitText.write(' · ${js(sr.wind)}m/s');
    }
    final coastText = StringBuffer('${t('해안')} ');
    if (day.weatherDesc.isNotEmpty) {
      coastText.write(translatePublicText(t, day.weatherDesc));
    }
    if (cr != null && cr.isComplete) {
      coastText.write(' · ${js(cr.tmin)}~${js(cr.tmax)}℃ · 💧${js(cr.prob)}%');
      if (!cr.amountsMissing) coastText.write(' ${js(cr.rain)}mm');
    }
    final p = specFromPlanDay(day);
    final rainy = c?.rainy ?? false, windy = c?.windy ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            OreumBadge(
              summitText.toString().trimRight(),
              tone: levelTone(s?.level),
              leading: const OreumIcon('mountain', size: 14),
            ),
            OreumBadge(
              coastText.toString().trimRight(),
              tone: rainy
                  ? BadgeTone.blue
                  : windy
                  ? BadgeTone.amber
                  : BadgeTone.green,
              leading: OreumIcon(
                rainy
                    ? 'rain'
                    : windy
                    ? 'wind'
                    : 'sun',
                size: 14,
              ),
            ),
            if (cr?.sunrise != null)
              OreumBadge(
                '${cr!.sunrise} · ${cr.sunset ?? ''}',
                leading: const OreumIcon('sun', size: 14),
              ),
          ],
        ),
        WxCredit(
          parts: [
            WxCreditPart(p.summit, label: t('정상부')),
            WxCreditPart(p.coast, label: t('해안')),
          ],
        ),
      ],
    );
  }
}

/// Token colour helper for callers that tint text by level.
Color levelColor(OreumTokens k, SummitLevel? lv) => switch (lv) {
  SummitLevel.good => k.success,
  SummitLevel.caution => k.warning,
  SummitLevel.bad => k.danger,
  _ => k.fgSubtle,
};
