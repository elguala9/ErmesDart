part of 'nat_reconnect_responder.dart';

/// Survivor reconnection flow for [NatReconnectResponder]: steady-state wait,
/// break detection, re-rendezvous and verification.
extension NatReconnectResponderFlow on NatReconnectResponder {
  /// Waits until enough pre-break heartbeats have arrived, or throws on
  /// timeout.
  Future<void> _awaitSteady() async {
    final sw = Stopwatch()..start();
    while (_received < NatReconnectProtocol.preBreakHeartbeats) {
      if (sw.elapsed > NatTestProtocol.responderExchangeTimeout) {
        throw StateError('Steady exchange never reached before the break');
      }
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
    }
  }

  /// Reconnects on every break until the initiator sends `endOfTests`. A
  /// sub-threshold flap never trips the silence wait, so the loop simply exits
  /// when `endOfTests` arrives without re-rendezvousing.
  Future<void> _survivorLoop() async {
    while (!_finished.isCompleted) {
      await _waitSilenceOrFinished();
      if (_finished.isCompleted) {
        break;
      }
      await _reconnectAndResume('survivor');
    }
  }

  /// Owns completion for `peer-restart`: measures the rejoin time, prints the
  /// metric, and releases the restarted peer with `endOfTests`.
  Future<void> _survivorRestart() async {
    final ms = await _reconnectAndResume('rejoin');
    // The survivor counts only what it RECEIVED; it cannot know how many the
    // restarted peer sent, so it claims no "messagesLost" figure it never
    // measured. Loss across the restart is asserted by the initiator side.
    natLog(
      '[$tag] RECONNECT METRICS: peer-restart rejoinTimeMs=$ms '
      'received=$_received',
    );
    const endOfTests = MessageEnvelope(type: DockerMsgType.endOfTests);
    await _orc.send(endOfTests.encode(), _peer);
    if (!_finished.isCompleted) {
      _finished.complete();
    }
  }

  /// Waits until the link falls silent past the threshold or the exchange
  /// finishes; for `peer-restart` a missing drop within budget is an error.
  Future<void> _waitSilenceOrFinished() async {
    final sw = Stopwatch()..start();
    final threshold = NatTestProtocol.linkSilenceThreshold.inMilliseconds;
    while (_silenceMs() < threshold && !_finished.isCompleted) {
      if (sw.elapsed > NatTestProtocol.breakWaitBudget) {
        if (scenario == NatReconnectScenario.peerRestart) {
          throw StateError('No peer drop observed before the wait budget');
        }
        return; // flap / steady: no break is a valid outcome here.
      }
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
    }
  }

  Future<int> _reconnectAndResume(String label) async {
    natLog('[$tag] $label: link silent ${_silenceMs()}ms — re-rendezvous.');
    // long-outage keeps the initiator offline for >10 min, so the survivor must
    // keep re-dialing past the whole outage instead of the plain 5 min budget.
    final budget = NatReconnectProtocol.reconnectBudgetFor(scenario);
    final sw = Stopwatch()..start();
    final readyPings = _startReadySignal();
    try {
      await rendezvous(
        _orc,
        _peer,
        tag: tag,
        budget: budget,
      ).timeout(budget + const Duration(seconds: 30));
      // One fresh beat after reconnect is enough evidence the exchange resumed:
      // the INITIATOR side already gates on the full postReconnectHeartbeats
      // acks. Requiring the full count HERE too deadlocks — the survivor
      // captures its baseline one beat behind the initiator (the beat in flight
      // during confirmation is counted pre-baseline), so it would wait for a
      // beat the initiator, already satisfied and gone, will never send.
      final baseline = _received;
      final resume = Stopwatch()..start();
      while (_received <= baseline) {
        if (resume.elapsed > NatTestProtocol.reconnectBudget) {
          throw StateError(
            'No heartbeats after reconnect within '
            '${NatTestProtocol.reconnectBudget.inSeconds}s',
          );
        }
        await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
      }
    } finally {
      readyPings.cancel();
    }
    natLog('[$tag] $label complete in ${sw.elapsedMilliseconds}ms.');
    return sw.elapsedMilliseconds;
  }

  /// Asserts heartbeats resumed after the steady exchange, throwing otherwise.
  void _verify() {
    if (_received <= _receivedBeforeBreak) {
      throw StateError('No heartbeats received after the steady exchange');
    }
  }
}
