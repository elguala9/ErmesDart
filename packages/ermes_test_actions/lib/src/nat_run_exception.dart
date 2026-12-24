/// Failure of a `nat_run` phase. [message] is printed to stderr by the
/// launcher and [exitCode] becomes the process exit code.
class NatRunException implements Exception {
  const NatRunException(this.message, {this.exitCode = 1});

  final String message;
  final int exitCode;

  @override
  String toString() => message;
}
