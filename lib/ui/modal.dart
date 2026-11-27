import 'package:flutter/material.dart';

import '../i18n/locale_controller.dart';
import '../theme/breakpoints.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'icons/oreum_icons.dart';
import 'pressable.dart';

/// Modal widths (MODAL_W): sm 384 · md 512 · lg 768 · xl 896.
enum ModalSize {
  sm(384),
  md(512),
  lg(768),
  xl(896);

  const ModalSize(this.maxWidth);
  final double maxWidth;
}

/// Scrim — ink #191F28 at 40%.
const modalScrim = Color(0x66191F28);

/// Opens the web's responsive `<Modal>`: a bottom sheet with a grab handle
/// below 640 px (top radius 16, max 90% height), a centred dialog from 640
/// (radius 16, ring line, max 85% height). Esc and a scrim tap close it.
/// Always on the root navigator so it covers the header and bottom nav
/// (z 2000).
///
/// [hero] puts a full-bleed picture on top with a floating 44 px close
/// button; the body overlaps it by 24 px with a 24 px top radius and draws
/// its own title.
Future<T?> showOreumModal<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  ModalSize size = ModalSize.md,
  Widget? hero,
  bool barrierDismissible = true,
  RouteSettings? routeSettings,
}) {
  final wide = MediaQuery.sizeOf(context).width >= Breakpoints.sm;
  Widget body(BuildContext ctx) => OreumModalFrame(
    title: title,
    hero: hero,
    sheet: !wide,
    child: Builder(builder: builder),
  );
  if (!wide) {
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      // OreumModalFrame draws the web's grab handle itself.
      showDragHandle: false,
      isDismissible: barrierDismissible,
      enableDrag: barrierDismissible,
      barrierColor: modalScrim,
      backgroundColor: context.tokens.surface,
      elevation: 0,
      routeSettings: routeSettings,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .9,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: body,
    );
  }
  return showDialog<T>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: barrierDismissible,
    barrierColor: modalScrim,
    barrierLabel: context.t('닫기'),
    routeSettings: routeSettings,
    builder: (ctx) {
      final k = ctx.tokens;
      final h = MediaQuery.sizeOf(ctx).height;
      return Dialog(
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: k.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: k.line),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: size.maxWidth,
            maxHeight: h * .85,
          ),
          child: body(ctx),
        ),
      );
    },
  );
}

/// The modal's inner layout — scrollable body with the title row and the
/// 40 px close button (or the hero layout).
class OreumModalFrame extends StatelessWidget {
  const OreumModalFrame({
    super.key,
    required this.title,
    required this.child,
    this.hero,
    this.sheet = false,
  });
  final String title;
  final Widget child;
  final Widget? hero;
  final bool sheet;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.sm;
    final padH = wide ? 24.0 : 20.0;
    void close() => Navigator.of(context).maybePop();
    final closeLabel = context.t('닫기');
    if (hero != null) {
      return Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: title,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  hero!,
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Pressable(
                      onTap: close,
                      semanticLabel: closeLabel,
                      borderRadius: BorderRadius.circular(44),
                      builder: (_, s) => Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: k.surface.withValues(
                            alpha: s.hovered ? 1 : .95,
                          ),
                        ),
                        child: OreumIcon('x', size: 20, color: k.fg),
                      ),
                    ),
                  ),
                ],
              ),
              Transform.translate(
                offset: const Offset(0, -24),
                child: Container(
                  decoration: BoxDecoration(
                    color: k.surface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  padding: EdgeInsets.fromLTRB(padH, 20, padH, 24),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(padH, wide ? 20 : 8, padH, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (sheet)
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: k.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: OreumType.headline
                              .weight(FontWeight.w700)
                              .copyWith(color: k.fg),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Transform.translate(
                    offset: const Offset(8, 0),
                    child: Pressable(
                      onTap: close,
                      semanticLabel: closeLabel,
                      tooltip: closeLabel,
                      borderRadius: BorderRadius.circular(40),
                      builder: (_, s) => Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: s.hovered ? k.fill : null,
                        ),
                        child: OreumIcon(
                          'x',
                          size: 20,
                          color: s.hovered ? k.fg : k.fgMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

/// Pops every popup (dialogs, sheets, popovers) on the root navigator —
/// the shell calls it before navigating (go() closes the guide/welcome).
void closeAllPopups(NavigatorState navigator) =>
    navigator.popUntil((route) => route is! PopupRoute);
