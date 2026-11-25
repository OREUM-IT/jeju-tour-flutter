import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/data/static/island_ferry.dart';
import 'package:jeju_tour_flutter/data/static/origins.dart';
import 'package:jeju_tour_flutter/data/static/udo_ferry.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:jeju_tour_flutter/models/crowd.dart';
import 'package:jeju_tour_flutter/models/kma.dart';
import 'package:jeju_tour_flutter/models/member.dart';
import 'package:jeju_tour_flutter/models/plan.dart';
import 'package:jeju_tour_flutter/models/transport.dart';
import 'package:jeju_tour_flutter/models/weather.dart';

void main() {
  final udo = UdoFerryData(
    jsonDecode(File('assets/data/udo-ferry-data.json').readAsStringSync())
        as Map<String, dynamic>,
  );

  test('udo timetable (test-udo-ferry.ts vectors)', () {
    final winter = udoTimetable(udo, '2026-11-18')!,
        summer = udoTimetable(udo, '2027-05-01')!;
    expect(winter.seongsan.last, '17:20');
    expect(winter.udo.last, '17:00');
    expect(summer.udo.sublist(0, 2), ['07:00', '08:00']);
    expect(summer.udo.contains('07:30'), isFalse);
    expect(udoTimetable(udo, '2027-03-01')!.udo.last, '17:30');
    expect(udoTimetable(udo, '2027-09-01')!.udo.last, '18:00');
    for (var m = 1; m <= 12; m++) {
      final d = udoTimetable(udo, '2027-${m.toString().padLeft(2, '0')}-01')!;
      expect(d.live, isFalse);
      expect(d.operatingStatus, 'unconfirmed');
      expect(d.data.publishedOn, isNull);
    }
    expect(udoTimetable(udo, '2026-02-30'), isNull);
    expect(udoTimetable(udo, 'wrong'), isNull);
    expect(udoReturnWarning(udo, '2026-11-18', 17 * 60), 'late');
    expect(udoReturnWarning(udo, '2026-11-18', 16 * 60 + 30), 'tight');
    expect(udoReturnWarning(udo, '2026-11-18', 16 * 60), isNull);
    expect(udoReturnWarning(udo, '2027-05-01', 17 * 60), isNull);
    expect(isUdoPlace(33.5073, 126.9562), isTrue);
    expect(isUdoPlace(33.473, 126.935), isFalse);
    expect(needsUdoFerry(33.4733, 126.9333, '우도(성산항 도항선)'), isTrue);
    expect(needsUdoFerry(33.4733, 126.9333, '우도땅콩카페'), isFalse);
  });

  test('island ferries by position and route name', () {
    expect(ferryIslandsOf(33.17, 126.27), [FerryIsland.gapado]);
    expect(ferryIslandsOf(33.2096, 126.2585), [
      FerryIsland.gapado,
      FerryIsland.marado,
    ]);
    expect(ferryIslandsOf(33.5073, 126.9562), [FerryIsland.udo]);
    expect(ferryIslandsOf(double.nan, 126.9), isEmpty);
    FerryInfo row(String id, String route, String from, String? time) =>
        FerryInfo({
          'id': id,
          'route': route,
          'from': from,
          'to': '',
          'time': time,
          'vessel': 'v$id',
        });
    final list = islandSailings(FerryIsland.chuja, [
      row('1', '제주-추자', '제주', '13:30'),
      row('2', '추자-제주', '추자', '09:00'),
      row('3', '목포-추자-제주', '목포', null),
      row('4', '완도-추자', '완도', '08:00'),
      row('1', '제주-추자', '제주', '13:30'),
      row('5', '가파도', '운진항', '09:00'),
    ]);
    expect(list.map((s) => '${s.ferry.id}:${s.direction.name}'), [
      '2:from',
      '1:to',
      '3:via',
    ]);
  });

  test('origins', () {
    expect(airOrigins.first.key, 'GMP');
    expect(airOrigins.length, 35);
    expect(originOf('mokpo', 'ship').label, '목포항');
    expect(originOf('nope', 'air').key, 'GMP');
    expect(behindKst(originOf('DAD', 'air')), 120);
    expect(behindKst(originOf('FUK', 'air')), 0);
    expect(timeOptions(7, 8), ['07:00', '07:30', '08:00']);
    expect(inLiveWindow('2026-12-01', '2026-11-25'), isTrue);
    expect(inLiveWindow('2026-12-02', '2026-11-25'), isFalse);
  });

  test('crowd forecastRate / crowdLevel', () {
    final f = CrowdForecast.fromJson({
      'ok': true,
      'start': '2026-11-25',
      'places': {
        'p': [10, 45, 80, null, 120],
      },
    });
    expect(f.on('p', '2026-11-25')!.level, CrowdLevel.quiet);
    expect(f.on('p', '2026-11-26')!.level, CrowdLevel.normal);
    expect(f.on('p', '2026-11-27')!.rate, 80);
    expect(f.on('p', '2026-11-28'), isNull);
    expect(f.on('p', '2026-11-29'), isNull, reason: 'out of range rate');
    expect(f.on('p', '2026-11-24'), isNull);
    expect(f.on('q', '2026-11-25'), isNull);
  });

  test('AppliedTransport.parse is strict', () {
    final ok = {
      'mode': 'air',
      'direction': 'out',
      'date': '2026-12-03',
      'origin': 'GMP',
      'time': '19:05',
      'name': 'KE1234',
      'checkedAt': '2026-11-25T00:00:00Z',
    };
    expect(AppliedTransport.parse(ok)!.toJson(), ok);
    for (final bad in [
      {...ok, 'mode': 'bus'},
      {...ok, 'direction': 'up'},
      {...ok, 'date': '2026-02-30'},
      {...ok, 'time': '24:00'},
      {...ok, 'origin': 'x' * 41},
      {...ok, 'checkedAt': 'yesterday'},
    ]) {
      expect(AppliedTransport.parse(bad), isNull, reason: '$bad');
    }
  });

  test('validateProfile', () {
    final ok = validateProfile({
      'nickname': ' 오름이 ',
      'fullName': '',
      'nationality': 'kr',
      'phone': '010-1234 5678',
    });
    expect(ok.error, ProfileError.phone);
    final good = validateProfile({
      'nickname': ' 오름이 ',
      'fullName': '홍길동',
      'nationality': 'kr',
      'phone': '0082 10-1234-5678',
    });
    expect(good.error, isNull);
    expect(good.data!.nickname, '오름이');
    expect(good.data!.nationality, 'KR');
    expect(good.data!.phone, '+821012345678');
    expect(
      validateProfile({
        'nickname': '',
        'fullName': '',
        'nationality': '',
        'phone': '',
      }).error,
      ProfileError.nickname,
    );
    expect(
      validateProfile({
        'nickname': 'a',
        'fullName': '',
        'nationality': 'XX',
        'phone': '',
      }).error,
      ProfileError.nationality,
    );
    expect(validateProfile([]).error, ProfileError.format);
    expect(
      signupProfileMetadata(good.data!)['oreum_profile'],
      containsPair('full_name', '홍길동'),
    );
  });

  test('WeatherData drops incomplete days; DayWx helpers', () {
    final day = {
      'code': 1,
      'tmin': 3,
      'tmax': 9,
      'rain': 0,
      'prob': 10,
      'wind': 4,
      'gust': 7,
      'snow': 0,
      'src': 'kma-mid',
    };
    final w = WeatherData.fromJson({
      'summit': {
        '2026-11-25': day,
        '2026-12-10': {...day, 'tmin': null},
      },
      'zones': {
        'JC': {'2026-11-25': day},
      },
    });
    expect(w.summit.keys, ['2026-11-25']);
    expect(w.zones['JC']!.length, 1);
    expect(w.summit.values.first.amountsMissing, isTrue);
    expect(DayWx({...day, 'src': 'kma+open-meteo'}).amountsMissing, isFalse);
    expect(lowerTemp(null, 2), 2);
    expect(lowerTemp(5, 2), 2);
  });

  test('nearMountainAws picks the closest similar-elevation station', () {
    KmaAwsStation s(int stn, double lat, double lon, double elev, double? ta) =>
        KmaAwsStation({
          'stn': stn,
          'lat': lat,
          'lon': lon,
          'elev': elev,
          'obs': {'ta': ta},
        });
    final stations = [
      s(1, 33.36, 126.53, 1500, 5.9),
      s(2, 33.362, 126.531, 1700, 6.02),
      s(3, 33.36, 126.53, 1500, null),
    ];
    final n = nearMountainAws(const LatLon(33.361, 126.532), 1600, stations, [
      1,
      2,
      3,
    ])!;
    expect(n.station.stn, 2);
    expect(n.dz, -100);
    expect(n.atElev, 6.7);
    expect(
      nearMountainAws(const LatLon(33.361, 126.532), null, stations, [1, 2]),
      isNull,
    );
    expect(
      nearMountainAws(const LatLon(33.361, 126.532), 1600, stations, [3]),
      isNull,
    );
  });

  test('Plan wrappers read nested server JSON and keep it verbatim', () {
    final raw = {
      'product': {'nights': 1, 'label': '1박 2일', 'days': 2},
      'request': {
        'hub': 'airport',
        'transport': 'bus',
        'stages': ['p600'],
        'guests': 3,
      },
      'days': [
        {
          'day': 1,
          'date': '2026-12-01',
          'isHike': true,
          'weather': {
            'summit': {
              'level': 'caution',
              'label': '주의',
              'reasons': ['돌풍'],
            },
            'desc': '',
          },
          'steps': [
            {
              'type': 'hike',
              'time': '07:00',
              'travel': {'km': 3, 'min': 10},
              'hike': {'start': '성판악', 'combos': []},
            },
          ],
          'lines': [
            {
              'kind': 'trail',
              'label': 't',
              'coords': [
                [
                  [33.1, 126.1],
                  [33.2, 126.2],
                ],
              ],
            },
          ],
          'route': [
            [33.5, 126.5],
          ],
        },
      ],
      'unknownFutureField': 1,
    };
    final plan = Plan(raw);
    expect(plan.nights, 1);
    expect(plan.request.transport, PlanTransport.bus);
    expect(plan.request.guests, 3);
    final d = plan.days.single;
    expect(d.summit!.level, SummitLevel.caution);
    expect(d.steps.single.hike!.start, '성판악');
    expect(d.steps.single.travel.min, 10);
    expect(d.lines.single.polylines.single.length, 2);
    expect(d.route.single.lat, 33.5);
    expect(plan.toJson()['unknownFutureField'], 1);
  });

  test('CoursePlace parse/toJson', () {
    final p = CoursePlace.tryParse({
      'id': 'p1',
      'name': '성산일출봉',
      'lat': 33.46,
      'lon': 126.94,
      'cat': 'sea',
      'zone': 'E',
      'stay': 90,
      'badges': ['unesco', 'k100', 'zzz'],
      'kind': null,
      'hours': '07:00 ~ 20:00',
      'open': 420,
      'close': 1200,
      'indoor': false,
      'nature': true,
      'pop': 1000,
      'popRank': 1,
      'auto': true,
      'drama': {'order': 1, 'desc': 'd', 'descEn': 'e', 'clips': []},
    })!;
    expect(p.badges, [CourseBadge.unesco, CourseBadge.k100]);
    expect(p.drama!.clips, isEmpty);
    expect(p.toJson()['kind'], isNull);
    expect(p.toJson().containsKey('kind'), isTrue);
    expect(p.toJson().containsKey('hub'), isFalse);
    expect(
      CoursePlace.tryParse({'id': 'x', 'name': 'y', 'cat': 'nope'}),
      isNull,
    );
  });
}
