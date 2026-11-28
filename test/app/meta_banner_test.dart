import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';

import 'app_harness.dart';

void main() {
  setUp(() {
    ShellState.resetForTest(deep: true);
    ShellState.introSeen = true;
    ShellState.welcomeHandled = true;
  });

  // A deep link to a screen that loads /meta: the shell's meta banner
  // listens from the first frame, so the load must not notify mid-build.
  for (final location in ['/data', '/theme/hike/plan']) {
    testWidgets('deep link to $location builds cleanly', (tester) async {
      await pumpApp(tester, width: 360, location: location);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await unpumpApp(tester);
    });
  }
}
