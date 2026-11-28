import '../../../models/json.dart';

/// airline-statistics.ts FlightRow.
class FlightRow {
  const FlightRow({
    required this.year,
    required this.carrier,
    required this.category,
    required this.origin,
    required this.destination,
    this.flights,
    this.passengers,
    this.cargo,
  });
  final int year;
  final String carrier, category, origin, destination;
  final double? flights, passengers, cargo;

  factory FlightRow.fromJson(Object? json) {
    final m = asMap(json);
    return FlightRow(
      year: asInt(m['year']),
      carrier: asString(m['carrier']),
      category: asString(m['category']),
      origin: asString(m['origin']),
      destination: asString(m['destination']),
      flights: asDoubleOrNull(m['flights']),
      passengers: asDoubleOrNull(m['passengers']),
      cargo: asDoubleOrNull(m['cargo']),
    );
  }

  double? metric(Metric m) => switch (m) {
    Metric.flights => flights,
    Metric.passengers => passengers,
    Metric.cargo => cargo,
  };
}

enum Metric { flights, passengers, cargo }

const metricLabels = {
  Metric.flights: '운항 횟수 (편)',
  Metric.passengers: '이용자 수 (명)',
  Metric.cargo: '화물량 (톤)',
};

/// assets/data/airline-data.json.
class AirlineData {
  const AirlineData({
    required this.retrievedAt,
    required this.sources,
    required this.years,
    required this.carriers,
    required this.rows,
  });
  final String retrievedAt;
  final List<JsonMap> sources;
  final List<int> years;
  final List<String> carriers;
  final List<FlightRow> rows;

  factory AirlineData.fromJson(Object? json) {
    final m = asMap(json);
    return AirlineData(
      retrievedAt: asString(m['retrievedAt']),
      sources: asMaps(m['sources']),
      years: asList(m['years']).whereType<num>().map((n) => n.toInt()).toList(),
      carriers: asStrings(m['carriers']),
      rows: asList(m['rows']).map(FlightRow.fromJson).toList(),
    );
  }
}

class FlightFilter {
  const FlightFilter({
    required this.year,
    this.carrier = '',
    this.category = '',
    this.direction = 'in',
    this.airport = '',
  });
  final int year;
  final String carrier, category, direction, airport;
  FlightFilter withYear(int y) => FlightFilter(
    year: y,
    carrier: carrier,
    category: category,
    direction: direction,
    airport: airport,
  );
}

/// IATA → the statistics' domestic counterpart name (양양 is missing).
const airportCities = {
  'GMP': '김포',
  'ICN': '인천',
  'PUS': '김해',
  'CJJ': '청주',
  'TAE': '대구',
  'KWJ': '광주',
  'RSU': '여수',
  'USN': '울산',
  'KUV': '군산',
  'WJU': '원주',
  'KPO': '포항',
  'HIN': '사천',
};

/// International routes flown by the six Korean carriers in 2011–2019.
const internationalAirportCities = {
  'PVG': '푸동',
  'TPE': '타이페이',
  'HKG': '홍콩',
  'KHH': '가오슝',
  'PEK': '베이징',
  'FUK': '후쿠오카',
  'KIX': '간사이',
  'NRT': '나리타',
};

({String city, String category})? airportStatistics(String code) {
  final d = airportCities[code];
  if (d != null) return (city: d, category: '국내선');
  final i = internationalAirportCities[code];
  if (i != null) return (city: i, category: '국제선');
  return null;
}

bool hasAirlineStatistics(String code) => airportStatistics(code) != null;

List<FlightRow> filterFlights(List<FlightRow> rows, FlightFilter f) => rows
    .where(
      (r) =>
          r.year == f.year &&
          (f.carrier.isEmpty || r.carrier == f.carrier) &&
          (f.category.isEmpty || r.category == f.category) &&
          (f.direction == 'in'
              ? r.destination == '제주'
              : f.direction == 'out'
              ? r.origin == '제주'
              : true) &&
          (f.airport.isEmpty ||
              r.origin == f.airport ||
              r.destination == f.airport),
    )
    .toList();

/// A dash is missing data, never zero flights.
({double? value, int missing}) totalMetric(List<FlightRow> rows, Metric m) {
  final values = rows.map((r) => r.metric(m)).whereType<double>().toList();
  return (
    value: values.isEmpty ? null : values.fold<double>(0, (a, b) => a + b),
    missing: rows.length - values.length,
  );
}
