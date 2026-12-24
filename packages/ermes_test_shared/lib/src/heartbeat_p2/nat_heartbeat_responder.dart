import 'dart:async';

import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/message_envelope.dart';
import '../bootstrap/nat_test_protocol.dart';
import '../config/nat_log.dart';
import '../config/nat_rendezvous.dart';

part 'nat_heartbeat_responder_frames.dart';
part 'nat_heartbeat_responder_flow.dart';

/// Responder (role B, the moving peer) for the `network-change` scenario.
///
/// ACKs every `testData` heartbeat the initiator sends. Once steady it prints
/// [NatTestProtocol.steadyExchangeMarker] so the driver script knows it can
/// swap the network; after the swap kills the link it detects the silence,
/// re-rendezvous (republishing its signal from the new network), and resumes
/// ACKing until `endOfTests`, all within [NatTestProtocol.reconnectBudget].
class NatHeartbeatResponder {
  /// Creates the responder bound to [_orc], the remote [_peer] id, and a log
  /// [tag].
  NatHeartbeatResponder(this._orc, this._peer, {required this.tag});

  /// Orchestrator used to receive heartbeats and send acks.
  final IOrcErmes<BookData> _orc;

  /// Id of the remote initiator peer.
  final String _peer;

  /// Prefix used to label this role's log lines.
  final String tag;

  /// Completes when the initiator's `endOfTests` frame arrives.
  final Completer<void> _finished = Completer<void>();

  /// Monotonic clock driving silence detection.
  final Stopwatch _clock = Stopwatch();

  /// Total number of heartbeats received.
  int _received = 0;

  /// Heartbeats received up to the moment the break was detected.
  int _receivedBeforeBreak = 0;

  /// Timestamp (ms) of the most recent heartbeat received.
  int _lastDataMs = 0;

  /// Whether the steady-exchange marker has already been printed.
  bool _markerPrinted = false;

  /// Runs the full responder lifecycle and tears the orchestrator down.
  Future<void> run() async {
    await _installHandler();
    await rendezvous(_orc, _peer, tag: tag);

    _clock.start();
    _lastDataMs = _clock.elapsedMilliseconds;
    final readyPings = _startReadySignal();
    natLog('[$tag] Connected; ACKing heartbeats until the network change.');
    try {
      await _awaitSteadyThenBreak();
      readyPings.cancel();
      await _reconnect();
      await _finished.future.timeout(NatTestProtocol.reconnectBudget);
    } finally {
      readyPings.cancel();
    }
    _verify();
    natLog('[$tag] Exchange resumed and endOfTests received.');
    await Future<void>.delayed(const Duration(seconds: 2));
    await _orc.destroy(force: true);
  }
}
