/// The app: MaterialApp.router with the OREUM theme (화이트 · 블랙 · 한라봉),
/// the twelve languages, the i18n scope and the start-up layer (intro splash,
/// welcome modal, guide slides, universal links, password recovery).
library;

import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_providers.dart';
import '../core/maintenance.dart';
import '../core/warmup.dart';
import '../data/providers.dart';
import '../i18n/i18n.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import 'guide_slides.dart';
import 'intents.dart';
import 'intro_splash.dart';
import 'locations.dart';
import 'menus.dart';
import 'router.dart';
import 'shell_state.dart';
import 'welcome_modal.dart';

class OreumApp extends ConsumerWidget {
  const OreumApp({super.key, this.listenAppLinks = true});

  /// Follow https://www.oreumit.com links delivered while running (native).
  final bool listenAppLinks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choice = ref.watch(themeControllerProvider);
    final i18n = ref.watch(i18nProvider);
    final locale = ref.watch(localeProvider);
    final router = ref.watch(routerProvider);
    final theme = buildOreumTheme(choice, languageCode: locale.code);
    return MaterialApp.router(
      title: '오름잇 · OREUM IT',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      locale: locale.flutterLocale,
      supportedLocales: AppLocale.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: theme,
      darkTheme: theme,
      themeMode: choice.isDark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) => I18nScope(
        i18n: i18n,
        child: StartupLayer(
          router: router,
          listenAppLinks: listenAppLinks,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// The app's warm-up (App.tsx `warmServers()`): index · member · ai, on
/// every platform like the web and its Capacitor app.
final serverWarmUpProvider = Provider<ServerWarmUp>(
  (ref) => ServerWarmUp(
    ref.watch(apiClientProvider),
    prefs: ref.watch(sharedPreferencesProvider),
  ),
);

/// How long after the intro has closed the 점검 notice is given to the screen
/// reader. Closing the intro changes the route the screen reader is on (and
/// the welcome modal may open in the same frame), which stops what it is
/// saying; Flutter's own Form waits this long before its iOS announcement
/// "so that the announcement won't be interrupted" (widgets/form.dart).
const maintenanceNoticeDelay = Duration(seconds: 1);

/// Intro over everything, then the daily welcome modal; the guide slides on
/// request; universal links and the password-recovery jump. Start-up also
/// asks whether the service is in maintenance (and says so once to a screen
/// reader when it is) and wakes the server.
class StartupLayer extends ConsumerStatefulWidget {
  const StartupLayer({
    super.key,
    required this.router,
    required this.child,
    this.listenAppLinks = true,
  });
  final GoRouter router;
  final Widget child;
  final bool listenAppLinks;

  @override
  ConsumerState<StartupLayer> createState() => _StartupLayerState();
}

class _StartupLayerState extends ConsumerState<StartupLayer> {
  late final ShellState _shell = ref.read(shellStateProvider);
  StreamSubscription<Uri>? _links;
  bool _guideShowing = false;
  bool _recovery = false;

  /// The notice of the maintenance that is on now has been given to the
  /// screen reader. One way for as long as that maintenance lasts — REPLAY
  /// neither says it again nor takes the live region away — and back to
  /// false only when maintenance turns off.
  bool _noticeGiven = false;

  /// [ShellState.introOpen] as [_onShell] last saw it: the shell also tells
  /// about the guide and other changes, and only the intro going from open to
  /// closed starts [_settling].
  bool _introWasOpen = false;

  /// Runs for [maintenanceNoticeDelay] from the moment the intro has closed,
  /// whether or not maintenance is on yet. While it runs no notice is given;
  /// when it ends, the notice of a maintenance that is on is.
  Timer? _settling;

  BuildContext? get _navContext =>
      widget.router.routerDelegate.navigatorKey.currentContext;

  @override
  void initState() {
    super.initState();
    _introWasOpen = _shell.introOpen;
    _shell.addListener(_onShell);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onShell());
    // main.tsx installAppMaintenance(): 점검 중인지 — now and on every return
    // to the app (the web build: once, 1 s after start).
    ref.read(maintenanceProvider).install();
    // App.tsx: wake the server's functions while the intro (3 s) shows.
    // Not awaited; a failure changes nothing.
    unawaited(ref.read(serverWarmUpProvider).run());
    if (widget.listenAppLinks && !kIsWeb) {
      try {
        _links = AppLinks().uriLinkStream.listen(_onLink, onError: (_) {});
      } catch (_) {
        // No plugin (tests, desktop): links are not followed.
      }
    }
  }

  @override
  void dispose() {
    _shell.removeListener(_onShell);
    _links?.cancel();
    _settling?.cancel();
    super.dispose();
  }

  void _onLink(Uri uri) {
    if (!isSiteLink(uri)) return;
    final loc = webLocation(uri) ?? uri.toString();
    widget.router.go(loc);
  }

  /// The 점검 안내 띠's `role="status"` (src/shared/maintenance.ts
  /// maintenanceBannerHtml): both sentences are said once, when the server's
  /// answer turns maintenance on. Said from here because this layer lives as
  /// long as the app; the strip is rebuilt with every page (lib/app/shell.dart).
  ///
  /// With no intro on stage (a deep start, or maintenance that starts later)
  /// that is at once. While the intro is up, and for [maintenanceNoticeDelay]
  /// after it has closed, the notice waits: at a cold start the answer
  /// arrives a moment into the 3 s intro — or just after it, when the answer
  /// is slow or the intro was skipped —, and what is said then is cut off by
  /// the intro closing. [_introChanged] gives it when that time is over; a
  /// maintenance that ends before that takes its notice with it.
  void _onMaintenance(bool? before, bool on) {
    if (!mounted) return;
    if (!on) {
      // [_settling] runs on: a maintenance that is on again before it ends
      // waits for it like the first one.
      _noticeGiven = false;
      return;
    }
    if (before == true || _shell.introOpen || _settling != null) return;
    _giveNotice();
  }

  /// The intro has closed (the first time, or after REPLAY): no notice for
  /// [maintenanceNoticeDelay], then the one that is waiting, if any. An intro
  /// that is up again by then makes it wait for the next close.
  void _introChanged() {
    final open = _shell.introOpen;
    if (open == _introWasOpen) return;
    _introWasOpen = open;
    _settling?.cancel();
    _settling = open
        ? null
        : Timer(maintenanceNoticeDelay, () {
            _settling = null;
            if (!mounted || _noticeGiven || _shell.introOpen) return;
            if (!ref.read(maintenanceProvider).on) return;
            _giveNotice();
          });
  }

  /// SemanticsService: not every platform takes announcements — Android has
  /// deprecated them — so [MediaQuery.supportsAnnounceOf] is asked first.
  /// Where it says no, the live region in [build] speaks instead: it is
  /// mounted from now on.
  void _giveNotice() {
    setState(() => _noticeGiven = true);
    if (!MediaQuery.supportsAnnounceOf(context)) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        '$maintenanceMessage\n$maintenanceMessageEn',
        Directionality.of(context),
      ).catchError((Object _) {}),
    );
  }

