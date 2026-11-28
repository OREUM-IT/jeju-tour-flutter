import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Offset, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/weather/home_weather_regions.dart';
import 'package:jeju_tour_flutter/features/weather/jeju_relief.dart';
import 'package:jeju_tour_flutter/features/weather/kma_stations.dart';
import 'package:jeju_tour_flutter/features/weather/local_weather.dart';
import 'package:jeju_tour_flutter/i18n/format.dart' show stampLabel;
import 'package:jeju_tour_flutter/i18n/locales.dart';
import 'package:jeju_tour_flutter/models/course_place.dart' show LatLon;
import 'package:jeju_tour_flutter/models/kma.dart';

/// Golden vectors made by running the web's home-weather-regions.ts and
/// local-weather.ts in Node 24 (fixtures/gen-home-weather.mts; copies of the
/// TS files with their imports pointed at local copies).
final Map<String, dynamic> gold =
    jsonDecode(
          File(
            'test/features/weather/fixtures/gold-home-weather.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>;

const eps = 1e-9;

void expectPair(Offset2 got, Object? want, String why) {
  final w = want as List;
  // JSON writes the web's NaN as null.
  Matcher m(Object? v) =>
      v == null ? isNaN : closeTo((v as num).toDouble(), eps);
  expect(got.$1, m(w[0]), reason: why);
  expect(got.$2, m(w[1]), reason: why);
}

void expectRect((double, double, double, double) r, Object? want, String why) {
  final w = (want as List).map((v) => (v as num).toDouble()).toList();
  expect(
    [r.$1, r.$2, r.$3, r.$4],
    [for (final v in w) closeTo(v, eps)],
    reason: why,
  );
}

void expectPlace(WeatherPinPlace p, Object? want, String why) {
  final m = want as Map<String, dynamic>;
  expectPair(p.at, m['at'], '$why at');
  final a = m['anchor'] as List;
  expect([p.anchor.$1, p.anchor.$2], [a[0], a[1]], reason: '$why anchor');
}

LatLon stationLatLon(int stn) {
  final s = jejuStations.firstWhere((s) => s.stn == stn);
  return LatLon(s.lat, s.lon);
}

KmaAwsStation station(Object? json) =>
    KmaAwsStation(Map<String, dynamic>.from(json as Map));

KmaNow? nowData(Object? json) =>
    json == null ? null : KmaNow(Map<String, dynamic>.from(json as Map));

void main() {
  group('home-weather-regions.ts', () {
    test('13 regions on real stations', () {
      expect(homeWeatherRegions, hasLength(13));
      for (final r in homeWeatherRegions) {
        expect(jejuStations.any((s) => s.stn == r.stn), isTrue);
        expect(r.label.keys, hasLength(4));
      }
    });

    test('projectWeatherPoint matches the web for all 42 stations', () {
      final rows = gold['project'] as List;
      expect(rows, hasLength(42));
      for (final row in rows.cast<Map<String, dynamic>>()) {
        final s = stationLatLon(row['stn'] as int);
        expectPair(
          projectWeatherPoint(s.lon, s.lat),
          row['xy'],
          '${row['stn']}',
        );
      }
    });

    test(
      'layouts, pin boxes, label places, rects and leaders match the web',
      () {
        final layouts = (gold['layouts'] as List).cast<Map<String, dynamic>>();
        final seen = <String>{};
        for (final l in layouts) {
          final map = Size(
            (l['w'] as num).toDouble(),
            (l['h'] as num).toDouble(),
          );
          final layout = weatherLabelLayout(map);
          expect(layout.name, l['layout'], reason: '$map');
          seen.add(layout.name);
          for (final g in (l['regions'] as List).cast<Map<String, dynamic>>()) {
            final stn = g['stn'] as int;
            final why = '$map $stn';
            final region = homeWeatherRegions.firstWhere((r) => r.stn == stn);
            final s = stationLatLon(stn);
            final dot = weatherStationPoint(map, s);
            expectPair(dot, g['dot'], '$why dot');
            final box = weatherPinBox(map, region);
            expectPair(box, g['box'], '$why box');
            final typ = weatherPinTypical(map);
            expectPair(typ, g['typ'], '$why typ');
            final place = weatherLabelPlace(map, s, region);
            expectPlace(place, g['place'], '$why place');
            expectPlace(
              weatherLabelPlace(map, s, region, typ),
              g['placeTyp'],
              '$why placeTyp',
            );
            expectPlace(
              weatherLabelPlace(map, s, region, (130, 120)),
              g['placeBig'],
              '$why placeBig',
            );
            final rect = weatherPinRect(place, box);
            expectRect(rect, g['rect'], '$why rect');
            final rectTyp = weatherPinRect(
              weatherLabelPlace(map, s, region, typ),
              typ,
            );
            expectRect(rectTyp, g['rectTyp'], '$why rectTyp');
            final leader = weatherLeaderEnd(dot, rect);
            if (g['leader'] == null) {
              expect(leader, isNull, reason: '$why leader');
            } else {
              expectPair(leader!, g['leader'], '$why leader');
            }
            final leaderTyp = weatherLeaderEnd(dot, rectTyp);
            if (g['leaderTyp'] == null) {
              expect(leaderTyp, isNull, reason: '$why leaderTyp');
            } else {
              expectPair(leaderTyp!, g['leaderTyp'], '$why leaderTyp');
            }
            expect(
              weatherPinTransform(place.anchor),
              g['transform'],
              reason: why,
            );
            expect(weatherRegionPointPath(s, region), g['path'], reason: why);
          }
        }
        expect(seen, containsAll(['small', 'narrow', 'wide', 'desktop']));
      },
    );

    test('weatherLeaderEnd edge cases and weatherNameParts', () {
      for (final c in (gold['leaders'] as List).cast<Map<String, dynamic>>()) {
        final d = (c['dot'] as List).map((v) => (v as num).toDouble()).toList();
        final r = (c['rect'] as List)
            .map((v) => (v as num).toDouble())
            .toList();
        final end = weatherLeaderEnd((d[0], d[1]), (r[0], r[1], r[2], r[3]));
        if (c['end'] == null) {
          expect(end, isNull, reason: '$c');
        } else {
          expectPair(end!, c['end'], '$c');
        }
      }
      for (final c in (gold['names'] as List).cast<Map<String, dynamic>>()) {
        final (a, b) = weatherNameParts(c['n'] as String);
        expect([a, b], c['parts'], reason: '$c');
      }
    });

    test('함덕 forecasts use the beach point', () {
      final hamdeok = regionOf(330)!;
      expect(
        weatherRegionPointPath(stationLatLon(330), hamdeok),
        '/kma/now?lat=33.54330&lon=126.66969',
      );
      expect(WeatherPeriod.values.map((p) => p.label), [
        '현재',
        '오늘',
        '내일',
        '모레',
      ]);
    });
  });

  group('local-weather.ts', () {
    test('localSky / localForecastHour / freshObs test vectors', () {
      final cases = (gold['skyCases'] as List).cast<Map<String, dynamic>>();
      expect(cases.length, greaterThan(20));
      for (final c in cases) {
        final s = station(c['station']);
        final d = nowData(c['data']);
        final now = c['now'] as int;
        expect(localSky(s, d, now).name, c['sky'], reason: c['name'] as String);
        expect(
          localForecastHour(d, now)?.time,
          c['hour'],
          reason: c['name'] as String,
        );
        expect(freshObs(s, now), c['fresh'], reason: c['name'] as String);
      }
    });

    test(
      'acceptance vectors: raining obs → rain, pty 3 → snow, stale base → unknown',
      () {
        final byName = {
          for (final c
              in (gold['skyCases'] as List).cast<Map<String, dynamic>>())
            c['name'] as String: c,
        };
        SkyKind run(String name) {
          final c = byName[name]!;
          return localSky(
            station(c['station']),
            nowData(c['data']),
            c['now'] as int,
          );
        }

        expect(run('fresh raining obs → rain'), SkyKind.rain);
        expect(run('pty 3 → snow'), SkyKind.snow);
        expect(run('stale base >3h → unknown'), SkyKind.unknown);
      },
    );

    test('dailySky, reading, stampLabel, stationGroup, kmaTimeMs', () {
      for (final c in (gold['daily'] as List).cast<Map<String, dynamic>>()) {
        final raw = c['c'];
        final num? code = raw == 'undef'
            ? null
            : raw == 'nan'
            ? double.nan
            : raw as num?;
        expect(dailySky(code).name, c['sky'], reason: '$c');
      }
      for (final c in (gold['readings'] as List).cast<Map<String, dynamic>>()) {
        expect(reading(c['n'] as num?, c['d'] as int), c['r'], reason: '$c');
      }
      for (final c in (gold['stamps'] as List).cast<Map<String, dynamic>>()) {
        final l = c['l'] as String;
        final locale = l == 'id'
            ? AppLocale.id
            : l == 'en'
            ? AppLocale.en
            : AppLocale.ko;
        expect(stampLabel(c['s'] as String?, locale), c['r'], reason: '$c');
      }
      for (final c in (gold['groups'] as List).cast<Map<String, dynamic>>()) {
        final s = emptyStations.firstWhere((x) => x.stn == c['stn']);
        expect(stationGroup(s).name, c['g'], reason: '$c');
      }
      for (final c in gold['kmaTime'] as List) {
        expect(kmaTimeMs((c as List)[0] as String), c[1]);
      }
    });

    test('extremes picks fresh observations only', () {
      final input = [for (final s in gold['extremesIn'] as List) station(s)];
      final e = extremes(input, Date.now);
      final want = gold['extremes'] as Map<String, dynamic>;
      expect(e.count, want['count']);
      expect(e.warm?.stn, want['warm']);
      expect(e.cold?.stn, want['cold']);
      expect(e.rain?.stn, want['rain']);
      expect(e.wind?.stn, want['wind']);
    });

    test('42 stations, 8 mountain stations', () {
      expect(jejuStations, hasLength(42));
      expect(mountainStns, hasLength(8));
      expect(emptyStations.every((s) => s.obs == null), isTrue);
    });
  });

  test('jeju-relief.json parses into the coast and six relief bands', () {
    final relief = JejuRelief.fromJson(
      jsonDecode(File('assets/data/jeju-relief.json').readAsStringSync()),
    );
    expect(relief.bands, hasLength(6));
    final b = relief.coast.getBounds();
    expect(b.left, greaterThan(0));
    expect(b.right, lessThan(800));
    expect(b.width, greaterThan(600));
    // The island contains 윗세오름's projected dot, the sea off 고산 does not.
    final (x, y) = projectWeatherPoint(126.51811, 33.3623);
    expect(relief.coast.contains(Offset(x * 8, y * 5)), isTrue);
    final (sx, sy) = projectWeatherPoint(126.0, 33.2);
    expect(relief.coast.contains(Offset(sx * 8, sy * 5)), isFalse);
  });
}

/// The `NOW` of the generator (2026-11-24 22:15 KST).
abstract final class Date {
  static final now = DateTime.utc(2026, 11, 24, 13, 15).millisecondsSinceEpoch;
}
