/// Returns [value] typed as [T], replacing an `as` cast in test code.
///
/// Throws a [StateError] naming [what] when [value] is not a [T], so a
/// mismatch fails the test with a readable message.
T typedAs<T>(Object? value, [String what = 'value']) {
  if (value is! T) {
    throw StateError('expected $what to be $T, got ${value.runtimeType}');
  }
  return value;
}
