import 'json.dart';

/// API `attribution` for weather values (src/shared/wx-credit.ts WxAttribution).
class WxAttribution {
  const WxAttribution(this.raw);
  final JsonMap raw;
  String get text => asString(raw['text']);
  List<String> get providers => asStrings(raw['providers']);
  List<String> get kmaProducts => asStrings(raw['kmaProducts']);
  bool get processed => asBool(raw['processed']);
  List<String>? get processedFields =>
      raw['processedFields'] is List ? asStrings(raw['processedFields']) : null;
  Map<String, String> get urls => asStringMap(raw['urls']);
  static WxAttribution? fromJson(Object? json) =>
      json is Map ? WxAttribution(asMap(json)) : null;
}

/// One forecast day (src/shared/types.ts DayWx). Numeric fields are nullable
/// because the edge days of a forecast arrive partly null; use [isComplete]
/// (shared/weather.ts wxComplete) before judging or rendering.
class DayWx {
  const DayWx(this.raw);
  final JsonMap raw;
  int? get code => asIntOrNull(raw['code']);
  double? get tmin => asDoubleOrNull(raw['tmin']);
  double? get tmax => asDoubleOrNull(raw['tmax']);
  double? get rain => asDoubleOrNull(raw['rain']);
  double? get prob => asDoubleOrNull(raw['prob']);
  double? get wind => asDoubleOrNull(raw['wind']);
  double? get gust => asDoubleOrNull(raw['gust']);
  double? get snow => asDoubleOrNull(raw['snow']);
  String? get sunrise => asStringOrNull(raw['sunrise']);
  String? get sunset => asStringOrNull(raw['sunset']);

  /// 'openweathermap' | 'open-meteo' | 'kma+open-meteo' | 'kma-mid' …
  String? get src => asStringOrNull(raw['src']);
  int? get slots => asIntOrNull(raw['slots']);
  DayWx? get owm => raw['owm'] is Map ? DayWx(asMap(raw['owm'])) : null;
  JsonMap? get om => asMapOrNull(raw['om']);

  /// KMA raw values: {rain, prob, code, tmin, tmax, wind, snow, sky, mid}.
  JsonMap? get kma => asMapOrNull(raw['kma']);

  /// KMA mountain forecast (Hallasan summit 118).
  JsonMap? get mountain => asMapOrNull(raw['mountain']);
  double? get awsBias => asDoubleOrNull(raw['awsBias']);

  static const numericKeys = [
    'tmin',
    'tmax',
    'rain',
    'prob',
    'wind',
    'gust',
    'snow',
  ];

  /// wxComplete — every numeric field is a finite number.
  bool get isComplete =>
      numericKeys.every((k) => asDoubleOrNull(raw[k]) != null);

  /// wxAmountsMissing — only KMA mid-term values (rain/wind/gust/snow are the
  /// server's zero fill and must not be shown as values).
  bool get amountsMissing {
    final s = src;
    return s != null &&
        s.isNotEmpty &&
        s.split('+').every((x) => x == 'kma-mid' || x == 'aws-bias');
  }

  static DayWx? fromJson(Object? json) =>
      json is Map ? DayWx(asMap(json)) : null;
  JsonMap toJson() => raw;
}

/// Date → DayWx with incomplete days dropped (shared/weather.ts completeDays).
Map<String, DayWx> completeDays(Object? days) => {
  for (final e in asMap(days).entries)
    if (e.value is Map && DayWx(asMap(e.value)).isComplete)
      e.key: DayWx(asMap(e.value)),
};

/// GET /api/weather (usePlaces.ts WeatherData) — summit + zone forecasts.
class WeatherData {
  const WeatherData({
    required this.summit,
    required this.zones,
    this.attribution,
  });
  final Map<String, DayWx> summit;
  final Map<String, Map<String, DayWx>> zones;
  final WxAttribution? attribution;

  /// Parses and applies completeWeather (empty forecast days removed).
  factory WeatherData.fromJson(Object? json) {
    final m = asMap(json);
    return WeatherData(
      summit: completeDays(m['summit']),
      zones: {
        for (final e in asMap(m['zones']).entries) e.key: completeDays(e.value),
      },
      attribution: WxAttribution.fromJson(m['attribution']),
    );
  }
}

/// 'good' | 'caution' | 'bad' | 'unknown'.
enum SummitLevel { good, caution, bad, unknown }

/// Summit verdict (SummitAssess).
class SummitAssess {
  const SummitAssess(this.raw);
  final JsonMap raw;
  SummitLevel get level =>
      enumByName(SummitLevel.values, raw['level']) ?? SummitLevel.unknown;
  String get label => asString(raw['label']);
  List<String> get reasons => asStrings(raw['reasons']);
  String? get src => asStringOrNull(raw['src']);
  static SummitAssess? fromJson(Object? json) =>
      json is Map ? SummitAssess(asMap(json)) : null;
}

/// Coast verdict (CoastAssess).
class CoastAssess {
  const CoastAssess(this.raw);
  final JsonMap raw;
  bool get rainy => asBool(raw['rainy']);
  bool get windy => asBool(raw['windy']);
  String get label => asString(raw['label']);
  static CoastAssess? fromJson(Object? json) =>
      json is Map ? CoastAssess(asMap(json)) : null;
}

/// shared/weather.ts lowerTemp — the lower of two, or whichever exists.
double? lowerTemp(double? a, double? b) => a == null
    ? b
    : b == null
    ? a
    : (a < b ? a : b);
