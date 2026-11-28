/// useFetch(path) for WP1 widgets — one GET with loading / data / reload.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';

mixin FetchState<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  /// API path, e.g. '/exchange-rates'.
  String get fetchPath;

  bool fetchLoading = true;
  Object? fetchData;
  Object? fetchError;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(reload);
  }

  Future<void> reload() async {
    final seq = ++_seq;
    if (mounted) {
      setState(() {
        fetchLoading = true;
        fetchError = null;
      });
    }
    try {
      final d = await ref.read(apiClientProvider).get(fetchPath);
      if (!mounted || seq != _seq) return;
      setState(() {
        fetchData = d;
        fetchLoading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        fetchError = e;
        fetchData = null;
        fetchLoading = false;
      });
    }
  }
}
