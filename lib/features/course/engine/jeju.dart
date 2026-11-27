/// 🧭 코스 빌더 고정 데이터 (client/features/course/jeju.ts) — 예매 링크,
/// 시티투어, 지도 링크. Categories, zones, origins live in the foundation.
library;

import '../../../models/course_place.dart';

class Link {
  const Link(this.label, this.href);
  final String label;
  final String href;
}

/// jeju.ts BOOKING (labels are i18n keys).
abstract final class Booking {
  static const air = Link('항공권 예매 (네이버 항공권)', 'https://flight.naver.com/');
  static const ship = Link('배편 예매 (가보고싶은섬)', 'https://island.haewoon.co.kr/');
  static const rent = [
    Link(
      '롯데렌터카',
      'https://www.lotterentacar.net/hp/kor/reserve/short/reserve.do',
    ),
    Link('SK렌터카', 'https://www.skcarrental.com/rent/short/main.do'),
    Link('쏘카', 'https://www.socar.kr/'),
  ];
  static const stay = [
    Link('야놀자', 'https://www.yanolja.com/'),
    Link('여기어때', 'https://www.goodchoice.kr/'),
    Link('아고다', 'https://www.agoda.com/ko-kr/'),
    Link('Booking.com', 'https://www.booking.com/'),
    Link('에어비앤비', 'https://www.airbnb.co.kr/'),
  ];
  static const info = [
    Link('비짓제주 (제주관광공사)', 'https://www.visitjeju.net/'),
    Link('대한민국 구석구석', 'https://korean.visitkorea.or.kr/'),
    Link('제주올레', 'https://www.jejuolle.org/'),
    Link('한라산국립공원 (탐방 예약)', 'https://visithalla.jeju.go.kr/'),
    Link('열린관광 모두의 여행 (무장애)', 'https://access.visitkorea.or.kr/main/main.do'),
  ];
}

/// Stay search link (by area name).
String stayQueryUrl(String name) =>
    'https://www.google.com/maps/search/${Uri.encodeComponent('$name 숙소')}';

/// Kakao Map directions (no key needed); Google for Google geocodes.
String kakaoToUrl(String name, LatLon p, {bool google = false}) => google
    ? 'https://www.google.com/maps/dir/?api=1&destination=${p.lat},${p.lon}'
    : 'https://map.kakao.com/link/to/${Uri.encodeComponent(name)},${p.lat},${p.lon}';

String kakaoFromToUrl(
  String fromName,
  LatLon from,
  String toName,
  LatLon to, {
  bool google = false,
}) => google
    ? 'https://www.google.com/maps/dir/?api=1&origin=${from.lat},${from.lon}&destination=${to.lat},${to.lon}'
    : 'https://map.kakao.com/link/from/${Uri.encodeComponent(fromName)},${from.lat},${from.lon}'
          '/to/${Uri.encodeComponent(toName)},${to.lat},${to.lon}';

String? placePageUrl(CoursePlace p) => p.kid != null
    ? 'https://place.map.kakao.com/${p.kid}'
    : p.nid != null
    ? 'https://map.naver.com/p/entry/place/${p.nid}'
    : null;

/// 제주 시티투어 (전국시티투어정보표준데이터 · 2026-07-31).
class CityTour {
  const CityTour({
    required this.name,
    required this.kind,
    required this.board,
    required this.time,
    required this.fare,
    required this.tel,
    required this.url,
    required this.date,
    required this.route,
    required this.tags,
    required this.stops,
  });
  final String name, kind, board, time, fare, tel, url, date, route;
  final List<String> tags;
  final List<String> stops;
}

const cityTours = [
  CityTour(
    name: '야간코스 (7월말~8월말 운영)',
    kind: '코스형',
    board: '제주국제공항 3번 버스정류장',
    time: '19:00–21:00',
    fare: '1일 이용권 성인 12,000원 · 소인·청소년 10,000원 · 장애인·국가유공자 10,000원',
    tel: '064-741-8784',
    url: 'http://www.jejucitybus.com/',
    date: '2026-07-31',
    route:
        '① 제주공항 → ② 이호목마등대(포토존) → ③ 도두봉·오래물광장(해녀공연) → ④ 동문시장·산지천(야시장·분수쇼) → ⑤ 관덕정(야간개장) → 제주공항',
    tags: ['야경', '바다'],
    stops: ['이호테우해변', '도두봉', '오래물광장', '동문재래시장', '산지천', '제주목 관아'],
  ),
  CityTour(
    name: '순환형코스',
    kind: '순환형',
    board: '제주항국제여객터미널',
    time: '09:00–19:30',
    fare:
        '1일 이용권 성인 12,000원 · 소인·청소년 8,000원 · 장애인·국가유공자 6,000원 / 1회 이용권 5,000원',
    tel: '064-741-8784',
    url: 'http://www.jejucitybus.com/',
    date: '2026-07-31',
    route:
        '제주항국제여객터미널 → 제주항연안여객터미널 → 김만덕기념관 → 동문시장 → 관덕정(제주목관아) → 용연구름다리(용두암) → 제주국제공항 → 용담레포츠공원 → 어영공원 → 도두봉(무지개해안도로) → 이호목마등대(이호테우해수욕장) → 제주시민속오일시장 → 연동 한일시티파크 → 월랑마을 → 한라수목원 → 노형오거리 → 메종글래드호텔 → 삼무공원 → 제주시버스터미널 → 제주민속자연사박물관 → 사라봉',
    tags: ['역사', '자연'],
    stops: [
      '김만덕기념관', '동문재래시장', '제주목 관아', '용두암', '도두봉', '이호테우해변', //
      '제주시 민속오일시장', '한라수목원', '제주민속자연사박물관', '사라봉',
    ],
  ),
];

final _normRe = RegExp(r'[\s()·.,\-_]');

/// Name normalisation (NFC is the Dart default for literals).
String normName(String s) => s.replaceAll(_normRe, '').toLowerCase();

/// City tour stop names → app places (same, or containing, Korean name).
List<CoursePlace> matchStops(List<String> stops, List<CoursePlace> places) {
  final out = <CoursePlace>[];
  String ko(CoursePlace p) => normName(p.nameKo ?? p.name);
  for (final s in stops) {
    final n = normName(s);
    CoursePlace? hit;
    for (final p in places) {
      if (ko(p) == n) {
        hit = p;
        break;
      }
    }
    if (hit == null) {
      for (final p in places) {
        final k = ko(p);
        if (p.cat != CourseCat.stay &&
            (k.contains(n) || n.contains(k)) &&
            k.length >= 3) {
          hit = p;
          break;
        }
      }
    }
    if (hit != null && !out.contains(hit)) out.add(hit);
  }
  return out;
}
