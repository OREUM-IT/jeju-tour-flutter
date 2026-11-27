import 'package:flutter/widgets.dart';

import '../i18n/locale_controller.dart';
import '../i18n/public_text.dart';

/// 공공데이터 고유명사 (Bilingual) — the Korean original stays (lang ko) and
/// the screen-language translation follows in parentheses:
/// '원문 (translation)'. Korean screens / no translation yet → original only.
class Bilingual extends StatelessWidget {
  const Bilingual(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
    this.textAlign,
  });
  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;

  /// The plain string ('원문 (translation)').
  static String label(BuildContext context, String text) {
    final tr = translationOf(context.translator.fn, text);
    return tr.isEmpty ? text : '$text ($tr)';
  }

  @override
  Widget build(BuildContext context) {
    final tr = translationOf(context.translator.fn, text);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text, locale: const Locale('ko', 'KR')),
          if (tr.isNotEmpty) TextSpan(text: ' ($tr)'),
        ],
      ),
      style: style,
      maxLines: maxLines,
      overflow: overflow,
      textAlign: textAlign,
    );
  }
}
