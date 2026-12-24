part of 'nat_load_initiator.dart';

/// Scenario flows for [NatLoadInitiator]: the sustained sequenced stream,
/// the payload-size sweep and the idle-then-resume keepalive.
extension NatLoadInitiatorFlows on NatLoadInitiator {
  /// Sustained sequenced stream (throughput, lossy, latency-jitter): send at a
  /// fixed cadence for the window, then retransmit any un-acked seq until the
  /// set is complete. Loss must end at zero — retransmission compensates.
  Future<String> _sequenced() async {
    final isThroughput = scenario == NatLoadScenario.throughput;
    final rate = NatLoadProtocol.targetRate();
    final gap = isThroughput
        ? Duration(milliseconds: (1000 / rate).floor().clamp(1, 1000))
        : NatLoadProtocol.adverseInterval;
    final total = isThroughput
        ? rate * NatLoadProtocol.duration().inSeconds
        : NatLoadProtocol.adverseMessages();
    final monitor = _startDisconnectMonitor();
    final sw = Stopwatch()..start();
    try {
      for (var seq = 0; seq < total; seq++) {
        await _sendData(seq);
        await Future<void>.delayed(gap);
      }
      await _drain(total);
    } finally {
      monitor.cancel();
    }
    final achieved = total / (sw.elapsedMilliseconds / 1000.0);
    return _sequencedMetric(rate, total, achieved);
  }

  /// Samples the connection set once a second and counts each present->absent
  /// transition of the peer, so `latency-jitter` can report REAL spurious
  /// disconnects instead of a hardcoded zero. Diagnostic only: the delivery
  /// gate is still `_drain`.
  Timer _startDisconnectMonitor() {
    var wasConnected = true;
    var checking = false;
    return Timer.periodic(const Duration(seconds: 1), (_) {
      if (checking) {
        return;
      }
      checking = true;
      unawaited(() async {
        try {
          final now = (await _orc.getConnections()).contains(_peer);
          if (wasConnected && !now) {
            _falseDisconnects++;
          }
          wasConnected = now;
        } on Object {
          // Best-effort probe; a transient read failure is not a disconnect.
        } finally {
          checking = false;
        }
      }());
    });
  }

  /// Builds the greppable metric line for the active sequenced scenario. Every
  /// value is derived from measured state: `lost`/`gaps` from the acked set
  /// (0 by construction once `_drain` returns) and `falseDisconnects` from the
  /// connection monitor.
  String _sequencedMetric(int rate, int total, double achieved) {
    final p = _metrics;
    final gaps = total - _acked.length;
    switch (scenario) {
      case NatLoadScenario.throughput:
        return 'throughput targetRate=$rate achievedRate='
            '${achieved.toStringAsFixed(1)} p50Ms=${p.p50()} '
            'p99Ms=${p.p99()} lost=$gaps';
      case NatLoadScenario.latencyJitter:
        return 'latency-jitter falseDisconnects=$_falseDisconnects '
            'duplicates=${p.duplicates} p50Ms=${p.p50()} p99Ms=${p.p99()}';
      case NatLoadScenario.lossy:
        return 'lossy sent=$total delivered=${_acked.length} '
            'retransmitted=${p.retransmits} gaps=$gaps';
      default:
        return '${scenario.id} sent=$total delivered=${_acked.length} '
            'gaps=$gaps';
    }
  }

  /// Payload-size sweep (large-payload, mtu-edge): one checksummed payload per
  /// size, each acked before the next. The receiver verifies the checksum.
  Future<String> _sweep() async {
    final sizes = NatLoadProtocol.sizes();
    var maxLatency = 0;
    for (var i = 0; i < sizes.length; i++) {
      final payload = NatPayload.build(sizes[i], i + 1);
      final sum = NatPayload.checksum(payload);
      final env = MessageEnvelope(
        type: DockerMsgType.testData,
        testName: 'sz:$i:$sum',
        seq: i,
        payload: payload,
      );
      final before = _clock.elapsedMilliseconds;
      _sentAtMs[i] = before;
      await _sendUntilAcked(i, env);
      final latency = _clock.elapsedMilliseconds - before;
      maxLatency = latency > maxLatency ? latency : maxLatency;
      natLog('[$tag] size=${sizes[i]}B acked in ${latency}ms.');
    }
    return '${scenario.id} sizes=$sizes acked=${_acked.length}/'
        '${sizes.length} maxLatencyMs=$maxLatency';
  }

  /// Idle the link with keepalive-only traffic, then resume: the connection
  /// must still be present (mapping held, no re-rendezvous) and the first real
  /// message must be acked at normal RTT, not after a reconnect.
  Future<String> _keepalive() async {
    await _sendUntilAcked(0, _dataEnv(0));
    final idle = NatLoadProtocol.idle();
    natLog('[$tag] idling ${idle.inSeconds}s with keepalive only.');
    final sw = Stopwatch()..start();
    while (sw.elapsed < idle) {
      await _send(const MessageEnvelope(type: DockerMsgType.keepalive));
      await Future<void>.delayed(NatLoadProtocol.keepaliveInterval);
    }
    final held = (await _orc.getConnections()).contains(_peer);
    // The whole point of keepalive: the low-rate traffic must hold the NAT
    // mapping so the connection survives the idle WITHOUT a re-rendezvous. If
    // it dropped, the scenario failed even if a later message gets acked.
    if (!held) {
      throw StateError(
        'keepalive: connection dropped during the '
        '${idle.inSeconds}s idle — mapping went cold, re-rendezvous needed',
      );
    }
    final before = _clock.elapsedMilliseconds;
    _sentAtMs[1] = before;
    await _sendUntilAcked(1, _dataEnv(1));
    final latency = _clock.elapsedMilliseconds - before;
    return 'keepalive idleMs=${idle.inMilliseconds} '
        'resumedWithoutRerendezvous=$held firstMsgLatencyMs=$latency';
  }
}
