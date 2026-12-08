/// 간편 로그인 · 로그인 수단 연결 (client/features/auth/SocialAuth.tsx) — the
/// UI over [SocialAuthService] (lib/auth): provider buttons in the brand
/// colours, the LINE region sheet, the deemed-consent sentence for a first
/// social sign-up (signed out only), and the callback messages.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/auth_providers.dart';
import '../../auth/social_auth.dart';
import '../../auth/social_auth_service.dart';
import '../../core/maintenance.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/icons/brand_marks.dart';
import '../../ui/modal.dart';
import '../../ui/pressable.dart';
import 'form_kit.dart';
import 'privacy_consent.dart';

/// Naver login BI green and the LINE button green.
const naverGreen = Color(0xFF03A94D);
const lineGreen = Color(0xFF06C755);

class SocialAuthBlock extends ConsumerStatefulWidget {
  const SocialAuthBlock({
    super.key,
    this.disabled = false,
    required this.onSignedIn,
  });
  final bool disabled;
  final VoidCallback onSignedIn;

  @override
  ConsumerState<SocialAuthBlock> createState() => _SocialAuthBlockState();
}

class _SocialAuthBlockState extends ConsumerState<SocialAuthBlock> {
  late final SocialAuthService _service = ref.read(socialAuthProvider);
  String _lastMessage = '';

  /// A 점검 refusal of an earlier visit was in the service when this block
  /// was made. The service drops it after the first frame (dropping
  /// notifies, which cannot be done while building); until then it is not
  /// built here, so that the first frame neither shows nor announces a
  /// sentence that is not this visit's (the web's `<SocialAuth>` starts with
  /// `useState('')`).
  bool _staleMaintenance = false;

  @override
  void initState() {
    super.initState();
    _lastMessage = _service.message;
    _staleMaintenance = _service.hasStaleMaintenance;
    // 점검 중에는 소셜 가입 · 로그인을 막는다 (SocialAuth.tsx start).
    _service.maintenanceNow = ref.read(maintenanceProvider).check;
    _service.addListener(_changed);
    // After the first frame: loading notifies listeners at once.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // A 점검 sentence from an earlier visit is not this one's.
      _service.clearStaleMaintenance();
      if (_staleMaintenance) setState(() => _staleMaintenance = false);
      _service.loadProviders();
    });
  }

  @override
  void dispose() {
    _service.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    // Whatever the service says from here on is this visit's (a new press
    // during 점검 shows its refusal).
    _staleMaintenance = false;
    final m = _service.message;
    if (m != _lastMessage) {
      _lastMessage = m;
      // A social sign-in (not a link) finished: route like the form does.
      if (m == SocialAuthMessages.signedIn) widget.onSignedIn();
    }
    if (mounted) setState(() {});
  }

  Future<void> _openLine(List<LineRegion> regions) async {
    if (regions.length == 1) {
      await _service.start(regions.first.provider, disabled: widget.disabled);
      return;
    }
    if (regions.length < 2) return;
    final picked = await showOreumModal<SocialProvider>(
      context,
      title: context.t('LINE 계정을 만든 지역을 고르세요'),
      size: ModalSize.sm,
      builder: (ctx) => _LineRegionSheet(regions: regions),
    );
    if (picked != null) {
      await _service.start(picked, disabled: widget.disabled);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final auth = ref.watch(authControllerProvider).state;
    final session = auth.session;
    // 로그인 수단이 켜져 있는지 — the buttons do not wait for the answers:
    // Google · 카카오 can be pressed from the start, 네이버 · LINE once an
    // answer says they are on (SocialAuth.tsx on() / waiting()).
    final switches = _service.switches;
    final busy = _service.busy;
    final linked = <String>{
      for (final i in session?.user.identities ?? const []) i.provider,
    };
    final locale = context.appLocale.code;
    final lineRegions = LineRegion.ordered(switches.enabled, locale);
    final lineOn = lineRegions.isNotEmpty;
    final lineWaiting =
        !lineOn && LineRegion.values.any((r) => switches.waiting(r.provider));
    final lineConnected =
        session != null &&
        LineRegion.values.any((r) => linked.contains(r.provider.id));
    final lineBusy = busy != null && busy.isLine;
    final signedIn = session != null;
    final error = _staleMaintenance && _service.error == maintenanceMessage
        ? ''
        : _service.error;

    Widget button(SocialProvider p) {
      final connected = signedIn && linked.contains(p.id);
      final label = switch (p) {
        SocialProvider.google => signedIn ? 'Google 계정 연결' : 'Google로 계속하기',
        SocialProvider.kakao => signedIn ? '카카오 계정 연결' : '카카오로 계속하기',
        _ => signedIn ? '네이버 계정 연결' : '네이버로 계속하기',
      };
      final state = connected
          ? '연결됨'
          : busy == p
          ? '연결 중…'
          : switches.notReady(p)
          ? '준비 중'
          : '';
      final enabled =
          !widget.disabled &&
          busy == null &&
          !auth.loading &&
          !connected &&
          switches.on(p);
      final (bg, fg, ring) = switch (p) {
        SocialProvider.kakao => (
          const Color(0xFFFEE500),
          const Color(0xFF191919),
          null,
        ),
        SocialProvider.naver => (naverGreen, Colors.white, null),
        _ => (Colors.white, const Color(0xFF1F1F1F), const Color(0xFFD1D5DB)),
      };
      return _BrandButton(
        key: ValueKey('social-${p.id}'),
        onPressed: enabled
            ? () => _service.start(p, disabled: widget.disabled)
            : null,
        background: bg,
        foreground: fg,
        ring: ring,
        leading: p == SocialProvider.naver ? const NaverMark() : null,
        label: context.t(label),
        state: state.isEmpty ? '' : context.t(state),
      );
    }

    final visible = [
      SocialProvider.google,
      SocialProvider.kakao,
      if (switches.on(SocialProvider.naver) ||
          switches.waiting(SocialProvider.naver))
        SocialProvider.naver,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            context.t(signedIn ? '로그인 수단 연결' : '간편 로그인'),
            style: OreumType.label
                .weight(FontWeight.w600)
                .copyWith(color: k.fg),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          context.t(
            signedIn
                ? '현재 계정에 연결하면 기존에 저장한 여행 코스를 그대로 사용할 수 있어요.'
                : '이미 회원이라면 기존 방법으로 로그인한 후 내 계정에서 연결해 주세요.',
          ),
          style: OreumType.caption.copyWith(color: k.fgMuted),
        ),
        const SizedBox(height: 12),
        for (final p in visible) ...[button(p), const SizedBox(height: 8)],
        if (lineOn || lineWaiting) ...[
          _BrandButton(
            key: const ValueKey('social-line'),
            onPressed:
                widget.disabled ||
                    busy != null ||
                    auth.loading ||
                    lineConnected ||
                    !lineOn
                ? null
                : () => _openLine(lineRegions),
            background: lineGreen,
            foreground: Colors.white,
            leading: const LineMark(),
            label: context.t(signedIn ? 'LINE 계정 연결' : 'LINE으로 계속하기'),
            state: lineConnected
                ? context.t('연결됨')
                : lineBusy
                ? context.t('연결 중…')
                : '',
          ),
          const SizedBox(height: 8),
        ],
        if (_service.settingsError)
          Align(
            alignment: Alignment.centerLeft,
            child: UnderlineButton(
              label: context.t('로그인 옵션 다시 불러오기'),
              onPressed: _service.loadProviders,
            ),
          ),
        // 간편 로그인 첫 가입 = 동의한 것으로 본다 (signed out only; not when
        // linking a provider to the member's account).
        if (!signedIn) ...[
          const SizedBox(height: 4),
          Text(
            context.t('간편 로그인으로 처음 가입하면 만 14세 이상이며 개인정보처리방침에 동의한 것으로 봅니다.'),
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: PrivacyPolicyLink(
              key: const ValueKey('social-privacy-link'),
              color: k.fgMuted,
            ),
          ),
        ],
        if (_service.message.isNotEmpty)
          Semantics(
            liveRegion: true,
            child: Text(
              context.t(_service.message),
              style: OreumType.caption.copyWith(color: k.textPrimary),
            ),
          ),
        if (error.isNotEmpty)
          Semantics(
            liveRegion: true,
            child: Text(
              context.t(error),
              style: OreumType.caption.copyWith(color: k.danger),
            ),
          ),
      ],
    );
  }
}

