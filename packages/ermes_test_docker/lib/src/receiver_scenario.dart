import 'dart:async';

import 'package:ermes_test_shared/ermes_test_shared.dart';

import 'docker_constants.dart';
import 'docker_log.dart';
import 'docker_test_exception.dart';
import 'docker_test_runner.dart';
import 'peer_connect.dart';

/// Receiver role (Bob, Charlie): connects to [links], ACKs every incoming
/// testData frame, and completes once END_OF_TESTS arrives.
Future<void> runReceiverScenario(
  DockerTestRunner runner,
  IOrcErmes<BookData> orc,
  String peer,
  List<PeerLink> links,
) async {
  for (final link in links) {
    await connectTo(orc, runner, link);
  }

  final endOfTests = Completer<void>();
  var messagesReceived = 0;

  await orc.onMessage((data, peerId) {
    try {
      final env = MessageEnvelope.decode(data);
      if (env.type == DockerMsgType.endOfTests) {
        dockerLog(peer, 'Received END_OF_TESTS');
        if (!endOfTests.isCompleted) {
          endOfTests.complete();
        }
        return;
      }
      if (env.type == DockerMsgType.testData) {
        messagesReceived++;
        final testName = env.testName ?? 'unknown';
        dockerLog(peer, 'Received testData "$testName" from $peerId');
        unawaited(
          orc.send(
            MessageEnvelope(
              type: DockerMsgType.ack,
              testName: testName,
            ).encode(),
            peerId,
          ),
        );
      }
    } on Exception catch (e) {
      dockerLog(peer, 'Error in message handler: $e');
    }
  });

  await runner.run('receive_from_alice', () async {
    await endOfTests.future.timeout(dockerEndOfTestsTimeout);
    if (messagesReceived < 1) {
      throw const DockerTestException('No messages received during test');
    }
  });

  dockerLog(peer, 'Test sequence completed');
}
