/// ENTRY SLOT — WP9 (데이터 출처). Owned by WP9: replace this file only.
///
/// Fixed signature (the router builds it; keep it):
///
/// ```dart
/// const DataEntry({Key? key});
///     // '/data' (footer 데이터 출처). GET /meta via metaRepositoryProvider
///     // (the shell enables it on entry). ‹ = AppIntents.goHome().
/// ```
library;

import 'package:flutter/material.dart';

import 'data_page.dart';

class DataEntry extends StatelessWidget {
  const DataEntry({super.key});

  @override
  Widget build(BuildContext context) => const DataPage();
}
