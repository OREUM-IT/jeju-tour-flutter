import 'json.dart';

/// exchange-types.ts exchangeUnit — JPY and IDR are quoted per 100 units.
int exchangeUnit(String currency) =>
    currency == 'JPY' || currency == 'IDR' ? 100 : 1;

/// KRW value of `unit` foreign currency units.
class ExchangeRate {
  const ExchangeRate(this.currency, this.unit, this.krw);
  final String currency;
  final int unit;
  final double krw;
  factory ExchangeRate.fromJson(Object? json) {
    final m = asMap(json);
    return ExchangeRate(
      asString(m['currency']),
      asInt(m['unit'], 1),
      asDouble(m['krw']),
    );
  }
}

/// ExchangeSnapshot (history kept raw for the exchange screen).
class ExchangeSnapshot {
  const ExchangeSnapshot(this.raw);
  final JsonMap raw;

  /// 'customs' | 'bok' | 'exchangerate' | 'frankfurter'.
  String get provider => asString(raw['provider']);

  /// 'customs' | 'reference'.
  String get rateType => asString(raw['rateType']);
  String get basisDate => asString(raw['basisDate']);
  String? get validUntil => asStringOrNull(raw['validUntil']);
  String get fetchedAt => asString(raw['fetchedAt']);
  List<ExchangeRate> get rates =>
      asList(raw['rates']).map(ExchangeRate.fromJson).toList();
  List<JsonMap> get history => asMaps(raw['history']);

  /// {title, url, attribution}.
  JsonMap get source => asMap(raw['source']);

  /// KRW per one unit of each valid ISO currency (home-currency.ts ensureRates).
  Map<String, double> get perUnit => {
    for (final r in rates)
      if (RegExp(r'^[A-Z]{3}$').hasMatch(r.currency) && r.krw > 0 && r.unit > 0)
        r.currency: r.krw / r.unit,
  };
}

/// GET /api/exchange-rates (ExchangeRatesResult).
class ExchangeRatesResult {
  const ExchangeRatesResult(this.raw);
  final JsonMap raw;

  /// 'ok' | 'unavailable'.
  String get status => asString(raw['status']);
  ExchangeSnapshot? get snapshot =>
      raw['snapshot'] is Map ? ExchangeSnapshot(asMap(raw['snapshot'])) : null;
  bool get stale => asBool(raw['stale']);
  String? get checkedAt => asStringOrNull(raw['checkedAt']);
}

/// Cached display rates `{at, basisDate, perUnit}` (prefs 'oreum-krw-rates').
class KrwRates {
  const KrwRates({
    required this.at,
    required this.basisDate,
    required this.perUnit,
  });
  final DateTime at;
  final String basisDate;
  final Map<String, double> perUnit;

  static KrwRates? fromJson(Object? json) {
    final m = asMapOrNull(json);
    if (m == null || m['at'] is! num || m['perUnit'] is! Map) return null;
    final raw = asMap(m['perUnit']);
    if (raw.values.any((v) => v is! num || v <= 0 || !v.isFinite)) return null;
    return KrwRates(
      at: DateTime.fromMillisecondsSinceEpoch((m['at'] as num).round()),
      basisDate: asString(m['basisDate']),
      perUnit: asNumberMap(raw),
    );
  }

  JsonMap toJson() => {
    'at': at.millisecondsSinceEpoch,
    'basisDate': basisDate,
    'perUnit': perUnit,
  };
}
