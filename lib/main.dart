import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app.dart';
import 'auth/auth_providers.dart';
import 'auth/supabase_bootstrap.dart';
import 'core/api.dart';
import 'core/prefs.dart';
import 'core/store.dart';
import 'i18n/i18n.dart';
import 'stores/charging_corrections.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Before the auth SDK strips the callback parameters from the web address.
  AuthRedirectStartup.capture();
  final preferences = await SharedPreferences.getInstance();
  // Reviewed charging coordinates for stored Hub places (lazy on the web).
  ChargingCorrections.instance.load().ignore();
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString(
      'assets/fonts/Pretendard-LICENSE.txt',
    );
    yield LicenseEntryWithLineBreaks(const ['Pretendard'], text);
  });
  // Supabase restores the stored session locally; the app still starts when
  // it cannot be initialised (signed out).
  try {
    await SupabaseBootstrap.initialize().timeout(const Duration(seconds: 8));
  } catch (e) {
    debugPrint('auth: Supabase 초기화 실패 $e');
  }
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
  );
  // Bearer hook + account-change bus.
  container.read(authControllerProvider);
  // Social sign-in callbacks (app links / the web start-up address).
  container.read(socialAuthProvider);
  // Dictionaries for the saved language: wait at most 1.5 s, redraw later.
  await container.read(i18nProvider).boot();
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: OreumApp(api: OreumApi(), store: TripStore(preferences)),
    ),
  );
}
