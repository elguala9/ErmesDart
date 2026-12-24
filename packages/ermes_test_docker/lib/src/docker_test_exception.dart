/// Failure raised by a Docker peer test body when an assertion does not hold.
///
/// Caught by [DockerTestRunner.run] and recorded as a failed [TestResult].
class DockerTestException implements Exception {
  /// Creates an exception carrying a human-readable [message].
  const DockerTestException(this.message);

  /// Description of the violated expectation.
  final String message;

  @override
  String toString() => 'DockerTestException: $message';
}
