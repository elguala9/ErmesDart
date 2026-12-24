import 'package:iermes/iermes.dart';

/// Thrown when the NAT-test environment is missing or malformed.
///
/// Carries every problem found so a CI log shows them all at once
/// instead of failing one variable at a time.
class NatConfigException extends ErmesException {
  /// Creates the exception with the collected list of [problems].
  NatConfigException(this.problems) : super(_describe(problems));

  /// Human-readable descriptions of every configuration problem found.
  final List<String> problems;

  /// Renders all problems as a single indented, multi-line message.
  static String _describe(List<String> problems) =>
      'invalid NAT-test environment:\n'
      '${problems.map((p) => '  - $p').join('\n')}';
}
