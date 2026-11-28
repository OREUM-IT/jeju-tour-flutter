/// 회원 정보 칸 (client/features/auth/ProfileFields.tsx + PhoneField.tsx).
library;

import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../models/member.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/inputs.dart';
import 'country_names.dart';
import 'form_kit.dart';
import 'phone_input.dart';

/// profileErrorMessage (i18n keys).
String profileErrorMessage(ProfileError error) => switch (error) {
  ProfileError.nickname => '닉네임은 1~40자로 입력해 주세요.',
  ProfileError.name => '이름은 100자 이내로 입력해 주세요.',
  ProfileError.nationality => '목록에서 국적을 선택해 주세요.',
  ProfileError.phone => '국가번호를 선택하고 올바른 전화번호를 입력해 주세요.',
  ProfileError.format => '입력한 회원 정보를 확인해 주세요.',
};

ProfileFields _with(
  ProfileFields v, {
  String? nickname,
  String? fullName,
  String? nationality,
  String? phone,
}) => ProfileFields(
  nickname: nickname ?? v.nickname,
  fullName: fullName ?? v.fullName,
  nationality: nationality ?? v.nationality,
  phone: phone ?? v.phone,
);

/// Nickname (required), name, nationality and phone (optional).
class ProfileFieldsForm extends StatefulWidget {
  const ProfileFieldsForm({
    super.key,
    required this.value,
    required this.onChanged,
    required this.prefix,
    this.enabled = true,
  });
  final ProfileFields value;
  final ValueChanged<ProfileFields> onChanged;
  final String prefix;
  final bool enabled;

  @override
  State<ProfileFieldsForm> createState() => _ProfileFieldsFormState();
}

class _ProfileFieldsFormState extends State<ProfileFieldsForm> {
  late final _nick = TextEditingController(text: widget.value.nickname);
  late final _name = TextEditingController(text: widget.value.fullName);

  @override
  void didUpdateWidget(ProfileFieldsForm old) {
    super.didUpdateWidget(old);
    // A server response / reset replaces the values.
    if (widget.value.nickname != _nick.text) {
      _nick.text = widget.value.nickname;
    }
    if (widget.value.fullName != _name.text) {
      _name.text = widget.value.fullName;
    }
  }

  @override
  void dispose() {
    _nick.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final locale = context.appLocale;
    final muted = OreumType.caption.copyWith(color: k.fgMuted);
    final v = widget.value;
    final order = countryOrder[locale] ?? countryOrder[AppLocale.ko]!;
    final allowed = countryCodes.toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(context.t('닉네임은 필수이며 이름·국적·전화번호는 선택 사항입니다.'), style: muted),
        const SizedBox(height: 16),
        FieldBlock(
          label: context.t('닉네임'),
          trailing: Text(
            context.t('(필수)'),
            style: OreumType.caption.copyWith(color: k.textPrimary),
          ),
          child: OreumField(
            key: ValueKey('${widget.prefix}-nickname'),
            controller: _nick,
            enabled: widget.enabled,
            maxLength: 80,
            autofillHints: const [AutofillHints.nickname],
            onChanged: (s) => widget.onChanged(_with(v, nickname: s)),
          ),
        ),
        const SizedBox(height: 16),
        FieldBlock(
          label: context.t('이름'),
          trailing: Text(context.t('(선택)'), style: muted),
          child: OreumField(
            key: ValueKey('${widget.prefix}-name'),
            controller: _name,
            enabled: widget.enabled,
            maxLength: 200,
            autofillHints: const [AutofillHints.name],
            onChanged: (s) => widget.onChanged(_with(v, fullName: s)),
          ),
        ),
        const SizedBox(height: 16),
        FieldBlock(
          label: context.t('국적'),
          trailing: Text(context.t('(선택)'), style: muted),
          child: OreumSelect<String>(
            key: ValueKey('${widget.prefix}-nationality'),
            value: v.nationality,
            options: [
              SelectOption('', context.t('선택 안 함')),
              for (final c in order)
                if (allowed.contains(c))
                  SelectOption(c, countryName(c, locale)),
            ],
            onChanged: widget.enabled
                ? (c) => widget.onChanged(_with(v, nationality: c))
                : null,
          ),
        ),
        const SizedBox(height: 16),
        PhoneField(
          value: v.phone,
          prefix: widget.prefix,
          enabled: widget.enabled,
          onChanged: (p) => widget.onChanged(_with(v, phone: p)),
        ),
        const SizedBox(height: 16),
        Text(
          context.t(
            '회원 정보는 계정 관리에 사용하며 다른 회원에게 공개되지 않습니다. 내 계정에서 수정하거나 선택 정보를 지울 수 있어요.',
          ),
          style: muted,
        ),
      ],
    );
  }
}

