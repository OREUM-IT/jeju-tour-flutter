// PageScroll with the shell's PageChrome: what the shell puts at the start of
// a page (the 점검 안내 띠) is in the page flow like the web's first child of
// <body> — across the whole width, before the content, scrolling away with
// it — and the footer still ends the scroll.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/ui/app_screen.dart';
import 'package:jeju_tour_flutter/ui/page_scroll.dart';

const _top = ValueKey('top');
const _footer = ValueKey('footer');
const _body = ValueKey('body');

Widget _topBuilder(BuildContext context) => Container(
  key: _top,
  width: double.infinity,
  height: 60,
  color: const Color(0xFFFFE08A),
);

Widget _footerBuilder(BuildContext context) =>
    const SizedBox(key: _footer, width: double.infinity, height: 40);

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  double width = 360,
  double height = 600,
  WidgetBuilder? top = _topBuilder,
  bool chrome = true,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: chrome
            ? PageChrome(top: top, footer: _footerBuilder, child: page)
            : page,
      ),
    ),
  );
}

Widget _page({double bodyHeight = 1500, bool footer = true}) => PageScroll(
  footer: footer,
  children: [SizedBox(key: _body, height: bodyHeight)],
);

void main() {
  testWidgets('the shell\'s top starts the scroll across the whole width, '
      'outside the column and its gutters', (tester) async {
    await _pump(tester, _page(), width: 1600);
    final top = tester.getRect(find.byKey(_top));
    expect(top, const Rect.fromLTWH(0, 0, 1600, 60));
    // The content keeps its max-width column, gutters and top padding below.
    final body = tester.getRect(find.byKey(_body));
    expect(body.left, (1600 - 1212) / 2 + 24);
    expect(body.width, 1212 - 48);
    expect(body.top, 60 + 24);
    expect(
      find.ancestor(
        of: find.byKey(_top),
        matching: find.byType(CustomScrollView),
      ),
      findsOneWidget,
    );
  });

  testWidgets('it scrolls away with the page and comes back at the top', (
    tester,
  ) async {
    await _pump(tester, _page());
    expect(tester.getRect(find.byKey(_top)).top, 0);
    expect(tester.getRect(find.byKey(_body)).top, 60 + 24);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.byKey(_top), findsNothing);
    expect(tester.getRect(find.byKey(_body)).top, 60 + 24 - 300);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(_top)).top, 0);
  });

  testWidgets('the footer still ends the scroll, at the bottom of a short '
      'page', (tester) async {
    await _pump(tester, _page(bodyHeight: 100));
    expect(tester.getRect(find.byKey(_top)).top, 0);
    expect(tester.getRect(find.byKey(_footer)).bottom, 600);
    // A page without the footer keeps the top.
    await _pump(tester, _page(bodyHeight: 100, footer: false));
    expect(find.byKey(_top), findsOneWidget);
    expect(find.byKey(_footer), findsNothing);
  });

  testWidgets('AppScreen pages get it too, above their narrow column', (
    tester,
  ) async {
    await _pump(
      tester,
      Builder(
        builder: (context) =>
            const AppScreen(children: [SizedBox(key: _body, height: 900)]),
      ),
      width: 1000,
    );
    expect(
      tester.getRect(find.byKey(_top)),
      const Rect.fromLTWH(0, 0, 1000, 60),
    );
    expect(tester.getRect(find.byKey(_body)).width, 480);
  });

  testWidgets('nothing is added without a top builder or without the shell', (
    tester,
  ) async {
    await _pump(tester, _page(), top: null);
    expect(find.byKey(_top), findsNothing);
    expect(tester.getRect(find.byKey(_body)).top, 24);
    expect(find.byKey(_footer), findsNothing, reason: 'below the fold');

    await _pump(tester, _page(bodyHeight: 100), chrome: false);
    expect(find.byKey(_top), findsNothing);
    expect(find.byKey(_footer), findsNothing);
    expect(tester.getRect(find.byKey(_body)).top, 24);
  });
}
