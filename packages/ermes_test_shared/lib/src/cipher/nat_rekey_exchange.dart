import 'dart:async';
import 'dart:typed_data';

import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/message_envelope.dart';
import '../bootstrap/nat_test_protocol.dart';
import '../config/nat_config.dart';
import '../config/nat_log.dart';
import 'nat_cipher_exchange_base.dart';

part 'nat_rekey_exchange_flows.dart';

/// `NAT_SCENARIO=rekey`: encrypted heartbeat with a mid-session symmetric-key
/// rotation. The initiator sends [NatTestProtocol.rekeyBeforeMessages] under
/// the original key, rotates (announcing the new key under the OLD key so the
/// peer can still read it, and only switching its encrypt cipher once the peer
/// acknowledges), then sends [NatTestProtocol.rekeyAfterMessages] under the new
/// key. No heartbeat is lost or undecryptable across the boundary.
class NatRekeyExchange extends NatCipherExchangeBase {
  /// Creates the rekey exchange for the given orchestrator, peer, role and tag.
  NatRekeyExchange(
    super.orc,
    super.peer, {
    required super.role,
    required super.tag,
  });

  /// Seq value reserved for the rekey control frame / its ACK.
  static const int rotationSeq = 999999;

  /// Seq values whose ACK has been received.
  final Set<int> _acked = <int>{};

  /// Seq values sent by the initiator.
  final Set<int> _sent = <int>{};

  /// Seq values received by the responder.
  final Set<int> _received = <int>{};

  /// Completes when the peer signals it is ready to exchange.
  final Completer<void> _ready = Completer<void>();

  /// Completes when the peer acknowledges the rotated key.
  final Completer<void> _rotationAck = Completer<void>();

  /// Completes when the end-of-tests marker is received.
  final Completer<void> _finished = Completer<void>();

  /// Number of heartbeats received at the moment the rekey was announced.
  int _receivedBeforeRotation = -1;

  /// Bootstraps, runs the handshake, then drives the initiator or responder
  /// flow depending on the role.
  Future<void> run() async {
    await bootstrap();
    await handshake.run();
    if (isInitiator) {
      await _runInitiator();
    } else {
      await _runResponder();
    }
  }

  @override
  void onExchange(MessageEnvelope env) {
    switch (env.type) {
      case DockerMsgType.ready:
        if (!_ready.isCompleted) {
          _ready.complete();
        }
      case DockerMsgType.ack:
        if (env.seq == rotationSeq) {
          if (!_rotationAck.isCompleted) {
            _rotationAck.complete();
          }
        } else if (env.seq != null) {
          _acked.add(env.seq!);
        }
      case DockerMsgType.testData:
        if (env.seq != null) {
          _received.add(env.seq!);
          unawaited(
            send(MessageEnvelope(type: DockerMsgType.ack, seq: env.seq)),
          );
        }
      case DockerMsgType.newKey:
        _receivedBeforeRotation = _received.length;
        session.registerRotatedDecrypt(env.testName ?? '');
        unawaited(
          send(
            const MessageEnvelope(type: DockerMsgType.ack, seq: rotationSeq),
          ),
        );
      case DockerMsgType.endOfTests:
        if (!_finished.isCompleted) {
          _finished.complete();
        }
      case DockerMsgType.keyExchange:
      case DockerMsgType.decryptReady:
      case DockerMsgType.disconnectNow:
      case DockerMsgType.rendezvousPing:
      case DockerMsgType.rendezvousPong:
      case DockerMsgType.requestMissing:
      case DockerMsgType.keepalive:
        break;
    }
  }
}

/// Convenience entry point used by the peer binaries.
Future<void> runRekeyScenario(
  IOrcErmes<BookData> orc,
  String peer, {
  required NatRole role,
  required String tag,
}) => NatRekeyExchange(orc, peer, role: role, tag: tag).run();
