/// 제주 등록 렌터카 업체 — 일정의 인수·반납 시간 추정 (src/shared/rentals.ts).
///
/// Only the rules the schedule needs. The company list and its filters
/// (GET /api/course/rentals, RentalFinder.tsx) are not ported: a plan carries
/// the company chosen on the web as [RentalChoice] (models/course_draft.dart).
library;

import 'dart:math' as math;

import '../../../models/course_place.dart' show LatLon;

/// kmBetween — 두 좌표 사이 직선거리(km).
double kmBetween(LatLon a, LatLon b) {
  const r = math.pi / 180;
  final dLat = (b.lat - a.lat) * r, dLon = (b.lon - a.lon) * r;
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(a.lat * r) *
          math.cos(b.lat * r) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * 6371 * math.asin(math.sqrt(h));
}

/// shuttleMinutes — 공항·항구에서 업체 사무소까지 셔틀·차량 이동(분):
/// 직선거리 × 1.35 도로 계수, 시속 30km(시내), 최소 5분.
int shuttleMinutes(double km) => math.max(5, (km * 1.35 / 30 * 60).round());

/// pickupMinutes — 인수: 셔틀 탑승장 대기 10분 + 이동 + 계약·차량 점검 15분.
int pickupMinutes(double km) => 10 + shuttleMinutes(km) + 15;

/// returnMinutes — 반납: 차량 점검 10분 + 셔틀 대기 10분 + 이동
/// (공항 수속 시간은 따로 더한다).
int returnMinutes(double km) => 10 + 10 + shuttleMinutes(km);
