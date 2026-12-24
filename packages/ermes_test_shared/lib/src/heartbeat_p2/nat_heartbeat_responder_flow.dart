part of 'nat_heartbeat_responder.dart';

/// Steady-state, network-change and reconnect flow for [NatHeartbeatResponder].
extension NatHeartbeatResponderFlow on NatHeartbeatResponder {
  /// Waits for a steady exchange, prints the marker, then waits for the
  /// network-change break (heartbeat silence).
  Future<void> _awaitSteadyThenBreak() async {
    final sw = Stopwatch()..start();
    while (_received < NatTestProtocol.preBreakHeartbeats) {
      if (sw.elapsed > NatTestProtocol.responderExchangeTimeout) {
        throw StateError('Steady exchange never reached before the break');
      }
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
    }
    _printMarker();
    _receivedBeforeBreak = _received;

    final waited = Stopwatch()..start();
    while (_silenceMs() < NatTestProtocol.linkSilenceThreshold.inMilliseconds) {
      if (waited.elapsed > NatTestProtocol.breakWaitBudget) {
        throw StateError(
          'No network-change break observed within '
          '${NatTestProtocol.breakWaitBudget.inSeconds}s',
        );
      }
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
    }
    natLog('[$tag] Link silent for ${_silenceMs()}ms — break detected.');
  }

  /// Prints the steady-exchange marker exactly once so the driver can act.
  void _printMarker() {
    if (_markerPrinted) {
      return;
    }
    _markerPrinted = true;
    natLog(
      '[$tag] ${NatTestProtocol.steadyExchangeMarker} steady after '
      '$_received heartbeats; ready for the network change.',
    );
  }

  /// Re-rendezvous after the break and waits until heartbeats resume.
  Future<void> _reconnect() async {
    natLog('[$tag] Re-rendezvous after network change...');
    final sw = Stopwatch()..start();
    await rendezvous(
      _orc,
      _peer,
      tag: tag,
    ).timeout(NatTestProtocol.reconnectBudget);
    natLog(
      '[$tag] Reconnected in ${sw.elapsed.inSeconds}s; awaiting heartbeats.',
    );

    final baseline = _received;
    while (_received <= baseline) {
      if (sw.elapsed > NatTestProtocol.reconnectBudget) {
        throw StateError(
          'No heartbeats after reconnect within '
          '${NatTestProtocol.reconnectBudget.inSeconds}s',
        );
      }
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
    }
    natLog('[$tag] Heartbeats resumed ($_received received total).');
  }

  /// Asserts that heartbeats were actually received after the reconnect.
  void _verify() {
    if (_received <= _receivedBeforeBreak) {
      throw StateError('No heartbeats received after the reconnect');
    }
  }
}
