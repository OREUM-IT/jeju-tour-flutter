import '../../models/course_place.dart' show LatLon;
import '../../models/transport.dart' show FlightLine;

/// 광역 관문 (jeju.ts Hub).
class GatewayHub extends LatLon {
  const GatewayHub(this.key, this.name, super.lat, super.lon);

  /// 'airport' | 'port'.
  final String key;
  final String name;
}

const hubAir = GatewayHub('airport', '제주국제공항', 33.5104, 126.4914);
const hubPort = GatewayHub('port', '제주항 여객터미널', 33.5247, 126.5407);

/// 제주도민(자가용) 기준 시작점 — 제주시청.
const jejuCenter = LatLon(33.4996, 126.5312);

/// 출발지 (jeju.ts Origin). `label`, `airlines`, `freq`, `first`, `last`,
/// `note` are i18n keys.
class Origin extends LatLon {
  const Origin({
    required this.key,
    required this.label,
    required this.mode,
    required double lat,
    required double lon,
    required this.dur,
    this.airlines,
    this.freq,
    this.first,
    this.last,
    this.note,
    this.line,
    this.utc,
  }) : super(lat, lon);
  final String key;
  final String label;

  /// 'air' | 'ship'.
  final String mode;

  /// Main leg duration in minutes.
  final int dur;
  final String? airlines;
  final String? freq;
  final String? first;
  final String? last;
  final String? note;
  final FlightLine? line;

  /// Departure airport standard time (UTC+hours).
  final int? utc;

  bool get isInternational => line == FlightLine.international;
}

const _dom = FlightLine.domestic;
const _intl = FlightLine.international;

/// air-routes.ts DOMESTIC_AIR_ORIGINS — 김포 first (the default).
const domesticAirOrigins = <Origin>[
  Origin(
    key: 'GMP',
    label: '김포공항',
    mode: 'air',
    line: _dom,
    lat: 37.5583,
    lon: 126.7906,
    dur: 65,
    utc: 9,
  ),
  Origin(
    key: 'ICN',
    label: '인천공항',
    mode: 'air',
    line: _dom,
    lat: 37.4602,
    lon: 126.4407,
    dur: 70,
    utc: 9,
  ),
  Origin(
    key: 'PUS',
    label: '김해공항 (부산)',
    mode: 'air',
    line: _dom,
    lat: 35.1795,
    lon: 128.9382,
    dur: 55,
    utc: 9,
  ),
  Origin(
    key: 'CJJ',
    label: '청주공항',
    mode: 'air',
    line: _dom,
    lat: 36.7166,
    lon: 127.499,
    dur: 65,
    utc: 9,
  ),
  Origin(
    key: 'TAE',
    label: '대구공항',
    mode: 'air',
    line: _dom,
    lat: 35.8941,
    lon: 128.6589,
    dur: 60,
    utc: 9,
  ),
  Origin(
    key: 'KWJ',
    label: '광주공항',
    mode: 'air',
    line: _dom,
    lat: 35.1264,
    lon: 126.8089,
    dur: 50,
    utc: 9,
  ),
  Origin(
    key: 'RSU',
    label: '여수공항',
    mode: 'air',
    line: _dom,
    lat: 34.8423,
    lon: 127.6166,
    dur: 45,
    utc: 9,
  ),
  Origin(
    key: 'USN',
    label: '울산공항',
    mode: 'air',
    line: _dom,
    lat: 35.5935,
    lon: 129.3518,
    dur: 60,
    utc: 9,
  ),
  Origin(
    key: 'KUV',
    label: '군산공항',
    mode: 'air',
    line: _dom,
    lat: 35.9038,
    lon: 126.6158,
    dur: 60,
    utc: 9,
  ),
  Origin(
    key: 'WJU',
    label: '원주공항',
    mode: 'air',
    line: _dom,
    lat: 37.4381,
    lon: 127.9604,
    dur: 70,
    utc: 9,
  ),
  Origin(
    key: 'KPO',
    label: '포항경주공항',
    mode: 'air',
    line: _dom,
    lat: 35.9879,
    lon: 129.4203,
    dur: 60,
    utc: 9,
  ),
  Origin(
    key: 'HIN',
    label: '사천공항 (진주)',
    mode: 'air',
    line: _dom,
    lat: 35.0886,
    lon: 128.0704,
    dur: 50,
    utc: 9,
  ),
  Origin(
    key: 'YNY',
    label: '양양공항',
    mode: 'air',
    line: _dom,
    lat: 38.0613,
    lon: 128.669,
    dur: 75,
    utc: 9,
  ),
];

