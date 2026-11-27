import 'dart:io' show Platform;

/// True under `flutter test` (FLUTTER_TEST=true).
final bool isFlutterTestRun = Platform.environment['FLUTTER_TEST'] == 'true';
