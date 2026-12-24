// CLI binary for Docker-based integration tests; stdout is the designated
// transport for logs to the test orchestrator.
import 'package:ermes_test_docker/ermes_test_docker.dart';

/// Charlie peer entry point: connects to Alice and Bob, ACKs incoming test
/// data, and completes once END_OF_TESTS arrives, then writes results.
Future<void> main() => runPeerScenario(
  peer: 'charlie',
  body: (runner, orc, config) => runReceiverScenario(runner, orc, 'charlie', [
    (name: 'Alice', pubkey: config.alicePubkey),
    (name: 'Bob', pubkey: config.bobPubkey),
  ]),
);