/// air-routes.ts INTERNATIONAL_AIR_ORIGINS — by weekly Jeju arrivals
/// (2026-11-22 ~ 11-28).
const internationalAirOrigins = <Origin>[
  Origin(
    key: 'PVG',
    label: '상하이 푸둥공항',
    mode: 'air',
    line: _intl,
    lat: 31.1443,
    lon: 121.8083,
    dur: 90,
    utc: 8,
  ),
  Origin(
    key: 'TPE',
    label: '타이베이 타오위안공항',
    mode: 'air',
    line: _intl,
    lat: 25.0797,
    lon: 121.2342,
    dur: 120,
    utc: 8,
  ),
  Origin(
    key: 'HKG',
    label: '홍콩공항',
    mode: 'air',
    line: _intl,
    lat: 22.308,
    lon: 113.9185,
    dur: 180,
    utc: 8,
  ),
  Origin(
    key: 'HGH',
    label: '항저우공항',
    mode: 'air',
    line: _intl,
    lat: 30.2295,
    lon: 120.4344,
    dur: 100,
    utc: 8,
  ),
  Origin(
    key: 'SIN',
    label: '싱가포르 창이공항',
    mode: 'air',
    line: _intl,
    lat: 1.3644,
    lon: 103.9915,
    dur: 360,
    utc: 8,
  ),
  Origin(
    key: 'NKG',
    label: '난징공항',
    mode: 'air',
    line: _intl,
    lat: 31.742,
    lon: 118.862,
    dur: 110,
    utc: 8,
  ),
  Origin(
    key: 'PKX',
    label: '베이징 다싱공항',
    mode: 'air',
    line: _intl,
    lat: 39.5098,
    lon: 116.4105,
    dur: 125,
    utc: 8,
  ),
  Origin(
    key: 'KHH',
    label: '가오슝공항',
    mode: 'air',
    line: _intl,
    lat: 22.5771,
    lon: 120.35,
    dur: 145,
    utc: 8,
  ),
  Origin(
    key: 'PEK',
    label: '베이징 서우두공항',
    mode: 'air',
    line: _intl,
    lat: 40.0801,
    lon: 116.5846,
    dur: 125,
    utc: 8,
  ),
  Origin(
    key: 'SHE',
    label: '선양공항',
    mode: 'air',
    line: _intl,
    lat: 41.6398,
    lon: 123.4834,
    dur: 110,
    utc: 8,
  ),
  Origin(
    key: 'FUK',
    label: '후쿠오카공항',
    mode: 'air',
    line: _intl,
    lat: 33.5859,
    lon: 130.451,
    dur: 65,
    utc: 9,
  ),
  Origin(
    key: 'KIX',
    label: '오사카 간사이공항',
    mode: 'air',
    line: _intl,
    lat: 34.4347,
    lon: 135.244,
    dur: 100,
    utc: 9,
  ),
  Origin(
    key: 'WUX',
    label: '우시공항',
    mode: 'air',
    line: _intl,
    lat: 31.4944,
    lon: 120.4292,
    dur: 95,
    utc: 8,
  ),
  Origin(
    key: 'NGB',
    label: '닝보공항',
    mode: 'air',
    line: _intl,
    lat: 29.8267,
    lon: 121.4619,
    dur: 95,
    utc: 8,
  ),
  Origin(
    key: 'NRT',
    label: '도쿄 나리타공항',
    mode: 'air',
    line: _intl,
    lat: 35.772,
    lon: 140.3929,
    dur: 135,
    utc: 9,
  ),
  Origin(
    key: 'SZX',
    label: '선전공항',
    mode: 'air',
    line: _intl,
    lat: 22.6393,
    lon: 113.8107,
    dur: 180,
    utc: 8,
  ),
  Origin(
    key: 'CAN',
    label: '광저우공항',
    mode: 'air',
    line: _intl,
    lat: 23.3924,
    lon: 113.2988,
    dur: 180,
    utc: 8,
  ),
  Origin(
    key: 'YTY',
    label: '양저우 타이저우공항',
    mode: 'air',
    line: _intl,
    lat: 32.5617,
    lon: 119.7198,
    dur: 100,
    utc: 8,
  ),
  Origin(
    key: 'SJW',
    label: '스자좡공항',
    mode: 'air',
    line: _intl,
    lat: 38.2807,
    lon: 114.6973,
    dur: 140,
    utc: 8,
  ),
  Origin(
    key: 'TAO',
    label: '칭다오공항',
    mode: 'air',
    line: _intl,
    lat: 36.3617,
    lon: 120.088,
    dur: 95,
    utc: 8,
  ),
  Origin(
    key: 'RMQ',
    label: '타이중공항',
    mode: 'air',
    line: _intl,
    lat: 24.2647,
    lon: 120.6208,
    dur: 130,
    utc: 8,
  ),
  Origin(
    key: 'DAD',
    label: '다낭공항',
    mode: 'air',
    line: _intl,
    lat: 16.0439,
    lon: 108.1993,
    dur: 260,
    utc: 7,
  ),
];

