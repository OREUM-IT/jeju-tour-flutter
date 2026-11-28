import 'dart:convert';
import 'dart:io';

import 'package:jeju_tour_flutter/models/course_place.dart';

/// Captured www.oreumit.com API responses (2026-11-25).
String fixturePath(String name) => 'test/features/home/fixtures/$name';

Map<String, dynamic> fixtureEnvelope(String name) =>
    jsonDecode(File(fixturePath(name)).readAsStringSync())
        as Map<String, dynamic>;

/// The `data` of a captured envelope.
dynamic fixtureData(String name) => fixtureEnvelope(name)['data'];

CoursePlaces fixturePlaces() =>
    CoursePlaces.fromJson(fixtureData('course_places.json'));
