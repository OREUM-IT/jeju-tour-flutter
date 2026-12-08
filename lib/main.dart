import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_links/app_links.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'app/app.dart';
import 'app/locations.dart';
import 'app/router.dart';
import 'app/shell_state.dart';
import 'auth/auth_providers.dart';
import 'auth/supabase_bootstrap.dart';
import 'core/prefs.dart';
import 'i18n/i18n.dart';
import 'stores/charging_corrections.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Before the auth SDK strips the callback parameters from the web address.
  AuthRedirectStartup.capture();
  // Web: path URLs (/theme, /course?tab=…) like the router paths; the web
  // site's own query addresses (/?theme, /?rules=eco …) are mapped by the
  // router. A start address that opens a screen skips the intro + welcome.
  var initialLocation = AppPaths.home;
  var overridePlatformStart = false;
  if (kIsWeb) {
    usePathUrlStrategy();
    ShellState.deepStart = isDeepStart(Uri.base);
    // The router starts at the browser address, except an app path whose
    // query it could not read (/theme?quiz=%FF): that one starts readable.
    final start = webStart(
      Uri.base,
      baseHref: BrowserPlatformLocation().getBaseHref(),
    );
    initialLocation = start.location;
    overridePlatformStart = start.overridePlatformDefault;
  } else {
    final link = await _initialSiteLink();
    if (link != null) {
      ShellState.deepStart = isDeepStart(link);
      initialLocation = webLocation(link) ?? link.toString();
    }
  }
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
    overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      initialLocationProvider.overrideWithValue(initialLocation),
      overridePlatformStartProvider.overrideWithValue(overridePlatformStart),
    ],
  );
  // Bearer hook + account-change bus.
  container.read(authControllerProvider);
  // Social sign-in callbacks (app links / the web start-up address).
  container.read(socialAuthProvider);
  // Dictionaries for the saved language: wait at most 1.5 s, redraw later.
  await container.read(i18nProvider).boot();
  runApp(
    UncontrolledProviderScope(container: container, child: const OreumApp()),
  );
}

/// A universal link (https://www.oreumit.com/?…) that launched the app.
Future<Uri?> _initialSiteLink() async {
  try {
    final uri = await AppLinks().getInitialLink().timeout(
      const Duration(milliseconds: 400),
    );
    return uri != null && isSiteLink(uri) ? uri : null;
  } catch (_) {
    return null;
  }
}
