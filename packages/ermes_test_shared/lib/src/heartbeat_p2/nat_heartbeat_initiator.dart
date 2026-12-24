import 'dart:async';
import 'dart:typed_data';

import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/message_envelope.dart';
import '../bootstrap/nat_test_protocol.dart';
import '../config/nat_log.dart';
import '../config/nat_network_change.dart';
import '../config/nat_rendezvous.dart';
import '../config/nat_verbose.dart';

part 'nat_heartbeat_initiator_frames.dart';
part 'nat_heartbeat_initiator_flow.dart';

/// Initiator (role A) for the `network-change` scenario.
///
/// After the first rendezvous it sends a `testData` heartbeat every
/// [NatTestProtocol.heartbeatInterval] and expects an `ack` for each. When the
/// moving peer changes network the acks stop; this class detects the silence,
/// re-rendezvous, and verifies the exchange resumes within
/// [NatTestProtocol.reconnectBudget], reporting reconnect time and the number
/// of heartbeats lost during the outage.
class NatHeartbeatInitiator {
  /// Creates the initiator bound to [_orc], the remote [_peer] id, and a log
  /// [tag].
  NatHeartbeatInitiator(this._orc, this._peer, {required this.tag});

  /// Orchestrator used to send heartbeats and receive acks.
  final IOrcErmes<BookData> _orc;

  /// Id of the remote (moving) peer being exchanged with.
  final String _peer;

  /// Prefix used to label this role's log lines.
  final String tag;

  /// Sequence numbers that have been acknowledged by the peer.
  final Set<int> _acked = <int>{};

  /// Sequence numbers that have been sent to the peer.
  final Set<int> _sent = <int>{};

  /// Monotonic clock driving silence detection and metrics.
  final Stopwatch _clock = Stopwatch();

  /// Timestamp (ms) of the most recent ack received.
  int _lastAckMs = 0;

  /// Timestamp (ms) marking the last ack before the outage began.
  int _gapStartMs = 0;

  /// Next sequence number to assign to an outgoing heartbeat.
  int _nextSeq = 0;

  /// Runs the full initiator lifecycle and tears the orchestrator down.
  Future<void> run() async {
    final ready = Completer<void>();
    await _installHandler(ready);

    natLog(
      '[$tag] Startup grace '
      '${NatTestProtocol.initiatorStartupGrace.inSeconds}s...',
    );
    await Future<void>.delayed(NatTestProtocol.initiatorStartupGrace);
    await rendezvous(_orc, _peer, tag: tag);

    natLog('[$tag] Connected; waiting for peer ready...');
    await ready.future.timeout(NatTestProtocol.readyTimeout);

    _clock.start();
    _lastAckMs = _clock.elapsedMilliseconds;
    await _confirmSteady();
    await _waitForBreak();
    final metrics = await _reconnect();
    await _finish(metrics);
  }
}
