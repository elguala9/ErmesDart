import 'dart:typed_data';

/// Concatenates a list of [Uint8List] buffers into a single contiguous buffer.
Uint8List composeUint8Array(List<Uint8List> arrays) {
  final totalLength = arrays.fold<int>(0, (sum, arr) => sum + arr.length);
  final result = Uint8List(totalLength);
  var offset = 0;
  for (final arr in arrays) {
    result.setRange(offset, offset + arr.length, arr);
    offset += arr.length;
  }
  return result;
}

/// Returns the missing numbers (holes) in the range [0, max) with
/// respect to the provided array.
///
/// [numbers] - The array of numbers
/// [max] - The maximum value of the range (exclusive)
/// Returns an array of missing numbers in the range [0, max)
List<int> getMissingIndices(List<int> numbers, int max) {
  final numbersSet = numbers.toSet();
  final missing = <int>[];

  for (var i = 0; i < max; i++) {
    if (!numbersSet.contains(i)) {
      missing.add(i);
    }
  }

  return missing;
}
