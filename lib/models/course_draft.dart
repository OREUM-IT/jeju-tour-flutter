import 'dart:convert';

import 'course_place.dart';
import 'json.dart';
import 'transport.dart';

/// 광역 교통 'air' | 'ship' | 'own' (jeju.ts WideMode).
enum WideMode { air, ship, own }

/// 섬 안 교통 'driving' | 'transit' | 'own' (jeju.ts LocalMode).
enum LocalMode { driving, transit, own }

/// i18n keys (jeju.ts WIDE_LABEL / LOCAL_LABEL).
const wideLabel = {WideMode.air: '항공', WideMode.ship: '배', WideMode.own: '자가용'};
const localLabel = {
  LocalMode.driving: '렌트카',
  LocalMode.transit: '대중교통',
  LocalMode.own: '자가용',
};

/// store.ts MAX_PLAN_NAME.
const maxPlanName = 40;

const _unset = Object();

/// 담은 코스 (client/features/course/store.ts CourseDraft).
class CourseDraft {
  const CourseDraft({
    this.placeIds = const [],
    this.name = '',
    this.startDate,
    this.endDate,
    this.wide = WideMode.air,
    this.origin = 'GMP',
    this.originEnd,
    this.depTime = '08:00',
    this.retTime = '19:00',
    this.local = LocalMode.driving,
    this.inboundTransport,
    this.outboundTransport,
    this.resident,
    this.stayOv = const {},
    this.planId,
  });

  /// Course order (stays included; the schedule uses them as lodging only).
  final List<String> placeIds;
  final String name;
  final String? startDate;
  final String? endDate;
  final WideMode wide;
  final String origin;
  final String? originEnd;
  final String depTime;
  final String retTime;
  final LocalMode local;
  final AppliedTransport? inboundTransport;
  final AppliedTransport? outboundTransport;

  /// Own car: true resident (island-only) · false car ferry · null undecided.
  final bool? resident;

  /// Per-place stay override in minutes (15–600).
  final Map<String, num> stayOv;

  /// Saved plan currently shown.
  final String? planId;

  /// EMPTY_DRAFT.
  static const empty = CourseDraft();

