import 'dart:async';

import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/message_envelope.dart';
import '../bootstrap/nat_test_protocol.dart';
import '../config/nat_log.dart';
import '../config/nat_rendezvous.dart';
import 'nat_reconnect_protocol.dart';

part 'nat_reconnect_responder_frames.dart';
part 'nat_reconnect_responder_flow.dart';

/// Survivor (role B) for the P1 disconnection / reconnection scenarios.
///
/// ACKs every heartbeat, prints [NatTestProtocol.steadyExchangeMarker] once the
/// exchange is steady, then reacts to each break the LOCAL peer produces by
/// re-rendezvousing (the moved/restarted side gets a fresh signal, so this side
/// must re-dial too). For `peer-restart` it also owns completion: it measures
/// the rejoin time and releases the restarted peer with `endOfTests`.
class NatReconnectResponder {
  /// Creates the survivor bound to [_orc] and the remote [_peer], for the
  /// given [scenario], prefixing logs with [tag].
  NatReconnectResponder(
    this._orc,
    this._peer, {
    required this.scenario,
    required this.tag,
  });

  /// Orchestrator used to receive heartbeats and send acks/ready frames.
  final IOrcErmes<BookData> _orc;

  /// Identifier of the remote peer.
  final String _peer;

  /// The reconnection scenario being verified.
  final NatReconnectScenario scenario;

  /// Log prefix identifying this peer in the greppable output.
  final String tag;

  /// Completes when the exchange ends (end-of-tests or peer-restart done).
  final Completer<void> _finished = Completer<void>();

  /// Clock used to measure link silence.
  final Stopwatch _clock = Stopwatch();

  /// Total heartbeats received.
  int _received = 0;

  /// Heartbeat count captured when the steady exchange was reached.
  int _receivedBeforeBreak = 0;

  /// Timestamp (ms) of the last data frame, used for silence detection.
  int _lastDataMs = 0;

  /// Runs the full survivor flow: install, rendezvous, reach steady exchange,
  /// react to the break(s), verify resumption, then tear down.
  Future<void> run() async {
    await _install();
    await rendezvous(_orc, _peer, tag: tag);
    _clock.start();
    _lastDataMs = _clock.elapsedMilliseconds;
    final readyPings = _startReadySignal();
    natLog('[$tag] scenario=${scenario.id}; ACKing until the break.');
    await _awaitSteady();
    readyPings.cancel();
    _receivedBeforeBreak = _received;
    natLog(
      '[$tag] ${NatTestProtocol.steadyExchangeMarker} steady after '
      '$_received heartbeats.',
    );

    if (scenario == NatReconnectScenario.peerRestart) {
      await _survivorRestart();
    } else {
      await _survivorLoop();
    }
    _verify();
    await Future<void>.delayed(const Duration(seconds: 2));
    await _orc.destroy(force: true);
  }
}
