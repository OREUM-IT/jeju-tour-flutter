/// ENTRY SLOT — WP9 (로그인 · 회원가입 · 내 계정). Owned by WP9: replace this
/// file only.
///
/// Fixed signature (the router builds it; keep it):
///
/// ```dart
/// const AccountEntry({Key? key, AccountReturn? returnTo});
///     // '/account' (web ?account). [returnTo] is the pending account return
///     // (course-save / saved / theme-create / eco-stamps) for the context
///     // banners. After a successful sign-in call
///     // `ref.read(appIntentsProvider).signedIn()`, which consumes the return
///     // target and routes there. 내 여행 = go(AppView.saved).
/// ```
///
/// TripsEntry (features/trips) embeds this when signed out.
library;

import 'package:flutter/material.dart';

import '../../auth/account_return.dart';
import '../../ui/page_scroll.dart';
import 'account_page.dart';

class AccountEntry extends StatelessWidget {
  const AccountEntry({super.key, this.returnTo});
  final AccountReturn? returnTo;

  @override
  Widget build(BuildContext context) => PageScroll(
    padding: EdgeInsets.zero,
    children: [AccountPage(returnTo: returnTo)],
  );
}
