// Runs around every test file (flutter_test picks it up by name).
//
// Widget tests run under fake async with no platform plugins, so the app's
// endless and platform-bound pieces get test doubles here once instead of in
// every harness:
// - the home hero slider does not auto-advance (pumpAndSettle can finish);
// - path_provider answers the temp directory (flutter_map's tile cache);
// - flutter_secure_storage keeps values in memory for the test;
// - app_links has no initial link and an empty link stream.
// A test can still install its own handler for any of these channels.
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/ui/hero_slider.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  HeroSlider.autoplayByDefault = false;
  setUp(_installPluginDoubles);
  await testMain();
}

const _pathProvider = MethodChannel('plugins.flutter.io/path_provider');
const _secureStorage = MethodChannel(
  'plugins.it_nomads.com/flutter_secure_storage',
);
const _appLinks = MethodChannel('com.llfbandit.app_links/messages');
const _appLinkEvents = EventChannel('com.llfbandit.app_links/events');

void _installPluginDoubles() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    _pathProvider,
    (call) async => Directory.systemTemp.path,
  );
  final secrets = <String, String>{};
  messenger.setMockMethodCallHandler(_secureStorage, (call) async {
    final args = (call.arguments as Map?) ?? const {};
    final key = args['key'] as String?;
    switch (call.method) {
      case 'read':
        return secrets[key];
      case 'write':
        final value = args['value'] as String?;
        if (key != null) {
          if (value == null) {
            secrets.remove(key);
          } else {
            secrets[key] = value;
          }
        }
        return null;
      case 'delete':
        secrets.remove(key);
        return null;
      case 'deleteAll':
        secrets.clear();
        return null;
      case 'readAll':
        return Map<String, String>.of(secrets);
      case 'containsKey':
        return secrets.containsKey(key);
      default:
        return null;
    }
  });
  messenger.setMockMethodCallHandler(_appLinks, (call) async => null);
  messenger.setMockStreamHandler(
    _appLinkEvents,
    MockStreamHandler.inline(onListen: (arguments, events) {}),
  );
}
