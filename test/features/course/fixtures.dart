import 'package:jeju_tour_flutter/models/course_place.dart';

/// A course place for tests.
CoursePlace place(
  String id,
  double lat,
  double lon, {
  CourseCat cat = CourseCat.sea,
  int stay = 60,
  int? open,
  int? close,
  String zone = 'JC',
  bool auto = false,
  int? popRank,
  bool indoor = false,
  List<CourseBadge> badges = const [],
  String? name,
}) => CoursePlace(
  id: id,
  name: name ?? id,
  lat: lat,
  lon: lon,
  cat: cat,
  zone: zone,
  stay: stay,
  open: open,
  close: close,
  auto: auto,
  popRank: popRank,
  indoor: indoor,
  badges: badges,
);

/// Places around Jeju city (near the airport).
final cityPlaces = [
  place('a', 33.5130, 126.5270, zone: 'JC'), // 용두암 쪽
  place('b', 33.5000, 126.5300, zone: 'JC'),
  place('c', 33.4890, 126.4980, zone: 'JC'),
  place('d', 33.4600, 126.4900, zone: 'JC'),
  place('e', 33.5200, 126.5800, zone: 'NE'),
];

final stayA = place('stay-a', 33.4990, 126.5310, cat: CourseCat.stay, stay: 0);
