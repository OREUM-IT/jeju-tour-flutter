import 'json.dart';

/// GET /api/meta (src/shared/types.ts Meta). Large nested lists stay raw.
class Meta {
  const Meta(this.raw);
  final JsonMap raw;

  /// {mode: 'supabase' | 'memory', error}.
  JsonMap? get storage => asMapOrNull(raw['storage']);
  bool get memoryStorage => storage?['mode'] == 'memory';
  List<JsonMap> get hubs => asMaps(raw['hubs']);
  List<JsonMap> get products => asMaps(raw['products']);
  Map<String, JsonMap> get zones => {
    for (final e in asMap(raw['zones']).entries)
      if (e.value is Map) e.key: asMap(e.value),
  };
  List<JsonMap> get trails => asMaps(raw['trails']);
  List<JsonMap> get olle => asMaps(raw['olle']);
  List<JsonMap> get hayoung => asMaps(raw['hayoung']);
  Map<String, double> get counts => asNumberMap(raw['counts']);
  Map<String, double> get hoursCounts => asNumberMap(raw['hoursCounts']);
  JsonMap? get hoursStats => asMapOrNull(raw['hoursStats']);

  /// {winter, summer} HallaRules.
  JsonMap get rules => asMap(raw['rules']);
  List<JsonMap> get dataGaps => asMaps(raw['dataGaps']);
  List<JsonMap> get sources => asMaps(raw['sources']);
  JsonMap? get weather => asMapOrNull(raw['weather']);
  static Meta fromJson(Object? json) => Meta(asMap(json));
}

/// GET /api/config (AppConfig).
class AppConfig {
  const AppConfig(this.raw);
  final JsonMap raw;

  /// Browser-only Google Maps key — never used by the app.
  JsonMap get googleMaps => asMap(raw['googleMaps']);
  bool? get naverLogin => asBoolOrNull(raw['naverLogin']);
  bool? get lineLogin => asBoolOrNull(raw['lineLogin']);

  /// Enabled LINE regional providers (custom:line, custom:line-tw, custom:line-th);
  /// null when the server does not list them.
  List<String>? get lineProviders =>
      raw['lineProviders'] is List ? asStrings(raw['lineProviders']) : null;
  static AppConfig fromJson(Object? json) => AppConfig(asMap(json));
}
