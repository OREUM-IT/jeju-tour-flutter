import 'json.dart';

/// 장소 분류 (src/shared/types.ts CourseCat). Wire names are the enum names.
enum CourseCat {
  herit,
  art,
  heal,
  activity,
  leisure,
  sea,
  food,
  cafe,
  stay,
  hike,
}

/// 한국관광 100선 · 유네스코 · 열린관광지 · 무장애 여행지 · 드라마 촬영지.
enum CourseBadge { k100, unesco, bf, bfj, drama }

/// The 지도 tab's label filters that are not place data (PlaceBadge 'pop' ·
/// 'marked' in CourseMapTab.tsx): 인기 관광지 (popRank) and 관심 (찜).
/// `?badge=pop|marked` next to the [CourseBadge] names.
enum ListBadge { pop, marked }

/// Hub (공공자료) place kinds (src/shared/hub-types.ts HubApiKind).
enum HubKind { oreum, camping, lodging, charging, fuel }

/// `{lat, lon}`.
class LatLon {
  const LatLon(this.lat, this.lon);
  final double lat;
  final double lon;
  bool get isFinite => lat.isFinite && lon.isFinite;
  factory LatLon.fromJson(Object? json) {
    final m = asMap(json);
    return LatLon(
      asDouble(m['lat'], double.nan),
      asDouble(m['lon'], double.nan),
    );
  }
  JsonMap toJson() => {'lat': lat, 'lon': lon};
  @override
  bool operator ==(Object other) =>
      other is LatLon && other.lat == lat && other.lon == lon;
  @override
  int get hashCode => Object.hash(lat, lon);
}

/// `{label, value, url?}` fact row of a Hub record.
class HubFact {
  const HubFact(this.label, this.value, [this.url]);
  final String label;
  final String value;
  final String? url;
  factory HubFact.fromJson(Object? json) {
    final m = asMap(json);
    return HubFact(
      asString(m['label']),
      asString(m['value']),
      asStringOrNull(m['url']),
    );
  }
  JsonMap toJson() => compact({'label': label, 'value': value, 'url': url});
  @override
  bool operator ==(Object other) =>
      other is HubFact &&
      other.label == label &&
      other.value == value &&
      other.url == url;
  @override
  int get hashCode => Object.hash(label, value, url);
}

/// `CoursePlace.hub` — public-data identity.
class PlaceHub {
  const PlaceHub({
    required this.kind,
    required this.recordId,
    required this.address,
    required this.asOf,
    this.facts = const [],
  });
  final HubKind kind;
  final String recordId;
  final String address;
  final String asOf;
  final List<HubFact> facts;
  static PlaceHub? fromJson(Object? json) {
    final m = asMapOrNull(json);
    final kind = enumByName(HubKind.values, m?['kind']);
    if (m == null || kind == null) return null;
    return PlaceHub(
      kind: kind,
      recordId: asString(m['recordId']),
      address: asString(m['address']),
      asOf: asString(m['asOf']),
      facts: asList(m['facts']).map(HubFact.fromJson).toList(),
    );
  }

  PlaceHub copyWith({String? address, List<HubFact>? facts}) => PlaceHub(
    kind: kind,
    recordId: recordId,
    address: address ?? this.address,
    asOf: asOf,
    facts: facts ?? this.facts,
  );

  JsonMap toJson() => {
    'kind': kind.name,
    'recordId': recordId,
    'address': address,
    'asOf': asOf,
    'facts': facts.map((f) => f.toJson()).toList(),
  };
}

/// 무장애 요약 (CourseBf).
class CourseBf {
  const CourseBf(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get summary => asString(raw['summary']);
  String get url => asString(raw['url']);
  String get kind => asString(raw['kind']);
  int get points => asInt(raw['points']);
  double get routeKm => asDouble(raw['routeKm']);
}

/// 촬영지 유튜브 클립 (DramaClip).
class DramaClip {
  const DramaClip(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get title => asString(raw['title']);
  String get channel => asString(raw['channel']);
  bool get official => asBool(raw['official']);
  String? get date => asStringOrNull(raw['date']);
  int? get start => asIntOrNull(raw['start']);
  int? get end => asIntOrNull(raw['end']);
  String? get kind => asStringOrNull(raw['kind']);
  String? get seen => asStringOrNull(raw['seen']);
  double? get conf => asDoubleOrNull(raw['conf']);
}

/// 드라마 테마 정보 (CourseDrama).
class CourseDrama {
  const CourseDrama(this.raw);
  final JsonMap raw;
  int get order => asInt(raw['order']);
  String get desc => asString(raw['desc']);
  String get descEn => asString(raw['descEn']);
  String? get work => asStringOrNull(raw['work']);
  String? get scene => asStringOrNull(raw['scene']);
  String? get sceneTitle => asStringOrNull(raw['sceneTitle']);
  String? get query => asStringOrNull(raw['query']);
  String? get img => asStringOrNull(raw['img']);
  String? get imgCredit => asStringOrNull(raw['imgCredit']);

