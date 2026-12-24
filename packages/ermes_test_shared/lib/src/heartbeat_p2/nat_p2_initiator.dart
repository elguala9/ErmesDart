import 'dart:async';

import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/message_envelope.dart';
import '../bootstrap/nat_payload.dart';
import '../bootstrap/nat_test_protocol.dart';
import '../config/nat_log.dart';
import '../config/nat_rendezvous.dart';
import '../config/nat_verbose.dart';
import 'nat_p2_protocol.dart';

part 'nat_p2_initiator_flows.dart';
part 'nat_p2_initiator_transport.dart';

/// Local peer (role A, the sender) for the P2 message-reliability scenarios.
///
/// Establishes the connection, runs the scenario's send flow — keeping data
/// flowing across an in-process break, or withholding then resending targeted
/// sequence numbers — then prints the greppable metric line and tears down.
class NatP2Initiator {
  /// Creates the initiator bound to [_orc] and the remote [_peer], driving the
  /// given [scenario] and prefixing logs with [tag].
  NatP2Initiator(
    this._orc,
    this._peer, {
    required this.scenario,
    required this.tag,
  });

  /// Orchestrator used to open connections and send/receive frames.
  final IOrcErmes<BookData> _orc;

  /// Identifier of the remote peer this initiator talks to.
  final String _peer;

  /// The reliability scenario being exercised.
  final NatP2Scenario scenario;

  /// Log prefix identifying this peer in the greppable output.
  final String tag;

  /// Sequence numbers the receiver has acknowledged.
  final Set<int> _acked = <int>{};

  /// Sequence numbers the receiver explicitly asked to be resent.
  final List<int> _requested = <int>[];

  /// Completes once the receiver signals it is ready to receive.
  final Completer<void> _ready = Completer<void>();

  /// Completes when the exchange is finished (ack or end-of-tests received).
  final Completer<void> _done = Completer<void>();

  /// Count of retransmitted frames, reported in the metric line.
  int _resends = 0;

  /// Runs the full initiator flow: install, rendezvous, ready handshake, the
  /// scenario send flow, then teardown.
  Future<void> run() async {
    await _install();
    natLog('[$tag] scenario=${scenario.id}; startup grace.');
    await Future<void>.delayed(NatTestProtocol.initiatorStartupGrace);
    await rendezvous(_orc, _peer, tag: tag);
    final probe = _startReadyProbe();
    try {
      await _ready.future.timeout(NatTestProtocol.readyTimeout);
    } finally {
      probe.cancel();
    }
    natLog('[$tag] peer ready; running ${scenario.id} send flow.');
    final metric = await _runScenario();
    await _finish(metric);
  }

  /// Dispatches to the send flow for the active [scenario].
  Future<String> _runScenario() {
    switch (scenario) {
      case NatP2Scenario.losslessReconnect:
        return _lossless();
      case NatP2Scenario.fragmentedBreak:
        return _fragmented();
      case NatP2Scenario.gapDetection:
        return _gapDetection();
    }
  }
}
