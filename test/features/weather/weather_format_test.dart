import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/weather/regional_forecast.dart';
import 'package:jeju_tour_flutter/features/weather/weather_format.dart';
import 'package:jeju_tour_flutter/i18n/locales.dart';
import 'package:jeju_tour_flutter/models/categories.dart' show BadgeTone;

String t(String key, [Map<String, Object?>? vars]) {
  var s = key;
  vars?.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}

void main() {
  test('JejuBox is the server box (inclusive edges)', () {
    expect(JejuBox.contains(33.0, 125.9), isTrue);
    expect(JejuBox.contains(33.75, 127.1), isTrue);
    expect(JejuBox.contains(32.999, 126.5), isFalse);
    expect(JejuBox.contains(33.751, 126.5), isFalse);
    expect(JejuBox.contains(33.4, 125.899), isFalse);
    expect(JejuBox.contains(33.4, 127.101), isFalse);
    for (final p in weatherPresets) {
      expect(JejuBox.contains(p.lat, p.lon), isTrue, reason: p.name);
    }
    expect(weatherPresets, hasLength(6));
  });

  test('tempColor ramp (WeatherMap.tsx)', () {
    expect(tempColor(null), const Color(0xFF9CA3AF));
    expect(tempColor(-6), const Color(0xFF2C4EA3));
    expect(tempColor(-5), const Color(0xFF6FA3E0));
    expect(tempColor(11.9), const Color(0xFFCFE3F5));
    expect(tempColor(12), const Color(0xFFF7D58C));
    expect(tempColor(26), const Color(0xFFF09A3E));
    expect(tempColor(30), const Color(0xFFC0392B));
    expect(tempColor(120), const Color(0xFFC0392B));
  });

  test('wind directions, rain tone and label, kstLabel, fmt', () {
    expect(windName(null, t), '–');
    expect(windName(0, t), '북');
    expect(windName(11.24, t), '북');
    expect(windName(11.25, t), '북북동');
    expect(windName(309, t), '북서');
    expect(windName(355, t), '북');
    expect(rainTone(null), BadgeTone.slate);
    expect(rainTone(0.05), BadgeTone.slate);
    expect(rainTone(1), BadgeTone.green);
    expect(rainTone(3), BadgeTone.amber);
    expect(rainTone(15), BadgeTone.red);
    expect(rainLabel(null), '–');
    expect(rainLabel(0), '강수 없음');
    expect(rainLabel(2.9), '약한 비');
    expect(rainLabel(14), '보통 비');
    expect(rainLabel(20), '강한 비');
    expect(kstLabel('202611242130'), '11/24 21:30');
    expect(kstLabel('2026'), '–');
    expect(kstLabel(null), '–');
    expect(fmt(null), '–');
    expect(fmt(double.nan), '–');
    expect(fmt(2.45, 1, '℃'), '2.5℃');
    expect(fmt(-0.04, 1), '-0.0');
    expect(hourLabel('202611250100', t), '01시');
  });

  test('kstTimeLabel matches toLocaleTimeString per locale (Node 24)', () {
    const iso = [
      '2026-11-24T13:05:00Z',
      '2026-11-24T01:05:00Z',
      '2026-11-24T15:05:00Z',
    ];
    const want = {
      AppLocale.ko: ['오후 10:05', '오전 10:05', '오전 12:05'],
      AppLocale.en: ['10:05 PM', '10:05 AM', '12:05 AM'],
      AppLocale.ja: ['22:05', '10:05', '00:05'],
      AppLocale.zh: ['22:05', '10:05', '00:05'],
      AppLocale.zhTW: ['下午10:05', '上午10:05', '上午12:05'],
      AppLocale.yue: ['下午10:05', '上午10:05', '上午12:05'],
      AppLocale.th: ['22:05', '10:05', '00:05'],
      AppLocale.id: ['22.05', '10.05', '00.05'],
      AppLocale.ms: ['10:05 PTG', '10:05 PG', '12:05 PG'],
    };
    for (final e in want.entries) {
      expect(
        [for (final i in iso) kstTimeLabel(i, e.key)],
        e.value,
        reason: '${e.key}',
      );
    }
    expect(kstKoStamp('2026-11-24T13:05:00Z'), '11. 24. 22:05 KST');
  });

  test('wxLabel (schedule.ts)', () {
    expect(wxLabel(null), '예보');
    expect(wxLabel(0), '맑음');
    expect(wxLabel(2), '구름 조금');
    expect(wxLabel(3), '흐림');
    expect(wxLabel(45), '안개');
    expect(wxLabel(51), '이슬비');
    expect(wxLabel(61), '비');
    expect(wxLabel(73), '눈');
    expect(wxLabel(80), '소나기');
    expect(wxLabel(85), '소낙눈');
    expect(wxLabel(95), '뇌우');
  });
}