/// `min-h-12 rounded-xl px-4 text-label font-semibold` brand button.
class _BrandButton extends StatelessWidget {
  const _BrandButton({
    super.key,
    required this.onPressed,
    required this.background,
    required this.foreground,
    required this.label,
    required this.state,
    this.ring,
    this.leading,
  });
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final Color? ring;
  final Widget? leading;
  final String label;
  final String state;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onPressed,
    borderRadius: BorderRadius.circular(12),
    disabledOpacity: .5,
    semanticLabel: state.isEmpty ? label : '$label $state',
    builder: (_, s) => Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: ring == null ? null : Border.all(color: ring!),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8)],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: OreumType.label
                  .weight(FontWeight.w600)
                  .copyWith(color: foreground),
            ),
          ),
          if (state.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(state, style: OreumType.caption.copyWith(color: foreground)),
          ],
        ],
      ),
    ),
  );
}

/// LINE 지역 고르기 — LINE accounts sign in only through the channel of the
/// country they were made in.
class _LineRegionSheet extends StatelessWidget {
  const _LineRegionSheet({required this.regions});
  final List<LineRegion> regions;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.t('LINE 은 계정을 만든 나라의 로그인 창으로만 로그인할 수 있어요.'),
          style: OreumType.caption.copyWith(color: k.fgMuted),
        ),
        const SizedBox(height: 16),
        for (final r in regions) ...[
          _BrandButton(
            key: ValueKey('line-${r.id}'),
            onPressed: () => Navigator.of(context).pop(r.provider),
            background: lineGreen,
            foreground: Colors.white,
            leading: const LineMark(),
            label: context.t('{region} LINE 계정', {
              'region': context.t(r.label),
            }),
            state: '',
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 4),
        Pressable(
          onTap: () => Navigator.of(context).pop(),
          borderRadius: BorderRadius.circular(12),
          builder: (_, s) => Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: s.hovered ? k.fill : null,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              context.t('취소'),
              style: OreumType.caption
                  .weight(FontWeight.w600)
                  .copyWith(color: k.fgMuted),
            ),
          ),
        ),
      ],
    );
  }
}
