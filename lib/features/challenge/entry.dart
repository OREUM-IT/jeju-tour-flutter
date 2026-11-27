/// ENTRY SLOT — WP6 (0 to 1947 챌린지 · 단계 인증 · 명예의 전당). Owned by WP6:
/// replace this file only.
///
/// Fixed signature (keep it):
///
/// ```dart
/// const CertEntry({Key? key, CertPrefill? prefill});
///     // The 한라산 › 0 to 1947 챌린지 tab (built by HikeHubEntry). [prefill]
///     // comes from AppIntents.goCertify (ShellState.certPrefill; `at` changes
///     // on every request).
/// ```
///
/// STUB: hosts the pre-port 챌린지 (lib/features/challenge.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/legacy.dart';
import '../../app/menus.dart';
import '../challenge.dart';

class CertEntry extends ConsumerWidget {
  const CertEntry({super.key, this.prefill});
  final CertPrefill? prefill;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ChallengePage(
    api: ref.watch(legacyApiProvider),
    store: ref.watch(tripStoreProvider),
  );
}