  /// parseDraft — every field validated; wrong values become defaults.
  factory CourseDraft.parse(Object? raw) {
    final r = asMap(raw);
    final ids = <String>{...asList(r['placeIds']).whereType<String>()}.toList();
    final stayOv = <String, num>{};
    for (final e in asMap(r['stayOv']).entries) {
      final v = e.value;
      if (v is num && v.isFinite && v >= 15 && v <= 600) stayOv[e.key] = v;
    }
    final wide = r['wide'] == 'ship'
        ? WideMode.ship
        : r['wide'] == 'own'
        ? WideMode.own
        : WideMode.air;
    final local = r['local'] == 'transit'
        ? LocalMode.transit
        : r['local'] == 'own'
        ? LocalMode.own
        : LocalMode.driving;
    String? iso(Object? v) =>
        v is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v) ? v : null;
    String hhmm(Object? v, String d) =>
        v is String && RegExp(r'^\d{2}:\d{2}$').hasMatch(v) ? v : d;
    final name = r['name'] is String ? r['name'] as String : '';
    return CourseDraft(
      placeIds: ids,
      name: name.length > maxPlanName ? name.substring(0, maxPlanName) : name,
      startDate: iso(r['startDate']),
      endDate: iso(r['endDate']),
      wide: wide,
      origin: r['origin'] is String ? r['origin'] as String : 'GMP',
      originEnd: r['originEnd'] is String ? r['originEnd'] as String : null,
      depTime: hhmm(r['depTime'], '08:00'),
      retTime: hhmm(r['retTime'], '19:00'),
      inboundTransport: AppliedTransport.parse(r['inboundTransport']),
      outboundTransport: AppliedTransport.parse(r['outboundTransport']),
      local: wide == WideMode.own
          ? LocalMode.own
          : local == LocalMode.own
          ? LocalMode.driving
          : local,
      resident: r['resident'] is bool ? r['resident'] as bool : null,
      stayOv: stayOv,
      planId: r['planId'] is String ? r['planId'] as String : null,
    );
  }

  /// Same keys/order as the web object (undefined transports omitted).
  JsonMap toJson() => {
    'placeIds': placeIds,
    'name': name,
    'startDate': startDate,
    'endDate': endDate,
    'wide': wide.name,
    'origin': origin,
    'originEnd': originEnd,
    'depTime': depTime,
    'retTime': retTime,
    if (inboundTransport != null)
      'inboundTransport': inboundTransport!.toJson(),
    if (outboundTransport != null)
      'outboundTransport': outboundTransport!.toJson(),
    'local': local.name,
    'resident': resident,
    'stayOv': stayOv,
    'planId': planId,
  };

  /// `{...draft, ...patch}`. Nullable fields accept an explicit null.
  CourseDraft copyWith({
    List<String>? placeIds,
    String? name,
    Object? startDate = _unset,
    Object? endDate = _unset,
    WideMode? wide,
    String? origin,
    Object? originEnd = _unset,
    String? depTime,
    String? retTime,
    LocalMode? local,
    Object? inboundTransport = _unset,
    Object? outboundTransport = _unset,
    Object? resident = _unset,
    Map<String, num>? stayOv,
    Object? planId = _unset,
  }) => CourseDraft(
    placeIds: placeIds ?? this.placeIds,
    name: name ?? this.name,
    startDate: identical(startDate, _unset)
        ? this.startDate
        : startDate as String?,
    endDate: identical(endDate, _unset) ? this.endDate : endDate as String?,
    wide: wide ?? this.wide,
    origin: origin ?? this.origin,
    originEnd: identical(originEnd, _unset)
        ? this.originEnd
        : originEnd as String?,
    depTime: depTime ?? this.depTime,
    retTime: retTime ?? this.retTime,
    local: local ?? this.local,
    inboundTransport: identical(inboundTransport, _unset)
        ? this.inboundTransport
        : inboundTransport as AppliedTransport?,
    outboundTransport: identical(outboundTransport, _unset)
        ? this.outboundTransport
        : outboundTransport as AppliedTransport?,
    resident: identical(resident, _unset) ? this.resident : resident as bool?,
    stayOv: stayOv ?? this.stayOv,
    planId: identical(planId, _unset) ? this.planId : planId as String?,
  );

  /// store.ts planKey — equal keys mean 「저장됨」.
  String get planKey {
    final keys = stayOv.keys.toList()..sort();
    return jsonEncode({
      'ti': inboundTransport?.toJson(),
      'to': outboundTransport?.toJson(),
      'ids': placeIds,
      's': startDate,
      'e': endDate,
      'w': wide.name,
      'o': origin,
      'oe': originEnd,
      'dt': depTime,
      'rt': retTime,
      'l': local.name,
      'r': resident,
      'ov': [
        for (final k in keys) [k, stayOv[k]],
      ],
    });
  }

  @override
  bool operator ==(Object other) =>
      other is CourseDraft &&
      other.planKey == planKey &&
      other.name == name &&
      other.planId == planId;
  @override
  int get hashCode => Object.hash(planKey, name, planId);
}

/// A saved course plan (store.ts SavedPlan).
class SavedPlan {
  const SavedPlan({
    required this.id,
    required this.name,
    required this.savedAt,
    required this.draft,
    this.cloud = false,
    this.places,
  });
  final String id;
  final String name;

  /// Epoch milliseconds.
  final int savedAt;
  final CourseDraft draft;
  final bool cloud;

  /// Hub places the plan needs (validated by parseHubPlaces).
  final List<CoursePlace>? places;

  JsonMap toJson() => {
    'id': id,
    'name': name,
    'savedAt': savedAt,
    'draft': draft.toJson(),
    if (cloud) 'cloud': true,
    if (places != null) 'places': places!.map((p) => p.toJson()).toList(),
  };
}
