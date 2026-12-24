part of 'nat_heartbeat_initiator.dart';

/// Steady-state, network-change and reconnect flow for [NatHeartbeatInitiator].
extension NatHeartbeatInitiatorFlow on NatHeartbeatInitiator {
  /// Heartbeats until a steady, acknowledged exchange is established.
  Future<void> _confirmSteady() async {
    final sw = Stopwatch()..start();
    while (_acked.length < NatTestProtocol.preBreakHeartbeats) {
      if (sw.elapsed > NatTestProtocol.readyTimeout) {
        throw StateError('Steady exchange never established before timeout');
      }
      await _sendHeartbeat();
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
    }
    natLog('[$tag] Steady exchange confirmed (${_acked.length} acks).');
  }

  /// Keeps heartbeating until acks fall silent, signalling the network change.
  Future<void> _waitForBreak() async {
    natLog('[$tag] Steady; heartbeating until the network change...');
    final sw = Stopwatch()..start();
    while (_silenceMs() < NatTestProtocol.linkSilenceThreshold.inMilliseconds) {
      if (sw.elapsed > NatTestProtocol.breakWaitBudget) {
        throw StateError(
          'No network-change break observed within '
          '${NatTestProtocol.breakWaitBudget.inSeconds}s',
        );
      }
      await _sendHeartbeat();
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
    }
    _gapStartMs = _lastAckMs;
    natLog(
      '[$tag] Link silent for ${_silenceMs()}ms — break detected at '
      'seq=$_nextSeq.',
    );
  }

  /// Re-rendezvous after the break, confirms the exchange resumes, and returns
  /// the measured reconnect metrics.
  Future<ReconnectMetrics> _reconnect() async {
    natLog('[$tag] Re-rendezvous after network change...');
    final sw = Stopwatch()..start();
    await rendezvous(
      _orc,
      _peer,
      tag: tag,
    ).timeout(NatTestProtocol.reconnectBudget);
    natLog(
      '[$tag] Reconnected in ${sw.elapsed.inSeconds}s; confirming resume.',
    );

    final baseline = _acked.length;
    while (_acked.length < baseline + NatTestProtocol.postReconnectHeartbeats) {
      if (sw.elapsed > NatTestProtocol.reconnectBudget) {
        throw StateError(
          'Exchange did not resume within '
          '${NatTestProtocol.reconnectBudget.inSeconds}s after the change',
        );
      }
      await _sendHeartbeat();
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
    }

    final lost = _sent.where((s) => !_acked.contains(s)).length;
    final metrics = ReconnectMetrics(
      outage: Duration(milliseconds: _lastAckMs - _gapStartMs),
      messagesLost: lost,
      messagesSent: _sent.length,
    );
    natLog('[$tag] Exchange resumed. ${metrics.describe()}');
    return metrics;
  }

  /// Signals `endOfTests`, prints the metrics, and tears the orchestrator down.
  Future<void> _finish(ReconnectMetrics metrics) async {
    const endOfTests = MessageEnvelope(type: DockerMsgType.endOfTests);
    await _orc.send(endOfTests.encode(), _peer);
    natLog('[$tag] RECONNECT METRICS: ${metrics.describe()}');
    await logOwnSignal(tag);
    await Future<void>.delayed(const Duration(seconds: 2));
    await _orc.destroy(force: true);
  }
}
