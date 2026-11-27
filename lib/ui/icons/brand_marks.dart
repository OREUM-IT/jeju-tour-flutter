import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../theme/tokens.dart';

/// Brand and illustration marks drawn by the web as inline SVG:
/// the app logo, the screen-mode icons (Header.tsx ThemeIcon), the guide book
/// (GuideIcon), the intro glyph (IntroSplash JejuGlyph) and the social
/// sign-in marks (SocialAuth.tsx NaverMark / LineMark).
abstract final class BrandMarks {
  /// LINE 로고 (white, 24×24 viewBox).
  static const linePath =
      'M19.365 9.863c.349 0 .63.285.63.631 0 .345-.281.63-.63.63H17.61v1.125h1.755c.349 0 .63.283.63.63 0 .344-.281.629-.63.629h-2.386c-.345 0-.627-.285-.627-.629V8.108c0-.345.282-.63.63-.63h2.386c.346 0 .627.285.627.63 0 .349-.281.63-.63.63H17.61v1.125h1.755zm-3.855 3.016c0 .27-.174.51-.432.596-.064.021-.133.031-.199.031-.211 0-.391-.09-.51-.25l-2.443-3.317v2.94c0 .344-.279.629-.631.629-.346 0-.626-.285-.626-.629V8.108c0-.27.173-.51.43-.595.06-.023.136-.033.194-.033.195 0 .375.104.495.254l2.462 3.33V8.108c0-.345.282-.63.63-.63.345 0 .63.285.63.63v4.771zm-5.741 0c0 .344-.282.629-.631.629-.345 0-.627-.285-.627-.629V8.108c0-.345.282-.63.63-.63.346 0 .628.285.628.63v4.771zm-2.466.629H4.917c-.345 0-.63-.285-.63-.629V8.108c0-.345.285-.63.63-.63.348 0 .63.285.63.63v4.141h1.756c.348 0 .629.283.629.63 0 .344-.282.629-.629.629M24 10.314C24 4.943 18.615.572 12 .572S0 4.943 0 10.314c0 4.811 4.27 8.842 10.035 9.608.391.082.923.258 1.058.59.12.301.079.766.038 1.08l-.164 1.02c-.045.301-.24 1.186 1.049.645 1.291-.539 6.916-4.078 9.436-6.975C23.176 14.393 24 12.458 24 10.314';

  /// 네이버 N 로고.
  static const naverPath =
      'M16.273 12.845 7.376 0H0v24h7.726V11.156L16.624 24H24V0h-7.727v12.845Z';

  static const naverGreen = Color(0xFF03A94D);
  static const lineGreen = Color(0xFF06C755);
  static const kakaoYellow = Color(0xFFFEE500);
  static const kakaoInk = Color(0xFF191919);
  static const googleInk = Color(0xFF1F1F1F);
}

Widget _svg(String markup, double size) => ExcludeSemantics(
  child: SvgPicture.string(markup, width: size, height: size),
);

/// Header logo — assets/images/nav/logo.png (32×32 on the web).
class OreumLogo extends StatelessWidget {
  const OreumLogo({super.key, this.size = 32});
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/nav/logo.png',
    width: size,
    height: size,
    excludeFromSemantics: true,
    errorBuilder: (_, _, _) => SizedBox(width: size, height: size),
  );
}

/// 화면 모드 아이콘 — 화이트 해 · 블랙 달 · 한라봉.
class ThemeIcon extends StatelessWidget {
  const ThemeIcon(this.choice, {super.key, this.size = 20});
  final ThemeChoice choice;
  final double size;

  static const _line =
      'fill="none" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"';

  static String markup(ThemeChoice c) => switch (c) {
    ThemeChoice.light =>
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" stroke="#F59E0B" $_line>'
          '<circle cx="12" cy="12" r="4" fill="#F59E0B"/>'
          '<path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M4.93 19.07l1.41-1.41M17.66 6.34l1.41-1.41"/></svg>',
    ThemeChoice.dark =>
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" stroke="#6366F1" $_line>'
          '<path d="M20.5 14.5A8.5 8.5 0 1 1 9.5 3.5a7 7 0 0 0 11 11z" fill="#6366F1"/></svg>',
    ThemeChoice.orange =>
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
          '<ellipse cx="12" cy="15.4" rx="8.3" ry="7.1" fill="#F97316"/>'
          '<circle cx="12" cy="8.4" r="3.3" fill="#F97316"/>'
          '<path d="M9.2 10.6q2.8 1.3 5.6 0" fill="none" stroke="#C2410C" stroke-opacity=".55" stroke-width="1.1" stroke-linecap="round"/>'
          '<circle cx="8.3" cy="14" r="1.5" fill="#fff" fill-opacity=".45"/>'
          '<path d="M12 5.2V3.7" stroke="#7C4A1E" stroke-width="1.8" stroke-linecap="round"/>'
          '<path d="M12.3 4c1-1.9 3.5-2.5 5.4-1.5-.7 2-3.2 2.9-5.4 1.5z" fill="#16A34A"/></svg>',
  };

  @override
  Widget build(BuildContext context) => _svg(markup(choice), size);
}

/// 설명(이용안내) 아이콘 — 펼친 안내서.
class GuideIcon extends StatelessWidget {
  const GuideIcon({super.key, this.size = 20, required this.color});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final hex =
        '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return _svg(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="$hex" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">'
      '<path d="M12 7v14"/><path d="M3 18a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h5a4 4 0 0 1 4 4 4 4 0 0 1 4-4h5a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1h-6a3 3 0 0 0-3 3 3 3 0 0 0-3-3z"/></svg>',
      size,
    );
  }
}

/// 오름 · 한라산 능선 + 바다 물결 + 해 (IntroSplash JejuGlyph) on a primary
/// rounded square.
class JejuGlyph extends StatelessWidget {
  const JejuGlyph({super.key, this.size = 112, required this.color});
  final double size;

  /// The square's colour (primary).
  final Color color;
  @override
  Widget build(BuildContext context) {
    final hex =
        '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return _svg(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32">'
      '<rect width="32" height="32" rx="8" fill="$hex"/>'
      '<g fill="none" stroke="#fff" stroke-width="2">'
      '<path d="M6 20 10 15 13 17 18.5 10 26 20" stroke-linecap="square" stroke-linejoin="miter"/>'
      '<path d="M6 24.5q2.5-2 5 0t5 0 5 0 5 0" stroke-linecap="round"/></g>'
      '<circle cx="24.5" cy="8" r="1.8" fill="#fff"/></svg>',
      size,
    );
  }
}

/// LINE 로고 (white).
class LineMark extends StatelessWidget {
  const LineMark({super.key, this.size = 20});
  final double size;
  @override
  Widget build(BuildContext context) => _svg(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="#FFFFFF"><path d="${BrandMarks.linePath}"/></svg>',
    size,
  );
}

/// 네이버 N 로고 (white).
class NaverMark extends StatelessWidget {
  const NaverMark({super.key, this.size = 18});
  final double size;
  @override
  Widget build(BuildContext context) => _svg(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="#FFFFFF"><path d="${BrandMarks.naverPath}"/></svg>',
    size,
  );
}
