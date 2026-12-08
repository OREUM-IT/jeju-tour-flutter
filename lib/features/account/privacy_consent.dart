/// 개인정보처리방침 링크와 가입 동의 (client/features/auth/AccountPage.tsx
/// · SocialAuth.tsx, web commit 259583e): the '개인정보처리방침' link of the
/// account screen and the required consent box of e-mail sign-up step 1.
library;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsValidationResult;

import '../../core/privacy.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/common.dart' show openLink;
import '../../ui/pressable.dart';

/// `<a href={PRIVACY_URL} target="_blank" class="underline">개인정보처리방침</a>`
/// — an underlined caption link of its own (keyboard focus, screen-reader
/// link) that opens the policy in the external browser. 44 px tall like the
/// other text links of the form.
class PrivacyPolicyLink extends StatelessWidget {
  const PrivacyPolicyLink({super.key, this.bold = false, this.color});

  /// `font-semibold` (the consent box's link).
  final bool bold;

  /// Defaults to the text colour.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.tokens.fg;
    return Semantics(
      link: true,
      linkUrl: Uri.parse(privacyUrl),
      child: Pressable(
        onTap: () => openLink(context, privacyUrl),
        borderRadius: BorderRadius.circular(8),
        button: false,
        builder: (_, s) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Center(
              widthFactor: 1,
              child: Text(
                context.t('개인정보처리방침'),
                style: OreumType.caption
                    .weight(bold ? FontWeight.w600 : FontWeight.w400)
                    .copyWith(
                      color: c,
                      decoration: TextDecoration.underline,
                      decorationColor: c,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 만 14세 이상 · 개인정보처리방침 동의 — the required box of e-mail sign-up
/// step 1 (AccountPage.tsx `<label class="flex min-h-11 items-start gap-2
/// text-caption">` with a `required` checkbox; legal/privacy.html 9항).
///
/// The box and its sentence are one control (the sentence is the label and
/// tapping it ticks the box); the policy link is a separate control below
/// it, so opening the policy never ticks the box.
class PrivacyConsentCheck extends StatelessWidget {
  const PrivacyConsentCheck({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.invalid = false,
    this.focusNode,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  /// `<fieldset disabled={busy}>`.
  final bool enabled;

  /// A submit was refused because the box is not ticked (the browser's
  /// `required` check): the box is drawn in the danger colour.
  final bool invalid;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        MergeSemantics(
          child: Semantics(
            validationResult: invalid && !value
                ? SemanticsValidationResult.invalid
                : SemanticsValidationResult.none,
            child: MouseRegion(
              cursor: enabled
                  ? SystemMouseCursors.click
                  : SystemMouseCursors.forbidden,
              child: GestureDetector(
                key: const ValueKey('signup-agree'),
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: enabled ? () => onChanged(!value) : null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: Checkbox(
                          value: value,
                          focusNode: focusNode,
                          onChanged: enabled
                              ? (v) => onChanged(v ?? false)
                              : null,
                          activeColor: k.primary,
                          side: invalid && !value
                              ? BorderSide(color: k.danger, width: 2)
                              : null,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.t('만 14세 이상이며 개인정보처리방침에 동의합니다.'),
                          style: OreumType.caption.copyWith(color: k.fg),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            // Under the sentence: box 20 + gap 8, less the link's own 4.
            padding: EdgeInsets.only(left: 24),
            child: PrivacyPolicyLink(
              key: ValueKey('signup-privacy-link'),
              bold: true,
            ),
          ),
        ),
      ],
    );
  }
}
