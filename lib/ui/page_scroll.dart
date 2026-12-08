import 'package:flutter/material.dart';

import '../theme/breakpoints.dart';

/// What the app shell gives every page: what starts its scroll (the 점검
/// 안내 띠, which the web puts in the page flow as the first child of
/// `<body>`, so it scrolls away) and the site footer (데이터 출처 · 규제
/// 확인 · REPLAY) that ends it, like the web's `<footer>` below the content.
/// Provided by lib/app/shell.dart; absent in isolated widget tests.
class PageChrome extends InheritedWidget {
  const PageChrome({
    super.key,
    this.top,
    required this.footer,
    required super.child,
  });

  /// Builds the start of each [PageScroll]: across the whole width, before
  /// the content, scrolling with it.
  final WidgetBuilder? top;

  /// Builds the footer at the end of each [PageScroll].
  final WidgetBuilder? footer;

  static PageChrome? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageChrome>();

  @override
  bool updateShouldNotify(PageChrome old) =>
      old.top != top || old.footer != footer;
}

/// The web page frame: one vertical scroll with the content centred at
/// max-width 1212 and 16/24 px gutters (`mx-auto max-w-[1212px] px-4
/// md:px-6`), preceded by what the shell puts at the start of the page
/// ([PageChrome.top]) and followed by the shell footer at the bottom
/// (`mt-auto`); both span the whole width, outside the column and gutters.
///
/// Every entry page should use this (or [AppScreen]) as its root so the
/// notice strip, footer, gutters and scroll-to-top behave like the web.
class PageScroll extends StatelessWidget {
  const PageScroll({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.only(top: 24, bottom: 48),
    this.maxWidth = Breakpoints.contentMax,
    this.gutters = true,
    this.controller,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
    this.footer = true,
    this.background,
  });

  final List<Widget> children;

  /// Vertical padding inside the content column (gutters are added).
  final EdgeInsets padding;
  final double maxWidth;
  final bool gutters;
  final ScrollController? controller;
  final CrossAxisAlignment crossAxisAlignment;

  /// Set false to leave the shell footer out (full-screen tools).
  final bool footer;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final g = gutters ? Breakpoints.gutter(w) : 0.0;
    final chrome = PageChrome.maybeOf(context);
    final topBuilder = chrome?.top;
    final footerBuilder = footer ? chrome?.footer : null;
    final content = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding.add(EdgeInsets.symmetric(horizontal: g)),
          child: Column(
            crossAxisAlignment: crossAxisAlignment,
            mainAxisSize: MainAxisSize.min,
            children: children,
          ),
        ),
      ),
    );
    Widget view = CustomScrollView(
      controller: controller,
      slivers: [
        if (topBuilder != null)
          SliverToBoxAdapter(child: Builder(builder: topBuilder)),
        SliverToBoxAdapter(child: content),
        if (footerBuilder != null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Builder(builder: footerBuilder),
            ),
          ),
      ],
    );
    if (background != null) view = ColoredBox(color: background!, child: view);
    return view;
  }
}
