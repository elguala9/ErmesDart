// CLI binary for Docker-based integration tests; stdout is the designated
// transport for logs to the test orchestrator.
import 'dart:async';
import 'dart:typed_data';

import 'package:ermes_test_docker/ermes_test_docker.dart';

/// Alice peer entry point: connects to Bob and Charlie, sends test data to
/// both, waits for their ACKs, broadcasts END_OF_TESTS, and writes results.
Future<void> main() => runPeerScenario(peer: 'alice', body: _runAlice);

Future<void> _runAlice(
  DockerTestRunner runner,
  IOrcErmes<BookData> orc,
  DockerErmesConfig config,
) async {
  final bobPubkey = config.bobPubkey;
  final charliePubkey = config.charliePubkey;

  await connectTo(orc, runner, (name: 'Bob', pubkey: bobPubkey));
  await connectTo(orc, runner, (name: 'Charlie', pubkey: charliePubkey));

  final allAcks = await _listenForAcks(orc);
  await runner.run(
    'alice_to_bob',
    () => _sendTestData(orc, bobPubkey, 'alice_to_bob', [1, 2, 3]),
  );
  await runner.run(
    'alice_to_charlie',
    () => _sendTestData(orc, charliePubkey, 'alice_to_charlie', [4, 5, 6]),
  );
  // END_OF_TESTS is sent even if an ACK is missing, so Bob and Charlie do not
  // wait out their own timeout.
  await runner.run(
    'await_acks',
    () => allAcks.future.timeout(dockerAckTimeout),
  );
  await _sendEndOfTests(orc, [bobPubkey, charliePubkey]);
  await Future<void>.delayed(dockerSettleDelay);
}

/// Registers the ACK handler and returns a completer that completes once two
/// ACKs have arrived.
Future<Completer<void>> _listenForAcks(IOrcErmes<BookData> orc) async {
  final allAcks = Completer<void>();
  var ackCount = 0;
  await orc.onMessage((data, peerId) {
    try {
      final env = MessageEnvelope.decode(data);
      if (env.type == DockerMsgType.ack) {
        ackCount++;
        dockerLog('alice', 'Received ACK from $peerId ($ackCount/2)');
        if (ackCount >= 2 && !allAcks.isCompleted) {
          allAcks.complete();
        }
      }
    } on Exception catch (e) {
      dockerLog('alice', 'Error in message handler: $e');
    }
  });
  return allAcks;
}

Future<void> _sendTestData(
  IOrcErmes<BookData> orc,
  String to,
  String testName,
  List<int> payload,
) => orc.send(
  MessageEnvelope(
    type: DockerMsgType.testData,
    testName: testName,
    payload: Uint8List.fromList(payload),
  ).encode(),
  to,
);

Future<void> _sendEndOfTests(
  IOrcErmes<BookData> orc,
  List<String> recipients,
) async {
  dockerLog('alice', 'Sending END_OF_TESTS...');
  for (final to in recipients) {
    await orc.send(
      const MessageEnvelope(type: DockerMsgType.endOfTests).encode(),
      to,
    );
  }
}
