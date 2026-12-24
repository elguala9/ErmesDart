import 'dart:io';

import 'package:ermes_test_shared/ermes_test_shared.dart';

import 'docker_constants.dart';
import 'docker_log.dart';
import 'docker_test_runner.dart';
import 'result_writer.dart';

/// Test body run against a freshly initialised OrcErmes for one peer.
typedef PeerBody =
    Future<void> Function(
      DockerTestRunner runner,
      IOrcErmes<BookData> orc,
      DockerErmesConfig config,
    );

/// Bootstraps a Docker peer, runs [body], tears down, writes the result file
/// and exits the process with 0 when every test passed, 1 otherwise.
///
/// Initialisation is recorded as the `init_orc` test, so a failed bring-up
/// still produces a result file.
Future<void> runPeerScenario({
  required String peer,
  required PeerBody body,
}) async {
  dockerLog(peer, 'Starting 3-peer test...');
  final config = DockerErmesConfig.fromEnv();
  final runner = DockerTestRunner(peer: peer);

  // Holder instead of a nullable local: the body runs only if bring-up
  // succeeded, which is the single element of this list.
  final ready = <IOrcErmes<BookData>>[];
  await runner.run('init_orc', () async {
    dockerLog(peer, 'Initializing OrcErmes via createDockerOrcErmes...');
    ready.add(await createDockerOrcErmes(config));
  });
  for (final orc in ready) {
    await body(runner, orc, config);
    await _destroy(peer, orc);
  }

  final result = runner.buildResult();
  await const ResultWriter(outputDir: dockerOutputDir).write(result);
  dockerLog(peer, 'Done. Passed: ${result.passedCount}/${result.tests.length}');
  exit(result.allPassed ? 0 : 1);
}

/// Tears the OrcErmes instance down, logging instead of failing the run so the
/// result file is still written.
Future<void> _destroy(String peer, IOrcErmes<BookData> orc) async {
  try {
    await orc.destroy(force: true);
  } on Object catch (e) {
    dockerLog(peer, 'destroy failed: $e');
  }
}
