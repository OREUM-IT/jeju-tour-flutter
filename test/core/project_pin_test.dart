// The Supabase project the app is built for — the guard the web has for its
// app bundle (mobile/scripts/check-app-assets.sh): the current project is in,
// the Sydney project the service left on 2026-11-30 is nowhere in the app.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/auth/supabase_bootstrap.dart';
import 'package:jeju_tour_flutter/core/api/api_config.dart';

const _oldRef = 'ihxusatutbcivgpcnjmt';
const _oldKey = 'sb_publishable_9VZMyp5X7IjrwU6W5v06DQ_jr1l01l_';

void main() {
  test('the app is built for the Seoul project (src/shared/supabase.ts)', () {
    expect(ApiConfig.supabaseUrl, 'https://siwuksvbbcdojsvmkffz.supabase.co');
    expect(
      ApiConfig.supabasePublishableKey,
      'sb_publishable_ZjUWFQ5UCxYYtvbyTwG6lw_o3LgMQeo',
    );
    // The stored session follows the project (supabase-js / supabase_flutter
    // key rule), so a session of the old project is never loaded.
    expect(SecureSessionStorage.key, 'sb-siwuksvbbcdojsvmkffz-auth-token');
  });

  test('no file under lib/ names the old project or its key', () {
    final files = Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>().toList();
    // The walk really covers the sources (run from the package root).
    expect(
      files.map((f) => f.path.replaceAll(r'\', '/')),
      contains('lib/core/api/api_config.dart'),
    );
    final hits = <String>[];
    for (final file in files) {
      final text = String.fromCharCodes(file.readAsBytesSync());
      if (text.contains(_oldRef) || text.contains(_oldKey)) {
        hits.add(file.path);
      }
    }
    expect(hits, isEmpty);
  });
}
