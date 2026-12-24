import 'dart:async';
import 'dart:typed_data';

import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/message_envelope.dart';
import '../bootstrap/nat_test_protocol.dart';
import '../config/nat_config.dart';
import '../config/nat_log.dart';
import '../config/nat_verbose.dart';
import 'nat_cipher_exchange_base.dart';

part 'nat_encrypted_exchange_flows.dart';

/// `NAT_SCENARIO=encrypted`: ECDH handshake over the punched link, then an
/// encrypted burst of [NatTestProtocol.messageCount] messages. The initiator
/// asserts the on-wire bytes are ciphertext and that every message was
/// decrypted (each ACK matches the plaintext sequence).
class NatEncryptedExchange extends NatCipherExchangeBase {
  /// Creates the encrypted-scenario engine for the given peer and role.
  NatEncryptedExchange(
    super.orc,
    super.peer, {
    required super.role,
    required super.tag,
  });

  final Set<int> _acked = <int>{};
  final Set<int> _received = <int>{};
  final Completer<void> _ready = Completer<void>();
  final Completer<void> _done = Completer<void>();
  final Completer<void> _finished = Completer<void>();

  /// Runs the full scenario: bootstrap, cipher handshake, then the
  /// initiator or responder exchange depending on [role].
  Future<void> run() async {
    await bootstrap();
    await handshake.run();
    if (isInitiator) {
      await _runInitiator();
    } else {
      await _runResponder();
    }
  }

  /// Handles one decrypted exchange frame, tracking ready/ack/testData and
  /// end-of-tests signals and echoing acks for received data.
  @override
  void onExchange(MessageEnvelope env) {
    switch (env.type) {
      case DockerMsgType.ready:
        if (!_ready.isCompleted) {
          _ready.complete();
        }
      case DockerMsgType.ack:
        if (env.seq != null) {
          _acked.add(env.seq!);
          if (_acked.length >= NatTestProtocol.messageCount &&
              !_done.isCompleted) {
            _done.complete();
          }
        }
      case DockerMsgType.testData:
        if (env.seq != null) {
          _received.add(env.seq!);
          unawaited(
            send(MessageEnvelope(type: DockerMsgType.ack, seq: env.seq)),
          );
        }
      case DockerMsgType.endOfTests:
        if (!_finished.isCompleted) {
          _finished.complete();
        }
      case DockerMsgType.keyExchange:
      case DockerMsgType.decryptReady:
      case DockerMsgType.disconnectNow:
      case DockerMsgType.newKey:
      case DockerMsgType.rendezvousPing:
      case DockerMsgType.rendezvousPong:
      case DockerMsgType.requestMissing:
      case DockerMsgType.keepalive:
        break;
    }
  }
}

/// Convenience entry point used by the peer binaries.
Future<void> runEncryptedScenario(
  IOrcErmes<BookData> orc,
  String peer, {
  required NatRole role,
  required String tag,
}) => NatEncryptedExchange(orc, peer, role: role, tag: tag).run();