  /// null = not curated (search in the place sheet); empty = none suitable.
  List<DramaClip>? get clips => raw['clips'] is List
      ? asMaps(raw['clips']).map(DramaClip.new).toList()
      : null;
}

/// 코스 빌더 장소 (src/shared/types.ts CoursePlace).
///
/// `lat`/`lon` are NaN for a Google-geocoded Hub place whose coordinates are
/// deliberately not persisted (`coordinateSource == 'google'`).
class CoursePlace {
  const CoursePlace({
    required this.id,
    required this.name,
    required this.lat,
    required this.lon,
    required this.cat,
    this.kind,
    required this.zone,
    this.stay = 60,
    this.hours,
    this.open,
    this.close,
    this.indoor = false,
    this.nature = false,
    this.pop,
    this.popRank,
    this.phone,
    this.web,
    this.kid,
    this.nid,
    this.badges = const [],
    this.auto = false,
    this.km,
    this.level,
    this.info,
    this.bf,
    this.drama,
    this.nameKo,
    this.hub,
    this.coordinateSource,
  });

  final String id;
  final String name;
  final double lat;
  final double lon;
  final CourseCat cat;
  final String? kind;

  /// Nearest zone key (ZONE_NAMES).
  final String zone;

  /// Recommended stay in minutes (stay = 0).
  final int stay;
  final String? hours;

  /// Representative open/close (minutes since midnight) or null.
  final int? open;
  final int? close;
  final bool indoor;
  final bool nature;
  final double? pop;
  final int? popRank;
  final String? phone;
  final String? web;
  final String? kid;
  final String? nid;
  final List<CourseBadge> badges;
  final bool auto;
  final double? km;
  final String? level;
  final String? info;
  final CourseBf? bf;
  final CourseDrama? drama;

  /// Original Korean name when [name] was translated (map links use it).
  final String? nameKo;
  final PlaceHub? hub;

  /// 'google' when coordinates come from a Google geocode.
  final String? coordinateSource;

  bool get isGoogle => coordinateSource == 'google';
  bool get located => lat.isFinite && lon.isFinite;
  LatLon get position => LatLon(lat, lon);

  /// Korean name for map links/search.
  String get koName => nameKo ?? name;

  /// Tolerant parse; returns null when id/name/cat are missing.
  static CoursePlace? tryParse(Object? json) {
    final m = asMapOrNull(json);
    if (m == null) return null;
    final id = asText(m['id']);
    final name = asStringOrNull(m['name']);
    final cat = enumByName(CourseCat.values, m['cat']);
    if (id == null || name == null || cat == null) return null;
    return CoursePlace(
      id: id,
      name: name,
      lat: asDouble(m['lat'], double.nan),
      lon: asDouble(m['lon'], double.nan),
      cat: cat,
      kind: asStringOrNull(m['kind']),
      zone: asString(m['zone']),
      stay: asInt(m['stay'], cat == CourseCat.stay ? 0 : 60),
      hours: asStringOrNull(m['hours']),
      open: asIntOrNull(m['open']),
      close: asIntOrNull(m['close']),
      indoor: asBool(m['indoor']),
      nature: asBool(m['nature']),
      pop: asDoubleOrNull(m['pop']),
      popRank: asIntOrNull(m['popRank']),
      phone: asStringOrNull(m['phone']),
      web: asStringOrNull(m['web']),
      kid: asStringOrNull(m['kid']),
      nid: asStringOrNull(m['nid']),
      badges: asList(m['badges'])
          .map((b) => enumByName(CourseBadge.values, b))
          .whereType<CourseBadge>()
          .toList(),
      auto: asBool(m['auto']),
      km: asDoubleOrNull(m['km']),
      level: asStringOrNull(m['level']),
      info: asStringOrNull(m['info']),
      bf: m['bf'] is Map ? CourseBf(asMap(m['bf'])) : null,
      drama: m['drama'] is Map ? CourseDrama(asMap(m['drama'])) : null,
      nameKo: asStringOrNull(m['nameKo']),
      hub: PlaceHub.fromJson(m['hub']),
      coordinateSource: m['coordinateSource'] == 'google' ? 'google' : null,
    );
  }

