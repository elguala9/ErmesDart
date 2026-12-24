import 'docker_log.dart';
import 'test_result.dart';

/// Signature of an asynchronous test body executed by [DockerTestRunner].
typedef TestFn = Future<void> Function();

/// Runs named test cases for a single peer, timing each and collecting the
/// pass/fail outcomes into a [SuiteResult].
class DockerTestRunner {
  /// Creates a runner that labels results and logs with the given [peer] name.
  DockerTestRunner({required this.peer});

  /// Identifier of the peer these tests run as (e.g. `alice`).
  final String peer;

  /// Accumulated results, one per [run] invocation.
  final List<TestResult> _results = [];

  /// Executes [fn] under the label [name], recording its duration and whether
  /// it passed, and logging the outcome to stdout.
  ///
  /// Every thrown object (exceptions, timeouts and errors such as TypeError)
  /// is recorded as a failed result, so the suite always produces a complete
  /// result file.
  Future<void> run(String name, TestFn fn) async {
    final sw = Stopwatch()..start();
    String? error;
    try {
      await fn();
    } on Object catch (e) {
      error = e.toString();
    }
    sw.stop();
    final durationMs = sw.elapsedMilliseconds;
    _results.add(
      TestResult(
        name: name,
        passed: error == null,
        durationMs: durationMs,
        error: error,
      ),
    );
    dockerLog(
      peer,
      error == null ? 'PASS: $name (${durationMs}ms)' : 'FAIL: $name -> $error',
    );
  }

  /// Builds the aggregated [SuiteResult] for all tests run so far.
  SuiteResult buildResult() => SuiteResult(
    peer: peer,
    tests: List.unmodifiable(_results),
    timestamp: DateTime.now().toUtc().toIso8601String(),
  );
}