  void _onShell() {
    if (!mounted) return;
    _maybeWelcome();
    _maybeGuide();
    _introChanged();
  }

  void _maybeWelcome() {
    if (ShellState.welcomeHandled || ShellState.deepStart) return;
    if (_shell.introOpen) return;
    final ctx = _navContext;
    if (ctx == null) return;
    ShellState.welcomeHandled = true;
    if (_shell.welcomeHiddenToday()) return;
    final intents = ref.read(appIntentsProvider);
    showWelcomeModal(
      ctx,
      onGo: intents.goMenu,
      onHideToday: _shell.hideWelcomeToday,
    );
  }

  void _maybeGuide() {
    if (!_shell.guideOpen || _guideShowing) return;
    final ctx = _navContext;
    if (ctx == null) return;
    _guideShowing = true;
    final intents = ref.read(appIntentsProvider);
    showGuideSlides(ctx, onGo: intents.goMenu).whenComplete(() {
      _guideShowing = false;
      _shell.guideOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final introOpen = ref.watch(shellStateProvider.select((s) => s.introOpen));
    // A password-reset link opens 내 계정 (auth.recovery).
    final recovery = ref.watch(
      authControllerProvider.select((a) => a.state.recovery),
    );
    if (recovery && !_recovery) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => ref.read(appIntentsProvider).go(AppView.account),
      );
    }
    _recovery = recovery;
    ref.listen(maintenanceProvider.select((m) => m.on), _onMaintenance);
    final maintenance = ref.watch(maintenanceProvider.select((m) => m.on));
    // The layers are siblings outside every route's focus scope, so the
    // intro's 건너뛰기 and the Navigator are sorted together when the view
    // itself is asked for its first (or last) focusable widget. The web build
    // asks before the first layout — the first build's autofocus makes the
    // browser focus the view — and the app's reading order would read their
    // boxes then ("RenderBox was not laid out" in the console at every start
    // through "/"). So the two layers are taken in the order they are written
    // in, the app and then the intro; inside each the order stays the app's
    // own (a Navigator takes the policy of the group around it).
    final order =
        FocusTraversalGroup.maybeOf(context) ?? ReadingOrderTraversalPolicy();
    // Each layer has a key: a layer that comes or goes (the live region
    // when maintenance starts or ends, the intro) must not make the framework
    // take another layer for it — the intro behind a new live region would be
    // built anew and start again from its first frame.
    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Stack(
        children: [
          Positioned.fill(
            key: const ValueKey('startup-app'),
            child: FocusTraversalGroup(
              policy: order,
              child: ExcludeSemantics(
                excluding: introOpen,
                child: widget.child,
              ),
            ),
          ),
          if (maintenance &&
              _noticeGiven &&
              !MediaQuery.supportsAnnounceOf(context))
            const Positioned(
              key: ValueKey('startup-maintenance-spoken'),
              left: 0,
              top: 0,
              width: 1,
              height: 1,
              child: _MaintenanceSpoken(),
            ),
          if (introOpen)
            Positioned.fill(
              key: const ValueKey('startup-intro'),
              child: FocusTraversalGroup(
                policy: order,
                child: IntroSplash(onDone: _shell.closeIntro),
              ),
            ),
        ],
      ),
    );
  }
}

