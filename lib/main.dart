import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app.dart';
import 'core/api.dart';
import 'core/prefs.dart';
import 'core/store.dart';
import 'stores/charging_corrections.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  // Reviewed charging coordinates for stored Hub places (lazy on the web).
  ChargingCorrections.instance.load().ignore();
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString(
      'assets/fonts/Pretendard-LICENSE.txt',
    );
    yield LicenseEntryWithLineBreaks(const ['Pretendard'], text);
  });
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: OreumApp(api: OreumApi(), store: TripStore(preferences)),
    ),
  );
}
