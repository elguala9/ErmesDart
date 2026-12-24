part of 'nat_reconnect_breaks.dart';

/// Graceful teardown, flap and flap-storm break sequences for
/// [ReconnectBreaks].
extension ReconnectBreaksFlaps on ReconnectBreaks {
  /// Cleanly tears the link down, re-rendezvous, and reports reconnect time
  /// and message loss.
  Future<String> graceful() async {
    const bye = MessageEnvelope(type: DockerMsgType.disconnectNow);
    await _orc.send(bye.encode(), _peer);
    natLog('[$tag] sent disconnectNow; tearing the connection down.');
    await _orc.closeConnection(_peer);
    await Future<void>.delayed(const Duration(seconds: 2));
    final ms = await _reRendezvousAndResume('graceful');
    return 'graceful-reconnect reconnectTimeMs=$ms '
        'messagesLost=${_pump.lostCount}/${_pump.sentCount}';
  }

  /// Pauses the data path below the silence threshold, then proves the
  /// connection survived without tearing down or re-rendezvousing.
  Future<String> flap() async {
    final before = _pump.ackedCount;
    natLog(
      '[$tag] flap: pausing data path for '
      '${NatReconnectProtocol.flapPause.inSeconds}s (no teardown).',
    );
    await Future<void>.delayed(NatReconnectProtocol.flapPause);
    final observe = Stopwatch()..start();
    while (observe.elapsed < NatReconnectProtocol.flapObserveAfter) {
      await _pump.sendOne();
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
    }
    if (!(await _orc.getConnections()).contains(_peer)) {
      throw StateError('flap tore the connection down (silence over-reacted)');
    }
    if (_pump.ackedCount <= before) {
      throw StateError('flap: exchange did not catch up after the pause');
    }
    final missed =
        NatReconnectProtocol.flapPause.inMilliseconds ~/
        NatTestProtocol.heartbeatInterval.inMilliseconds;
    return 'flap missedBeats=$missed reconnectTriggered=false';
  }

  /// Repeats break/restore cycles, verifying each reconnect succeeds and no
  /// connections leak, reporting the worst reconnect time.
  Future<String> flapStorm() async {
    final cycles = NatReconnectProtocol.flapCycles();
    var maxMs = 0;
    var ok = 0;
    for (var i = 0; i < cycles; i++) {
      final ms = await _oneFlapCycle(i);
      if (ms > maxMs) {
        maxMs = ms;
      }
      ok++;
    }
    final leaked = (await _orc.getConnections()).length - 1;
    return 'flap-storm cycles=$cycles reconnectsOk=$ok '
        'maxReconnectMs=$maxMs leakedConnections=${leaked < 0 ? 0 : leaked}';
  }

  /// Runs one flap-storm cycle [i]: break, wait, re-rendezvous, and assert no
  /// connection leak; returns the reconnect time in milliseconds.
  Future<int> _oneFlapCycle(int i) async {
    natLog('[$tag] flap-storm cycle ${i + 1}: breaking the link.');
    await _orc.closeConnection(_peer);
    await Future<void>.delayed(NatReconnectProtocol.flapStormOutage);
    final ms = await _reRendezvousAndResume('cycle ${i + 1}');
    final conns = await _orc.getConnections();
    if (conns.where((c) => c == _peer).length != 1) {
      throw StateError(
        'flap-storm leaked connections after cycle ${i + 1}: $conns',
      );
    }
    return ms;
  }
}