/// Where the platform takes no announcement (Android): the two sentences of
/// the 점검 안내 띠 as a live region, which the screen reader speaks when it
/// appears — once, because this node stays while maintenance is on, whatever
/// page is open and also under a replayed intro. Nothing to see and nothing
/// to move to: the readable text is the strip on the page (the pattern of
/// Flutter's own CalendarDatePicker).
class _MaintenanceSpoken extends StatelessWidget {
  const _MaintenanceSpoken();

  @override
  Widget build(BuildContext context) => Semantics(
    key: const ValueKey('maintenance-spoken'),
    container: true,
    liveRegion: true,
    accessibilityFocusBlockType: AccessibilityFocusBlockType.blockNode,
    attributedLabel: AttributedString(
      '$maintenanceMessage\n$maintenanceMessageEn',
      attributes: [
        LocaleStringAttribute(
          range: const TextRange(start: 0, end: maintenanceMessage.length),
          locale: const Locale('ko', 'KR'),
        ),
        LocaleStringAttribute(
          range: const TextRange(
            start: maintenanceMessage.length + 1,
            end: maintenanceMessage.length + 1 + maintenanceMessageEn.length,
          ),
          locale: const Locale('en'),
        ),
      ],
    ),
  );
}

/// https://www.oreumit.com/… (and the apex) — links the app opens itself.
bool isSiteLink(Uri uri) =>
    (uri.scheme == 'https' || uri.scheme == 'http') &&
    (uri.host == 'www.oreumit.com' || uri.host == 'oreumit.com');
