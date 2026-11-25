import 'course_place.dart';
import 'json.dart';

/// Source of a Hub catalogue (HubSource).
class HubSource {
  const HubSource(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get title => asString(raw['title']);
  String get url => asString(raw['url']);
  int get rows => asInt(raw['rows']);
  String get retrieved => asString(raw['retrieved']);
}

/// One public-data record (src/shared/hub-types.ts HubRecord).
class HubRecord {
  const HubRecord({
    required this.id,
    required this.kind,
    required this.name,
    required this.source,
    required this.address,
    required this.asOf,
    this.lat,
    this.lon,
    this.phone,
    this.start,
    this.end,
    this.facts = const [],
    this.placeId,
    this.apiKind,
    this.historical = false,
    this.month,
    this.kid,
  });
  final String id;
  final String kind;
  final String name;
  final String source;
  final String address;
  final String asOf;
  final double? lat;
  final double? lon;
  final String? phone;
  final String? start;
  final String? end;
  final List<HubFact> facts;

  /// Set only when identity is corroborated (never a fuzzy-name match).
  final String? placeId;
  final HubKind? apiKind;

  /// Dated statistical/schedule archive, never live availability.
  final bool historical;
  final String? month;
  final String? kid;

  factory HubRecord.fromJson(Object? json) {
    final m = asMap(json);
    return HubRecord(
      id: asString(m['id']),
      kind: asString(m['kind']),
      name: asString(m['name']),
      source: asString(m['source']),
      address: asString(m['address']),
      asOf: asString(m['asOf']),
      lat: asDoubleOrNull(m['lat']),
      lon: asDoubleOrNull(m['lon']),
      phone: asStringOrNull(m['phone']),
      start: asStringOrNull(m['start']),
      end: asStringOrNull(m['end']),
      facts: asList(m['facts']).map(HubFact.fromJson).toList(),
      placeId: asStringOrNull(m['placeId']),
      apiKind: enumByName(HubKind.values, m['apiKind']),
      historical: asBool(m['historical']),
      month: asStringOrNull(m['month']),
      kid: asStringOrNull(m['kid']),
    );
  }

  JsonMap toJson() => compact({
    'id': id,
    'kind': kind,
    'name': name,
    'source': source,
    'address': address,
    'asOf': asOf,
    'lat': lat,
    'lon': lon,
    'phone': phone,
    'start': start,
    'end': end,
    'facts': facts.map((f) => f.toJson()).toList(),
    'placeId': placeId,
    'apiKind': apiKind?.name,
    if (historical) 'historical': true,
    'month': month,
    'kid': kid,
  });

  HubRecord copyWith({
    String? address,
    double? lat,
    double? lon,
    List<HubFact>? facts,
  }) => HubRecord(
    id: id,
    kind: kind,
    name: name,
    source: source,
    address: address ?? this.address,
    asOf: asOf,
    lat: lat ?? this.lat,
    lon: lon ?? this.lon,
    phone: phone,
    start: start,
    end: end,
    facts: facts ?? this.facts,
    placeId: placeId,
    apiKind: apiKind,
    historical: historical,
    month: month,
    kid: kid,
  );
}

/// course-catalogue.ts hubRecordCanLocate — address or coordinates present
/// (lodging also needs '영업/정상').
bool hubRecordCanLocate(HubRecord r) {
  final located =
      r.address.trim().isNotEmpty ||
      (r.lat != null && r.lon != null && r.lat!.isFinite && r.lon!.isFinite);
  if (!located) return false;
  if (r.apiKind != HubKind.lodging) return true;
  for (final f in r.facts) {
    if (f.label == '자료상 영업 상태') return f.value == '영업/정상';
  }
  return false;
}

/// GET /api/course/catalogue/:kind (HubCatalogue).
class HubCatalogue {
  const HubCatalogue(this.raw, this.places, this.unlocated);
  final JsonMap raw;
  final List<CoursePlace> places;
  final List<HubRecord> unlocated;
  bool get configured => asBool(raw['configured']);

  /// 'ok' | 'key_missing' | 'auth_failed' | 'quota_exceeded' | 'unavailable'.
  String get status => asString(raw['status']);
  HubSource get source => HubSource(asMap(raw['source']));
  String get fetchedAt => asString(raw['fetchedAt']);
  bool get cached => asBool(raw['cached']);
  bool get complete => asBool(raw['complete']);
  int? get total => asIntOrNull(raw['total']);
  bool get stale => asBool(raw['stale']);

  factory HubCatalogue.fromJson(Object? json) {
    final m = asMap(json);
    return HubCatalogue(
      m,
      CoursePlace.listFrom(m['places']),
      asList(m['unlocated']).map(HubRecord.fromJson).toList(),
    );
  }
}
