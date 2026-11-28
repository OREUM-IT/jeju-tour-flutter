/// 항공편 · 배편 운항 확인 (client/features/course/LiveTransport.tsx) — the
/// lookup request and how an applied flight/ferry changes the draft.
///
/// Lookups run only when the traveller presses 「운항정보 조회」; ferry schedules
/// are never auto-queried.
library;

import '../../../data/static/origins.dart';
import '../../../models/course_draft.dart';
import '../../../models/transport.dart';
import 'schedule.dart';

/// 'live' | 'plan' (실시간 운항 · 정기 스케줄).
enum AirLookup { live, plan }

const airLookups = {AirLookup.live: '실시간 운항', AirLookup.plan: '정기 스케줄'};

/// 'schedule' | 'forecast' (ferries).
enum FerryKind { schedule, forecast }

/// AirOrigins.tsx AIR_UI_COPY.
abstract final class AirUiCopy {
  static const depTime = '출발 시각 (현지 시각, 항공편 출발)';
  static const intlNote =
      '국제선은 제주 도착 뒤 입국심사·세관 시간을 더하고, 마지막 날은 출국 수속 여유(약 2시간)를 뺀 시각까지 일정을 마쳐요. 여권과 입국 서류를 미리 확인하세요.';
  static const lookupKind = '항공편 정보 종류';
  static const planNote =
      '정기 운항 스케줄은 요일별 예정 편이에요. 실제 운항·지연·결항은 여행 6일 전부터 실시간 운항으로 확인하세요.';
  static const planApplied = '정기 스케줄 기준 시각입니다. 출발 전 실시간 운항으로 다시 확인해 주세요.';
  static const planChain = '정기 운항 스케줄 기준 시각을 반영했어요. 실제 운항·지연은 출발 전 다시 확인해 주세요.';
  static const planned = '정기편 운항 예정';
}

const ships = [
  '실버클라우드', '퀸제누비아', '퀸제누비아2', '한일골드스텔라', '아리온제주', '블루레이1호', //
  '블루레이2호', '블루레이3호', '마라도1호', '송악산102호', '송림블루오션',
];
const defaultShip = {
  'wando': '실버클라우드',
  'mokpo': '퀸제누비아2',
  'yeosu': '한일골드스텔라',
  'nokdong': '아리온제주',
};
const _port = {
  'wando': '완도',
  'mokpo': '목포',
  'yeosu': '여수',
  'nokdong': '녹동',
  'busan': '부산',
  'incheon': '인천',
};

/// The lookup context of the current draft.
class LookupContext {
  LookupContext(this.d, this.direction, this.today);
  final CourseDraft d;
  final TransportDirection direction;
  final String today;
  bool get inbound => direction == TransportDirection.inbound;
  String get mode => d.wide == WideMode.air ? 'air' : 'ship';
  String get date =>
      (inbound ? d.startDate : (d.endDate ?? d.startDate)) ?? today;
  String get origin => inbound ? d.origin : (d.originEnd ?? d.origin);

  /// Live data for D−3..D+6, else the regular schedule (until picked).
  AirLookup airKind(AirLookup? picked) =>
      picked ?? (inLiveWindow(date, today) ? AirLookup.live : AirLookup.plan);

  /// The request path (relative to /api).
  String path({
    AirLookup? airPick,
    String flight = '',
    String ship = '',
    FerryKind kind = FerryKind.schedule,
  }) {
    final q = <String, String>{'date': date};
    String p;
    if (mode == 'air') {
      q['direction'] = direction.wire;
      q['airport'] = origin;
      if (flight.trim().isNotEmpty) q['flight'] = flight.trim();
      p = airKind(airPick) == AirLookup.plan ? 'schedule' : 'flights';
    } else if (kind == FerryKind.forecast) {
      p = 'ferry-forecast';
    } else {
      q['vessel'] = ship.trim();
      p = 'ferries';
    }
    return '/course/transport/$p?${Uri(queryParameters: q).query}';
  }

  /// canApply — a ferry must link Jeju with the chosen mainland port.
  bool canApply(
    TransportResult<Object> data,
    Object x, {
    FerryKind kind = FerryKind.schedule,
  }) {
    final blocked = x is FlightInfo
        ? x.blocked
        : x is FerryInfo
        ? x.blocked
        : true;
    if (data.stale ||
        blocked ||
        (kind == FerryKind.forecast && mode == 'ship')) {
      return false;
    }
    if (x is FlightInfo) return true;
    final f = x as FerryInfo;
    final mainland = _port[origin];
    return f.time != null &&
        mainland != null &&
        (inbound
            ? f.to == '제주' && f.from.contains(mainland)
            : f.from == '제주' && f.to.contains(mainland));
  }

  /// apply — the draft after applying [x]. Inbound flights set
  /// depTime = arrival − dur − behindKst; ferries set the sailing time.
  CourseDraft? apply(TransportResult<Object> data, Object x) {
    final checkedAt = data.checkedAt;
    final blocked = x is FlightInfo ? x.blocked : (x as FerryInfo).blocked;
    if (checkedAt == null || data.stale || blocked) return null;
    final String? time = x is FlightInfo
        ? (inbound ? (x.estimated ?? x.scheduled) : x.scheduled)
        : (x as FerryInfo).time;
    if (time == null || time.isEmpty) return null;
    final selection = AppliedTransport(
      mode: mode,
      direction: direction,
      date: date,
      origin: origin,
      time: time,
      name: x is FlightInfo ? x.flight : (x as FerryInfo).vessel,
      checkedAt: checkedAt,
      planned: x is FlightInfo && x.planned,
    );
    var next = inbound
        ? d.copyWith(
            inboundTransport: selection,
            depTime: mode == 'ship'
                ? time
                : departureFor(originOf(origin, 'air'), time),
          )
        : d.copyWith(outboundTransport: selection, retTime: time);
    if (d.startDate == null) {
      next = next.copyWith(startDate: date, endDate: date);
    }
    return next;
  }
}