/// 전화번호 — 국가번호 select + local number with automatic hyphens.
class PhoneField extends StatefulWidget {
  const PhoneField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.prefix,
    this.enabled = true,
  });
  final String value;
  final ValueChanged<String> onChanged;
  final String prefix;
  final bool enabled;

  @override
  State<PhoneField> createState() => _PhoneFieldState();
}

class _PhoneFieldState extends State<PhoneField> {
  late PhoneDraft _draft = phoneFromValue(widget.value);
  late final _text = TextEditingController(text: _draft.text);

  @override
  void didUpdateWidget(PhoneField old) {
    super.didUpdateWidget(old);
    // Parent changes come from a server response / reset; local keystrokes
    // already carry this emitted value.
    if (widget.value != _draft.value) {
      _draft = phoneFromValue(widget.value, _draft.country);
      _text.value = TextEditingValue(
        text: _draft.text,
        selection: TextSelection.collapsed(offset: _draft.text.length),
      );
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _publish(PhoneDraft next, {int? caretDigits}) {
    setState(() => _draft = next);
    final caret = caretDigits == null
        ? next.text.length
        : caretAfterDigits(next.text, caretDigits);
    _text.value = TextEditingValue(
      text: next.text,
      selection: TextSelection.collapsed(offset: caret),
    );
    widget.onChanged(next.value);
  }

  void _onText(String raw) {
    final sel = _text.selection;
    final at = sel.isValid ? sel.baseOffset : raw.length;
    final shorter = raw.length < _draft.text.length;
    final edit = removePhoneSeparator(
      _draft.text,
      raw,
      at,
      backward: shorter && at < _draft.text.length,
      forward: shorter && at >= _draft.text.length,
    );
    final next = editPhone(edit.text, _draft.country);
    final end = at == raw.length;
    _publish(
      next,
      caretDigits: end
          ? null
          : edit.text
                .substring(0, edit.caret.clamp(0, edit.text.length))
                .replaceAll(RegExp(r'\D'), '')
                .length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final locale = context.appLocale;
    final muted = OreumType.caption.copyWith(color: k.fgMuted);
    final order = countryOrder[locale] ?? countryOrder[AppLocale.ko]!;
    final known = phoneCountries.toSet();
    final c = _draft.country;
    final select = FieldBlock(
      small: true,
      label: context.t('국가번호'),
      child: OreumSelect<String>(
        key: ValueKey('${widget.prefix}-calling-code'),
        value: c,
        options: [
          if (c.isEmpty) SelectOption('', context.t('국가번호 선택')),
          if (c.startsWith('+')) SelectOption(c, '${context.t('국제 서비스')} $c'),
          for (final code in order)
            if (known.contains(code))
              SelectOption(
                code,
                '${countryName(code, locale)} +${callingCode(code)}',
              ),
        ],
        onChanged: widget.enabled
            ? (v) => _publish(editPhone(_draft.text, v))
            : null,
      ),
    );
    final input = FieldBlock(
      small: true,
      label: context.t('전화번호'),
      child: OreumField(
        key: ValueKey('${widget.prefix}-phone'),
        controller: _text,
        enabled: widget.enabled,
        maxLength: 32,
        keyboardType: TextInputType.phone,
        autofillHints: const [AutofillHints.telephoneNumberNational],
        hint: c == 'KR' ? '010-1234-5678' : context.t('전화번호 입력'),
        onChanged: _onText,
      ),
    );
    return Semantics(
      container: true,
      label: context.t('전화번호'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(
              text: context.t('전화번호'),
              children: [
                const TextSpan(text: ' '),
                TextSpan(text: context.t('(선택)'), style: muted),
              ],
            ),
            style: OreumType.label
                .weight(FontWeight.w600)
                .copyWith(color: k.fg),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, box) =>
                MediaQuery.sizeOf(context).width >= Breakpoints.sm &&
                    box.maxWidth >= 300
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: select),
                      const SizedBox(width: 12),
                      Expanded(child: input),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [select, const SizedBox(height: 12), input],
                  ),
          ),
          const SizedBox(height: 8),
          Text(
            context.t('국가번호를 선택하고 전화번호를 입력해 주세요. 하이픈은 자동으로 표시됩니다.'),
            style: muted,
          ),
          const SizedBox(height: 8),
          Text(context.t('전화번호는 연락처로만 사용하며 문자 인증은 하지 않습니다.'), style: muted),
        ],
      ),
    );
  }
}
