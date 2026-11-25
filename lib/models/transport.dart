import '../core/kst.dart';
import 'json.dart';

/// 'in' | 'out'.
enum TransportDirection {
  inbound('in'),
  outbound('out');

  const TransportDirection(this.wire);
  final String wire;
  static TransportDirection? parse(Object? v) => v == 'in'
      ? inbound
      : v == 'out'
      ? outbound
      : null;
}

/// 'ok' | 'empty' | 'unavailable' | 'unsupported'.
enum TransportStatus { ok, empty, unavailable, unsupported }

/// 국내선 · 국제선.
enum FlightLine { domestic, international }

/// src/shared/transport.ts transportDate — a real 'YYYY-MM-DD' date.
bool transportDate(Object? s) => Kst.isIsoDate(s);

/// transportTime — 'HH:MM' 00:00–23:59.
bool transportTime(Object? s) =>
    s is String && RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(s);

/// A flight (FlightInfo).
class FlightInfo {
  const FlightInfo(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get date => asString(raw['date']);
  String get flight => asString(raw['flight']);
  String get airline => asString(raw['airline']);
  String get from => asString(raw['from']);
  String get to => asString(raw['to']);
  String get fromCode => asString(raw['fromCode']);
  String get toCode => asString(raw['toCode']);
  String get scheduled => asString(raw['scheduled']);
  String? get estimated => asStringOrNull(raw['estimated']);
  String get status => asString(raw['status']);
  bool get blocked => asBool(raw['blocked']);
  TransportDirection? get direction =>
      TransportDirection.parse(raw['direction']);
  FlightLine? get line => enumByName(FlightLine.values, raw['line']);

  /// From the regular schedule — not a live operation check.
  bool get planned => asBool(raw['planned']);
}

/// A ferry sailing (FerryInfo).
class FerryInfo {
  const FerryInfo(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get date => asString(raw['date']);
  String get vessel => asString(raw['vessel']);
  String get route => asString(raw['route']);
  String get from => asString(raw['from']);
  String get to => asString(raw['to']);
  String? get time => asStringOrNull(raw['time']);
  String get status => asString(raw['status']);
  String get reason => asString(raw['reason']);
  bool get blocked => asBool(raw['blocked']);
}

/// GET /api/course/transport/* (`TransportResult<T>`).
class TransportResult<T> {
  const TransportResult(this.raw, this.items);
  final JsonMap raw;
  final List<T> items;
  TransportStatus get status =>
      enumByName(TransportStatus.values, raw['status']) ??
      TransportStatus.unavailable;
  String get date => asString(raw['date']);
  String? get checkedAt => asStringOrNull(raw['checkedAt']);
  String get source => asString(raw['source']);
  String get sourceUrl => asString(raw['sourceUrl']);
  String? get message => asStringOrNull(raw['message']);
  bool get cached => asBool(raw['cached']);
  bool get stale => asBool(raw['stale']);
  bool get partial => asBool(raw['partial']);

  /// 'auth' | 'limit' | 'network' | 'response' | 'cache' | 'unconfigured'.
  String? get failure => asStringOrNull(raw['failure']);

  static TransportResult<FlightInfo> flights(Object? json) {
    final m = asMap(json);
    return TransportResult(m, asMaps(m['items']).map(FlightInfo.new).toList());
  }

  static TransportResult<FerryInfo> ferries(Object? json) {
    final m = asMap(json);
    return TransportResult(m, asMaps(m['items']).map(FerryInfo.new).toList());
  }
}

/// A flight/ferry the traveller applied to the course (AppliedTransport).
class AppliedTransport {
  const AppliedTransport({
    required this.mode,
    required this.direction,
    required this.date,
    required this.origin,
    required this.time,
    required this.name,
    required this.checkedAt,
    this.planned = false,
  });

  /// 'air' | 'ship'.
  final String mode;
  final TransportDirection direction;
  final String date;
  final String origin;
  final String time;
  final String name;
  final String checkedAt;

  /// Regular-schedule time (not a live operation check).
  final bool planned;

  /// parseAppliedTransport — null unless every field is valid.
  static AppliedTransport? parse(Object? v) {
    if (v is! Map) return null;
    final x = asMap(v);
    final mode = x['mode'];
    final dir = TransportDirection.parse(x['direction']);
    final origin = x['origin'], name = x['name'], checkedAt = x['checkedAt'];
    if (mode != 'air' && mode != 'ship') return null;
    if (dir == null || !transportDate(x['date']) || !transportTime(x['time'])) {
      return null;
    }
    if (origin is! String || origin.length > 40) return null;
    if (name is! String || name.length > 80) return null;
    if (checkedAt is! String || DateTime.tryParse(checkedAt) == null) {
      return null;
    }
    return AppliedTransport(
      mode: mode as String,
      direction: dir,
      date: x['date'] as String,
      origin: origin,
      time: x['time'] as String,
      name: name,
      checkedAt: checkedAt,
      planned: x['planned'] == true,
    );
  }

  JsonMap toJson() => {
    'mode': mode,
    'direction': direction.wire,
    'date': date,
    'origin': origin,
    'time': time,
    'name': name,
    'checkedAt': checkedAt,
    if (planned) 'planned': true,
  };

  @override
  bool operator ==(Object other) =>
      other is AppliedTransport &&
      other.mode == mode &&
      other.direction == direction &&
      other.date == date &&
      other.origin == origin &&
      other.time == time &&
      other.name == name &&
      other.checkedAt == checkedAt &&
      other.planned == planned;
  @override
  int get hashCode => Object.hash(
    mode,
    direction,
    date,
    origin,
    time,
    name,
    checkedAt,
    planned,
  );
}
