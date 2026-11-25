/// Tolerant JSON coercers shared by every model.
///
/// Server responses and stored values are untrusted: a wrong type becomes the
/// fallback instead of throwing, like the web's `typeof x === 'string' ? x : …`
/// checks. Models keep the original map in `raw` so unknown fields survive a
/// save → load round trip.
library;

typedef JsonMap = Map<String, dynamic>;

JsonMap asMap(Object? v) =>
    v is Map ? v.map((k, e) => MapEntry('$k', e)) : <String, dynamic>{};

JsonMap? asMapOrNull(Object? v) => v is Map ? asMap(v) : null;

List<dynamic> asList(Object? v) => v is List ? v : const [];

List<JsonMap> asMaps(Object? v) =>
    asList(v).whereType<Map>().map(asMap).toList();

String asString(Object? v, [String fallback = '']) =>
    v is String ? v : fallback;

String? asStringOrNull(Object? v) => v is String ? v : null;

/// Non-empty trimmed string or null.
String? asText(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

List<String> asStrings(Object? v) => asList(v).whereType<String>().toList();

/// Finite number or [fallback]. Strings are not parsed (JSON numbers only).
double asDouble(Object? v, [double fallback = 0]) =>
    v is num && v.isFinite ? v.toDouble() : fallback;

double? asDoubleOrNull(Object? v) =>
    v is num && v.isFinite ? v.toDouble() : null;

int asInt(Object? v, [int fallback = 0]) =>
    v is num && v.isFinite ? v.round() : fallback;

int? asIntOrNull(Object? v) => v is num && v.isFinite ? v.round() : null;

bool asBool(Object? v, [bool fallback = false]) => v is bool ? v : fallback;

bool? asBoolOrNull(Object? v) => v is bool ? v : null;

/// `[lat, lon]` pair (src/shared/types.ts Pair) or null.
({double lat, double lon})? asPair(Object? v) {
  if (v is! List || v.length < 2) return null;
  final lat = asDoubleOrNull(v[0]), lon = asDoubleOrNull(v[1]);
  return lat == null || lon == null ? null : (lat: lat, lon: lon);
}

List<({double lat, double lon})> asPairs(Object? v) =>
    asList(v).map(asPair).whereType<({double lat, double lon})>().toList();

/// `Record<string, number>` with finite numbers only.
Map<String, double> asNumberMap(Object? v) => {
  for (final e in asMap(v).entries)
    if (e.value is num && (e.value as num).isFinite)
      e.key: (e.value as num).toDouble(),
};

/// `Record<string, string>`.
Map<String, String> asStringMap(Object? v) => {
  for (final e in asMap(v).entries)
    if (e.value is String) e.key: e.value as String,
};

/// Drops null values (TS optional fields are omitted, not null).
JsonMap compact(Map<String, Object?> m) => {
  for (final e in m.entries)
    if (e.value != null) e.key: e.value,
};

/// Parses an enum by its wire name.
T? enumByName<T extends Enum>(List<T> values, Object? name) {
  if (name is! String) return null;
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}

/// JavaScript `Math.round` (halves round toward +∞: -2.5 → -2). Dart's
/// `round()` rounds halves away from zero, which differs for negatives.
int jsRound(num v) => (v + 0.5).floor();
