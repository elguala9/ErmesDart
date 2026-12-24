// CLI binary for Docker-based integration tests; stdout is the designated
// transport for logs to the test orchestrator.
import 'package:ermes_test_docker/ermes_test_docker.dart';

/// Bob peer entry point: connects to Alice and Charlie, ACKs incoming test
/// data, and completes once END_OF_TESTS arrives, then writes results.
Future<void> main() => runPeerScenario(
  peer: 'bob',
  body: (runner, orc, config) => runReceiverScenario(runner, orc, 'bob', [
    (name: 'Alice', pubkey: config.alicePubkey),
    (name: 'Charlie', pubkey: config.charliePubkey),
  ]),
);
