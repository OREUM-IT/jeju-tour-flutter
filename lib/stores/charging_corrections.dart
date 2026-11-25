import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../models/course_place.dart';
import '../models/hub.dart';
import '../models/json.dart';

/// Reviewed charging-station coordinate repairs
/// (src/charging-location-corrections.ts + shared/charging-location-repairs.json,
/// reviewed 2026-11-17). Match the original Hub identity, never just a name.
///
/// The repair table (assets/data/charging-location-repairs.json, ~33 KB) is
/// loaded lazily like the web chunk: until [load] completes, [refresh] returns
/// places unchanged.
class ChargingCorrections {
  ChargingCorrections._();
  static final instance = ChargingCorrections._();

  static const assetPath = 'assets/data/charging-location-repairs.json';
  static const _locationFactLabels = {
    '운영사',
    '충전소 등록번호',
    '설치 위치',
    '지도 위치 기준',
    '위치 확인 출처',
    '위치 확인일',
    '설치 사진',
  };

  Map<String, JsonMap>? _reviewed;
  Future<void>? _loading;
  bool get loaded => _reviewed != null;

  /// Loads the bundled table once (safe to call repeatedly).
  Future<void> load({AssetBundle? bundle}) {
    if (_reviewed != null) return Future.value();
    return _loading ??= (bundle ?? rootBundle)
        .loadString(assetPath)
        .then((s) => useTable(jsonDecode(s)))
        .whenComplete(() => _loading = null);
  }

  /// Installs a table (tests, or a pre-decoded asset).
  void useTable(Object? rows) {
    _reviewed = {
      for (final r in asMaps(rows))
        if (r['id'] is String) r['id'] as String: r,
    };
  }

  bool _fact(HubRecord r, String label, Object? value) =>
      r.facts.any((f) => f.label == label && f.value == value);

  HubRecord _repairAuditedPoint(HubRecord record) {
    final fix = _reviewed?[record.id];
    if (fix == null ||
        record.name != fix['name'] ||
        record.lat != asDoubleOrNull(fix['beforeLat']) ||
        record.lon != asDoubleOrNull(fix['beforeLon']) ||
        (record.address.isNotEmpty && record.address != fix['address']) ||
        !_fact(record, '급속 충전기 수', fix['fast']) ||
        !_fact(record, '완속 충전기 수', fix['slow'])) {
      return record;
    }
    return record.copyWith(
      address: asString(fix['address']),
      lat: asDouble(fix['lat']),
      lon: asDouble(fix['lon']),
      facts: [
        ...record.facts.where((f) => !_locationFactLabels.contains(f.label)),
        const HubFact('운영사', '한국전력'),
        HubFact('충전소 등록번호', 'KEPCO PLUG ${fix['stationId']}'),
        HubFact('설치 위치', asString(fix['installation'])),
        const HubFact('지도 위치 기준', '한국전력 등록 충전구역 좌표 (현장 실측 아님)'),
        const HubFact(
          '위치 확인 출처',
          '한국전력 KEPCO PLUG · 운영사 등록 좌표',
          'https://plug.kepco.co.kr/map',
        ),
        const HubFact('위치 확인일', '2026-11-17'),
        HubFact('설치 사진', '한국전력 공식 사진 보기', asString(fix['photoUrl'])),
      ],
    );
  }

  static const _pyoseonId = 'hub-charging-3f69f8c919ccdb3211843077';

  /// correctChargingLocation (server-side record fix; only the Pyoseon
  /// fallback is needed on the client).
  HubRecord correctRecord(HubRecord record) {
    if (record.apiKind != HubKind.charging || record.source != 'api-charging') {
      return record;
    }
    final reviewed = _repairAuditedPoint(record);
    if (!identical(reviewed, record)) return reviewed;
    final lat = record.lat, lon = record.lon;
    if (lat != null &&
        lon != null &&
        lat >= 33 &&
        lat <= 34 &&
        lon >= 126 &&
        lon <= 127) {
      return record;
    }
    // Only the 표선공영주차장 fallback (fast 3, slow 0) is relevant to stored places.
    if (record.id != _pyoseonId ||
        record.name != '표선공영주차장' ||
        !_fact(record, '급속 충전기 수', '3') ||
        !_fact(record, '완속 충전기 수', '0')) {
      return record;
    }
    return record.copyWith(
      address: record.address.isNotEmpty
          ? record.address
          : '제주특별자치도 서귀포시 표선면 표선중앙로 74-1',
      lat: 33.32635425121086,
      lon: 126.83175666442537,
      facts: [
        ...record.facts,
        const HubFact('운영사', '한국전력'),
        const HubFact('충전소 등록번호', 'KP004707'),
        const HubFact('설치 위치', '상부 옥외 주차장 · 난간 앞 급속 충전기 3대 (한국전력 설치사진 확인)'),
        const HubFact('지도 위치 기준', '한국전력 등록 충전구역 좌표 · 설치사진 대조 (현장 실측 아님)'),
        const HubFact(
          '위치 확인 출처',
          '한국전력 KEPCO PLUG (등록 좌표·충전기 3대·설치사진)',
          'https://plug.kepco.co.kr/map',
        ),
        const HubFact('위치 확인일', '2026-11-17'),
        const HubFact(
          '설치 사진',
          '한국전력 공식 사진 보기',
          'https://evc.kepco.co.kr/file/getImage.do?atflId=CDA5E509E0DE7309993C30285AE8B5&atflSeqno=1&evcosAtflTpCd=EF01',
        ),
      ],
    );
  }

  /// refreshStoredChargingLocation — upgrades a stored/catalogue place whose
  /// exact reviewed point is known. Other places are returned as-is.
  CoursePlace refresh(CoursePlace place) {
    final hub = place.hub;
    if (hub == null ||
        hub.kind != HubKind.charging ||
        hub.recordId != place.id) {
      return place;
    }
    final reviewed = _reviewed?[place.id];
    if (reviewed != null) {
      final original = HubRecord(
        id: place.id,
        name: place.name,
        apiKind: HubKind.charging,
        kind: 'charging',
        source: 'api-charging',
        address: hub.address,
        asOf: hub.asOf,
        facts: hub.facts,
        lat: place.lat,
        lon: place.lon,
      );
      final fixed = _repairAuditedPoint(original);
      if (!identical(fixed, original)) {
        return place.copyWith(
          lat: fixed.lat,
          lon: fixed.lon,
          zone: asString(reviewed['zone'], place.zone),
          hub: hub.copyWith(address: fixed.address, facts: fixed.facts),
        );
      }
    }
    if (place.id != _pyoseonId ||
        place.lat != 33.32624 ||
        place.lon != 126.83177 ||
        !hub.facts.any(
          (f) =>
              f.label == '지도 위치 기준' &&
              f.value == '공유누리 주차빌딩 위치 · 개별 충전 주차면 좌표 아님',
        )) {
      return place;
    }
    final row = correctRecord(
      HubRecord(
        id: place.id,
        name: place.name,
        apiKind: HubKind.charging,
        kind: 'charging',
        source: 'api-charging',
        address: hub.address,
        asOf: hub.asOf,
        facts: hub.facts
            .where((f) => !_locationFactLabels.contains(f.label))
            .toList(),
      ),
    );
    if (row.lat == null || row.lon == null) return place;
    return place.copyWith(
      lat: row.lat,
      lon: row.lon,
      hub: hub.copyWith(address: row.address, facts: row.facts),
    );
  }
}
