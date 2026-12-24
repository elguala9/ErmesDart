part of 'nat_reconnect_breaks.dart';

/// Long-outage and peer-restart break sequences, plus the re-rendezvous and
/// resume helper shared by every sequence, for [ReconnectBreaks].
extension ReconnectBreaksOutage on ReconnectBreaks {
  /// Breaks the link long enough for the published signal to expire, then
  /// restores and republishes, reporting reconnect time and message loss.
  Future<String> longOutage() async {
    final outage = NatReconnectProtocol.longOutageDuration();
    natLog(
      '[$tag] long-outage: breaking the link for '
      '${outage.inSeconds}s (signal will expire).',
    );
    await _orc.closeConnection(_peer);
    // Hold our NAT mapping warm across the outage instead of sleeping idle:
    // closeConnection stops all traffic on the shared SHSP socket, so without a
    // periodic STUN keepalive the NAT evicts the mapping during the long
    // silence and the post-outage re-punch starts cold against a dead port.
    // A refresh every few seconds keeps the same external port live so the
    // peer's dial lands on a real mapping when both sides come back.
    await keepNatMappingWarm(outage);
    final ms = await _reRendezvousAndResume('long-outage');
    return 'long-outage outageMs=${outage.inMilliseconds} '
        'reconnectTimeMs=$ms '
        'messagesLost=${_pump.lostCount}/${_pump.sentCount}';
  }

  /// Heartbeats until the survivor signals [ended] (it owns completion for the
  /// peer-restart scenario, since this process is killed and relaunched).
  Future<String> peerRestart(Completer<void> ended) async {
    natLog(
      '[$tag] peer-restart: heartbeating; the survivor drives completion '
      '(this process may be killed and relaunched by its driver).',
    );
    final sw = Stopwatch()..start();
    final budget =
        NatTestProtocol.breakWaitBudget + NatTestProtocol.reconnectBudget;
    while (!ended.isCompleted) {
      if (sw.elapsed > budget) {
        throw StateError(
          'survivor never ended the exchange within ${budget.inSeconds}s',
        );
      }
      await _pump.sendOne();
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
    }
    return 'peer-restart localBeatsSent=${_pump.sentCount} '
        '(rejoinTimeMs measured by the survivor)';
  }

  /// Re-rendezvous and pump until [postReconnectHeartbeats] fresh acks arrive,
  /// returning the milliseconds spent re-establishing the connection.
  Future<int> _reRendezvousAndResume(String label) async {
    // long-outage keeps this side's peer offline past the whole outage, so
    // mirror the survivor's extended budget instead of the plain 5 min one —
    // otherwise the initiator abandons the re-dial long before the peer can
    // possibly return (the asymmetry that left peer-a timing out at 0:05:00).
    final budget = NatReconnectProtocol.reconnectBudgetFor(scenario);
    final sw = Stopwatch()..start();
    await rendezvous(
      _orc,
      _peer,
      tag: tag,
      budget: budget,
    ).timeout(budget + const Duration(seconds: 30));
    final ms = sw.elapsedMilliseconds;
    final baseline = _pump.ackedCount;
    await _pump.pumpUntil(
      () =>
          _pump.ackedCount >=
          baseline + NatReconnectProtocol.postReconnectHeartbeats,
      budget: NatTestProtocol.reconnectBudget,
      what: '$label resume',
    );
    return ms;
  }
}