/// AIR_ORIGINS.
const airOrigins = <Origin>[...domesticAirOrigins, ...internationalAirOrigins];

/// jeju.ts SHIP_ORIGINS.
const shipOrigins = <Origin>[
  Origin(
    key: 'wando',
    label: '완도항',
    mode: 'ship',
    lat: 34.3139,
    lon: 126.752,
    dur: 150,
    airlines: '한일고속 (실버클라우드·블루나래)',
    freq: '2~3회/일',
    first: '02:30 무렵',
    last: '15:00 무렵',
    note: '1시간 30분 – 2시간 50분 (선박별)',
  ),
  Origin(
    key: 'mokpo',
    label: '목포항',
    mode: 'ship',
    lat: 34.7826,
    lon: 126.3836,
    dur: 270,
    airlines: '씨월드고속훼리 (퀸제누비아·퀸메리)',
    freq: '2~3회/일',
    first: '01:00 무렵',
    last: '09:00 무렵',
    note: '약 4시간 30분',
  ),
  Origin(
    key: 'nokdong',
    label: '고흥 녹동항',
    mode: 'ship',
    lat: 34.5236,
    lon: 127.1383,
    dur: 220,
    airlines: '남해고속 (아리온제주)',
    freq: '1회/일',
    first: '09:00 무렵',
    note: '약 3시간 40분',
  ),
  Origin(
    key: 'yeosu',
    label: '여수항',
    mode: 'ship',
    lat: 34.7383,
    lon: 127.7478,
    dur: 330,
    airlines: '한일고속 (골드스텔라)',
    freq: '1회/일',
    first: '01:40 무렵',
    note: '약 5시간 30분',
  ),
  Origin(
    key: 'busan',
    label: '부산항',
    mode: 'ship',
    lat: 35.1044,
    lon: 129.0399,
    dur: 720,
    airlines: '엠에스페리 (뉴스타)',
    freq: '주 3~6회',
    first: '19:00 무렵',
    note: '약 12시간 (야간)',
  ),
  Origin(
    key: 'incheon',
    label: '인천항',
    mode: 'ship',
    lat: 37.4495,
    lon: 126.6153,
    dur: 810,
    airlines: '하이덱스스토리지 (비욘드트러스트)',
    freq: '주 3회',
    first: '19:00 무렵',
    note: '약 13시간 30분 (야간)',
  ),
];

/// ORIGINS.
const origins = <Origin>[...airOrigins, ...shipOrigins];

/// originOf — falls back to the first origin of the mode.
Origin originOf(String key, String mode) {
  for (final o in origins) {
    if (o.key == key && o.mode == mode) return o;
  }
  return mode == 'air' ? airOrigins.first : shipOrigins.first;
}

/// timeOptions — 'HH:MM' every 30 minutes from [fromH] to [toH] inclusive.
List<String> timeOptions(int fromH, int toH) => [
  for (var m = fromH * 60; m <= toH * 60; m += 30)
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}',
];

/// air-routes.ts — minutes KST is ahead of the origin's local time.
int behindKst(Origin? o) =>
    o != null && o.isInternational && o.utc != null ? (9 - o.utc!) * 60 : 0;

/// International arrival prep (deplane · immigration · customs), minutes.
const internationalArrivalPrep = 60;

/// Airport buffer before an international departure.
int internationalDepartureBuffer(bool driving) => driving ? 120 : 100;

/// Live flight data window: 3 days before to 6 days after today.
bool inLiveWindow(String date, String today) {
  final a = DateTime.tryParse(date), b = DateTime.tryParse(today);
  if (a == null || b == null) return false;
  final days = a.difference(b).inHours / 24;
  return days >= -3 && days <= 6;
}

/// air-routes.ts AIR_COPY (i18n keys with {n}/{hm} placeholders).
const airCopy = (
  board: '출발 · 국제선 탑승',
  arrivalPrep: '하기·입국심사·세관 {n}분',
  localTime: '현지 시각 (한국 {hm})',
  returnBoard: '여행지 출발 · 국제선 탑승 (렌터카 반납·출국 수속 여유 {n}분)',
  plannedArrival: '정기 스케줄 제주 도착 시각 반영',
);
