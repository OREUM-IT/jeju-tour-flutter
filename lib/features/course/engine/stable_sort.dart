/// Array.prototype.sort is stable; Dart's List.sort is not above 32 items.
library;

import 'package:collection/collection.dart' show mergeSort;

extension StableSort<T> on List<T> {
  /// Sorts in place, keeping the original order of equal items.
  void sortStable(int Function(T a, T b) compare) =>
      mergeSort(this, compare: compare);
}
