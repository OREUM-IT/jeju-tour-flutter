/// Whether this process is a `flutter test` run (the FLUTTER_TEST
/// environment variable). Used only to keep the hero slider's endless
/// auto-advance from stalling `pumpAndSettle` in widget tests; the app itself
/// always animates.
library;

export 'run_env_stub.dart' if (dart.library.io) 'run_env_io.dart';