  static List<CoursePlace> listFrom(Object? json) =>
      asList(json).map(tryParse).whereType<CoursePlace>().toList();

  /// JSON like the web object (optional fields omitted, NaN → null).
  JsonMap toJson() =>
      compact({
        'id': id,
        'name': name,
        'lat': lat.isFinite ? lat : null,
        'lon': lon.isFinite ? lon : null,
        'cat': cat.name,
        'kind': kind,
        'zone': zone,
        'stay': stay,
        'hours': hours,
        'open': open,
        'close': close,
        'indoor': indoor,
        'nature': nature,
        'pop': pop,
        'popRank': popRank,
        'phone': phone,
        'web': web,
        'kid': kid,
        'nid': nid,
        'badges': badges.map((b) => b.name).toList(),
        'auto': auto,
        'km': km,
        'level': level,
        'info': info,
        'bf': bf?.raw,
        'drama': drama?.raw,
        'nameKo': nameKo,
        'hub': hub?.toJson(),
        'coordinateSource': coordinateSource,
      })..addAll({
        // Nullable-but-present fields of the TS type.
        if (kind == null) 'kind': null,
        if (hours == null) 'hours': null,
        if (open == null) 'open': null,
        if (close == null) 'close': null,
        if (pop == null) 'pop': null,
        if (popRank == null) 'popRank': null,
        if (phone == null) 'phone': null,
        if (web == null) 'web': null,
        if (kid == null) 'kid': null,
        if (nid == null) 'nid': null,
      });

  CoursePlace copyWith({
    String? id,
    String? name,
    double? lat,
    double? lon,
    String? zone,
    String? info,
    PlaceHub? hub,
    String? nameKo,
    int? stay,
  }) => CoursePlace(
    id: id ?? this.id,
    name: name ?? this.name,
    lat: lat ?? this.lat,
    lon: lon ?? this.lon,
    cat: cat,
    kind: kind,
    zone: zone ?? this.zone,
    stay: stay ?? this.stay,
    hours: hours,
    open: open,
    close: close,
    indoor: indoor,
    nature: nature,
    pop: pop,
    popRank: popRank,
    phone: phone,
    web: web,
    kid: kid,
    nid: nid,
    badges: badges,
    auto: auto,
    km: km,
    level: level,
    info: info ?? this.info,
    bf: bf,
    drama: drama,
    nameKo: nameKo ?? this.nameKo,
    hub: hub ?? this.hub,
    coordinateSource: coordinateSource,
  );

  @override
  String toString() => 'CoursePlace($id, $name)';
}

/// GET /api/course/places.
class CoursePlaces {
  const CoursePlaces({
    required this.generated,
    required this.count,
    required this.byCat,
    required this.places,
    this.drama,
  });
  final String generated;
  final int count;
  final Map<String, int> byCat;
  final List<CoursePlace> places;

  /// DramaTheme (label/title/body/works) kept raw — see the drama package.
  final JsonMap? drama;

  factory CoursePlaces.fromJson(Object? json) {
    final m = asMap(json);
    final places = CoursePlace.listFrom(m['places']);
    return CoursePlaces(
      generated: asString(m['generated']),
      count: asInt(m['count'], places.length),
      byCat: {
        for (final e in asMap(m['byCat']).entries)
          if (e.value is num) e.key: (e.value as num).round(),
      },
      places: places,
      drama: asMapOrNull(m['drama']),
    );
  }

  CoursePlaces copyWith({List<CoursePlace>? places, Map<String, int>? byCat}) {
    final p = places ?? this.places;
    return CoursePlaces(
      generated: generated,
      count: p.length,
      byCat: byCat ?? this.byCat,
      places: p,
      drama: drama,
    );
  }

  JsonMap toJson() => compact({
    'generated': generated,
    'count': count,
    'byCat': byCat,
    'places': places.map((p) => p.toJson()).toList(),
    'drama': drama,
  });
}
