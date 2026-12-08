// A test double for url_launcher: records what the app asked the platform
// to open (the external browser) instead of opening it.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _urlLauncher = MethodChannel('plugins.flutter.io/url_launcher');

/// Installs the double for the running test and returns the list the
/// launched URLs are added to. [opens] is what the platform answers.
List<String> recordLaunches({bool opens = true}) {
  final launched = <String>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_urlLauncher, (call) async {
    if (call.method == 'launch') {
      launched.add((call.arguments as Map)['url'] as String);
      return opens;
    }
    return call.method == 'canLaunch' ? true : null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(_urlLauncher, null));
  return launched;
}
