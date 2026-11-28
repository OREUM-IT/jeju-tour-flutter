// Pure rules of the place sheet, the ferries, public facts, drama text,
// the read-aloud splitter and the media hub.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/data/static/island_ferry.dart';
import 'package:jeju_tour_flutter/data/static/udo_ferry.dart';
import 'package:jeju_tour_flutter/features/place/catalogue.dart';
import 'package:jeju_tour_flutter/features/place/drama.dart';
import 'package:jeju_tour_flutter/features/place/ferry.dart';
import 'package:jeju_tour_flutter/features/place/media.dart';
import 'package:jeju_tour_flutter/features/place/naver_search.dart';
import 'package:jeju_tour_flutter/features/place/place_logic.dart';
import 'package:jeju_tour_flutter/features/place/public_facts.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:jeju_tour_flutter/models/course_draft.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';
import 'package:jeju_tour_flutter/models/hub.dart';
import 'package:jeju_tour_flutter/models/transport.dart';
import 'package:jeju_tour_flutter/models/weather.dart';

import 'harness.dart';

void main() {
  group('openState', () {
    test('day hours', () {
      expect(openState(540, 1080, 500), (k: OpenKind.before, at: 540));
      expect(openState(540, 1080, 600), (k: OpenKind.open, at: 1080));
      expect(openState(540, 1080, 1080), (k: OpenKind.after, at: 1080));
      expect(openState(null, 1080, 600), isNull);
      expect(openState(540, null, 600), isNull);
    });

    test('overnight hours (close ≤ open)', () {
      // 18:00 – 02:00
      expect(openState(1080, 120, 1200), (k: OpenKind.open, at: 120));
      expect(openState(1080, 120, 60), (k: OpenKind.open, at: 120));
      // Like the web: after 02:00 the morning counts as past closing.
      expect(openState(1080, 120, 120), (k: OpenKind.after, at: 120));
      expect(openState(1080, 120, 600), (k: OpenKind.after, at: 120));
      expect(openState(1080, 120, 1079), (k: OpenKind.after, at: 120));
      // 00:00 – 00:00 (24 h)
      expect(openState(0, 0, 720), (k: OpenKind.open, at: 0));
    });
  });

  test('feeShort regex', () {
    expect(feeShortOf('어른 2,000원 / 청소년 1,000원'), '2,000원');
    expect(feeShortOf('무료'), '무료');
    expect(feeShortOf('Free admission'), '무료');
    expect(feeShortOf('무료 (주차 3,000원)'), '3,000원');
    expect(feeShortOf('성인 500 원'), '500 원');
    expect(feeShortOf('문의'), isNull);
    expect(feeShortOf('1,000,000원'), '1,000,000원');
  });

  test('wxLabel and isRainy', () {
    expect(wxLabel(null), '예보');
    expect(wxLabel(0), '맑음');
    expect(wxLabel(2), '구름 조금');
    expect(wxLabel(45), '안개');
    expect(wxLabel(63), '비');
    expect(wxLabel(95), '뇌우');
    DayWx w(Map<String, Object?> m) => DayWx({...m});
    expect(isRainy(w({'rain': 5, 'prob': 0, 'code': 0})), isTrue);
    expect(isRainy(w({'rain': 0, 'prob': 60, 'code': 0})), isTrue);
    expect(isRainy(w({'rain': 0, 'prob': 10, 'code': 61})), isTrue);
    expect(isRainy(w({'rain': 1, 'prob': 10, 'code': 3})), isFalse);
  });

  test('links', () {
    const p = CoursePlace(
      id: 'x',
      name: '성산일출봉',
      lat: 33.45,
      lon: 126.94,
      cat: CourseCat.sea,
      zone: 'E',
      kid: '123',
    );
    expect(placePageUrl(p), 'https://place.map.kakao.com/123');
    expect(
      kakaoToUrl('성산일출봉', p),
      'https://map.kakao.com/link/to/${Uri.encodeComponent('성산일출봉')},33.45,126.94',
    );
    expect(groupInt(1234567), '1,234,567');
  });

  test('tripDatesOf (MAX_DAYS 14)', () {
    final d = CourseDraft.parse({
      'placeIds': ['a'],
      'startDate': '2026-12-30',
      'endDate': '2027-01-02',
    });
    expect(tripDatesOf(d, '2026-11-24'), [
      '2026-12-30',
      '2026-12-31',
      '2027-01-01',
      '2027-01-02',
    ]);
    expect(tripDatesOf(CourseDraft.empty, '2026-11-24'), ['2026-11-24']);
  });

  group('Udo ferry (udo-ferry-data.json)', () {
    final data = UdoFerryData(
      jsonDecode(File('assets/data/udo-ferry-data.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    test('season is picked by month', () {
      for (final s in data.seasons) {
        for (final m in s['months'] as List) {
          final date = '2026-${(m as int).toString().padLeft(2, '0')}-15';
          final table = udoTimetable(data, date)!;
          expect(table.season, s['label'], reason: date);
          expect(table.seongsan, (s['seongsan'] as List).cast<String>());
          expect(table.udo, (s['udo'] as List).cast<String>());
        }
      }
      expect(udoTimetable(data, '2026-02-30'), isNull);
    });
    test('Udo boxes', () {
      expect(ferryIslandsOf(33.506, 126.952), [FerryIsland.udo]);
      expect(ferryIslandsOf(33.17, 126.27), [FerryIsland.gapado]);
      expect(ferryIslandsOf(33.2096, 126.2585), [
        FerryIsland.gapado,
        FerryIsland.marado,
      ]);
      expect(ferryIslandsOf(33.45, 126.56), isEmpty);
    });
  });

  group('island ferry', () {
    test('D+0..1 automatic, D+2..6 button only, otherwise out of range', () {
      expect(ferryLookupMode('2026-11-24', '2026-11-24'), (
        auto: true,
        inRange: true,
      ));
      expect(ferryLookupMode('2026-11-24', '2026-11-25'), (
        auto: true,
        inRange: true,
      ));
      expect(ferryLookupMode('2026-11-24', '2026-11-26'), (
        auto: false,
        inRange: true,
      ));
      expect(ferryLookupMode('2026-11-24', '2026-11-30'), (
        auto: false,
        inRange: true,
      ));
      expect(ferryLookupMode('2026-11-24', '2026-12-01'), (
        auto: false,
        inRange: false,
      ));
      expect(ferryLookupMode('2026-11-24', '2026-11-23'), (
        auto: false,
        inRange: false,
      ));
    });

    test('a blocked sailing whose time another boat sails is folded', () {
      FerryInfo f(String id, String time, {bool blocked = false}) =>
          FerryInfo({'id': id, 'time': time, 'blocked': blocked, 'vessel': id});
      final rows = [
        f('a', '09:00'),
        f('b', '09:00', blocked: true),
        f('c', '10:00', blocked: true),
        for (var i = 0; i < 6; i++) f('d$i', '1${i + 1}:00'),
      ];
      final s = splitSailings(rows);
      expect(s.main.map((x) => x.id), ['a', 'c', 'd0', 'd1', 'd2', 'd3']);
      expect(s.rest.map((x) => x.id), ['b', 'd4', 'd5']);
    });
  });

  test('read-aloud sentence split', () {
    expect(splitSentences('성산일출봉입니다. 정말 멋져요! 와\n다음'), [
      '성산일출봉입니다.',
      '정말 멋져요!',
      '와',
      '다음',
    ]);
    expect(splitSentences('一句。二句！'), ['一句。', '二句！']);
    expect(splitSentences('...'), ['...']);
    expect(splitSentences(''), isEmpty);
  });

  test(
    'media: one source at a time; stopAll stops speech, audio and video',
    () async {
      final speech = FakeSpeech();
      final media = PlaceMedia(speech: speech, audio: FakeAudio.new);
      await media.playAudio(0, 'https://a/1.mp3');
      await media.playAudio(1, 'https://a/2.mp3');
      final p0 = media.player(0) as FakeAudio;
      expect(p0.pauses, greaterThan(0));
      var videoStops = 0;
      media.registerVideo(Object(), () => videoStops++);
      await media.toggleRead(2, '첫 문장. 둘째 문장.', 'ko-KR');
      expect(media.reading, isNull);
      expect(speech.spoken.single, ['첫 문장.', '둘째 문장.']);
      final before = speech.stops;
      await media.stopAll();
      expect(speech.stops, greaterThan(before));
      expect(videoStops, greaterThan(0));
      expect((media.player(1) as FakeAudio).pauses, greaterThan(0));
      media.dispose();
    },
  );

  test('media: dispose stops video, speech and audio synchronously', () {
    final speech = FakeSpeech();
    final media = PlaceMedia(speech: speech, audio: FakeAudio.new);
    final p0 = media.player(0) as FakeAudio;
    var videoStops = 0;
    media.registerVideo(Object(), () => videoStops++);
    media.dispose();
    // No await: the stops must not depend on an async continuation.
    expect(videoStops, 1);
    expect(speech.stops, 1);
    expect(p0.pauses, 1);
  });

  test('publicFactSummary: dated order, derived rows first, limit 6', () {
    HubRecord rec(String asOf, List<(String, String)> facts) => HubRecord(
      id: asOf,
      kind: 'food',
      name: 'n',
      source: 's',
      address: '',
      asOf: asOf,
      facts: [for (final (l, v) in facts) HubFact(l, v)],
    );
    final s = publicFactSummary([
      rec('2024-01-01', [('주차가능수', '30'), ('장애인화장실', 'Y')]),
      rec('2025-06-01', [
        ('평일오픈시간', '09:00'),
        ('평일클로즈시간', '18:00'),
        ('메뉴1', '국수'),
        ('가격1', '9000'),
        ('주차가능수', '12'),
      ]),
    ]);
    expect(s.map((f) => f.label), ['메뉴·가격 1', '평일 영업시간', '주차 규모', '장애인 화장실']);
    expect(s[0].value, '국수 · 9,000원');
    expect(s[2].value, '12대');
    expect(s[3].value, '있음');
  });

  test('market and beach facts by exact name/alias only', () {
    CoursePlace pl(String name, CourseCat cat) => CoursePlace(
      id: 'x',
      name: name,
      lat: 33,
      lon: 126,
      cat: cat,
      zone: 'S',
    );
    expect(marketFor(pl('중문 오일시장', CourseCat.food))?.name, '중문오일시장');
    expect(marketFor(pl('중문오일시장', CourseCat.cafe)), isNull);
    expect(marketFor(pl('중문오일시장 국수', CourseCat.food)), isNull);
    expect(beachFor(pl('협재해수욕장', CourseCat.sea)), isNotNull);
    expect(beachFor(pl('협재해수욕장 카페', CourseCat.sea)), isNull);
  });

  test('drama text helpers', () {
    final text = {'ko': '한', 'en': 'En', 'ja': '', 'zh': '中', 'zh-TW': '繁'};
    expect(pickText(text, AppLocale.ko), '한');
    expect(pickText(text, AppLocale.ja), 'En');
    expect(pickText(text, AppLocale.yue), '繁');
    expect(pickText(text, AppLocale.zh), '中');
    const d = CourseDrama({'order': 1, 'desc': '설명', 'descEn': 'Desc'});
    expect(dramaDesc(d, AppLocale.ko, (k, [v]) => k), '설명');
    expect(dramaDesc(d, AppLocale.en, (k, [v]) => k), 'Desc');
    expect(dramaDesc(d, AppLocale.ja, (k, [v]) => k), 'Desc');
    expect(dramaDesc(d, AppLocale.ja, (k, [v]) => '説明'), '説明');
    expect(
      workTitle(
        {
          'works': [
            {'key': 'w1', 'ko': '폭싹 속았수다', 'en': 'When Life', 'year': 2025},
          ],
        },
        'w1',
        AppLocale.en,
      ),
      'When Life (2025)',
    );
    expect(
      clipEmbedUrl(const DramaClip({'id': 'abc', 'start': 30, 'end': 90})),
      'https://www.youtube-nocookie.com/embed/abc?autoplay=1&rel=0&playsinline=1&start=30&end=90',
    );
  });

  test('naver: only <b> emphasis and http(s) links', () {
    final spans = searchSpans('제주 <b>국수</b> 집<script>');
    expect(spans.map((s) => s.text), ['제주 ', '국수', ' 집<script>']);
    expect(safeLink('javascript:alert(1)'), isNull);
    expect(safeLink('https://m.place.naver.com/1'), isNotNull);
  });
}
