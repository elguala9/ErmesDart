part of 'nat_reconnect_initiator.dart';

/// Scenario dispatch and teardown for [NatReconnectInitiator].
extension NatReconnectInitiatorScenario on NatReconnectInitiator {
  /// Dispatches to the [ReconnectBreaks] method for the active [scenario].
  Future<String> _runScenario() {
    final breaks = ReconnectBreaks(
      _orc,
      _peer,
      _pump,
      scenario: scenario,
      tag: tag,
    );
    switch (scenario) {
      case NatReconnectScenario.gracefulReconnect:
        return breaks.graceful();
      case NatReconnectScenario.flap:
        return breaks.flap();
      case NatReconnectScenario.flapStorm:
        return breaks.flapStorm();
      case NatReconnectScenario.longOutage:
        return breaks.longOutage();
      case NatReconnectScenario.peerRestart:
        return breaks.peerRestart(_ended);
    }
  }

  /// Signals end-of-tests, prints the metric line, and tears down the peer.
  Future<void> _finish(String metric) async {
    const endOfTests = MessageEnvelope(type: DockerMsgType.endOfTests);
    await _orc.send(endOfTests.encode(), _peer);
    natLog('[$tag] RECONNECT METRICS: $metric');
    await logOwnSignal(tag);
    await Future<void>.delayed(const Duration(seconds: 2));
    await _orc.destroy(force: true);
  }
}
