part of 'nat_p2_initiator.dart';

/// Scenario send flows for [NatP2Initiator]: lossless reconnect, fragmented
/// break and gap detection, plus the resend and drain helpers they share.
extension NatP2InitiatorFlows on NatP2Initiator {
  /// Emits a contiguous sequence, breaking the link mid-stream WITHOUT pausing
  /// the sender, then drains retransmissions until every seq is acked.
  Future<String> _lossless() async {
    for (var seq = 0; seq < NatP2Protocol.losslessMessages; seq++) {
      if (seq == NatP2Protocol.losslessBreakAtSeq) {
        await _breakAndResume();
      }
      await _sendData(seq);
      await Future<void>.delayed(NatP2Protocol.sendInterval);
    }
    await _drainAcks(NatP2Protocol.losslessMessages);
    final gaps = NatP2Protocol.losslessMessages - _acked.length;
    return 'lossless-reconnect sent=${NatP2Protocol.losslessMessages} '
        'delivered=${_acked.length} retransmitted=$_resends gaps=$gaps';
  }

  /// Sends one large payload (chunked by the transport) while a break is
  /// produced mid-stream; resends the whole payload until the receiver acks it.
  Future<String> _fragmented() async {
    final bytes = NatP2Protocol.fragmentBytes();
    final payload = NatPayload.build(bytes, 0x2b);
    final sum = NatPayload.checksum(payload);
    unawaited(_breakAndResume());
    final env = MessageEnvelope(
      type: DockerMsgType.testData,
      testName: 'frag:$sum',
      seq: 0,
      payload: payload,
    );
    final sw = Stopwatch()..start();
    while (!_acked.contains(0)) {
      if (sw.elapsed > NatP2Protocol.receiveBudget) {
        throw StateError('fragmented payload never acked within budget');
      }
      // The break closes the connection mid-flight; sending while the link is
      // down throws "peer not connected". Tolerate it like the sibling flows
      // (_sendData) and keep resending — the payload lands after re-rendezvous.
      try {
        await _orc.send(env.encode(), _peer);
      } on Object catch (e) {
        natLog('[$tag] fragmented send failed (link down?): $e');
      }
      _resends++;
      await _done.future
          .timeout(const Duration(seconds: 20), onTimeout: () {})
          .catchError((_) {});
      if (_acked.contains(0)) {
        break;
      }
    }
    // The responder ACKs seq 0 ONLY after the reassembled payload matches its
    // checksum (see NatP2Responder._onData), so an ACK proves byte-for-byte
    // integrity — `checksumOk` is derived from that ACK, never assumed.
    final checksumOk = _acked.contains(0);
    return 'fragmented-break payloadBytes=$bytes '
        'chunkCheckpoints=$_resends checksumOk=$checksumOk';
  }

  /// Sends a stream withholding [NatP2Protocol.gapInducedSeqs], then resends
  /// exactly the sequence numbers the receiver requests back, waiting until the
  /// WHOLE set is acknowledged (not just the first ack) so the gap-fill is
  /// actually verified from this side too.
  Future<String> _gapDetection() async {
    for (var seq = 0; seq < NatP2Protocol.gapTotalMessages; seq++) {
      if (NatP2Protocol.gapInducedSeqs.contains(seq)) {
        natLog('[$tag] withholding seq=$seq (inducing a gap).');
        continue;
      }
      await _sendData(seq);
      await Future<void>.delayed(NatP2Protocol.sendInterval);
    }
    // Wait until every seq — including the withheld ones the receiver asks
    // for — has been acked, or fail at budget. We do NOT proactively resend
    // the gaps here: the RECEIVER must detect them and request exactly those
    // IDs (_onRequestMissing honours each request); `gaps` is then derived.
    await _awaitAllAcked(NatP2Protocol.gapTotalMessages);
    final gaps = NatP2Protocol.gapTotalMessages - _acked.length;
    return 'gap-detection induced=${NatP2Protocol.gapInducedSeqs} '
        'resent=$_requested delivered=${_acked.length} gaps=$gaps';
  }

  /// Waits until [total] distinct sequence numbers have been acknowledged, or
  /// throws when [NatP2Protocol.receiveBudget] elapses first. Unlike
  /// [_drainAcks] it never proactively resends — used by gap-detection, where
  /// the receiver drives the resend requests.
  Future<void> _awaitAllAcked(int total) async {
    final sw = Stopwatch()..start();
    while (_acked.length < total) {
      if (sw.elapsed > NatP2Protocol.receiveBudget) {
        final missing = <int>[
          for (var seq = 0; seq < total; seq++)
            if (!_acked.contains(seq)) seq,
        ];
        throw StateError(
          'only ${_acked.length}/$total acked before budget; '
          'missing: $missing',
        );
      }
      await Future<void>.delayed(NatP2Protocol.requestInterval);
    }
  }

  /// Closes the link, waits out the outage, then re-rendezvous to resume.
  Future<void> _breakAndResume() async {
    natLog(
      '[$tag] breaking the link for '
      '${NatP2Protocol.losslessOutage.inSeconds}s (sender keeps going).',
    );
    await _orc.closeConnection(_peer);
    await Future<void>.delayed(NatP2Protocol.losslessOutage);
    await rendezvous(_orc, _peer, tag: tag);
    natLog('[$tag] re-rendezvous complete; resuming.');
  }

  /// Resends any un-acked sequence numbers repeatedly until all [total]
  /// messages are acknowledged or the receive budget is exceeded.
  Future<void> _drainAcks(int total) async {
    final sw = Stopwatch()..start();
    while (_acked.length < total) {
      if (sw.elapsed > NatP2Protocol.receiveBudget) {
        throw StateError('only ${_acked.length}/$total acked before budget');
      }
      for (var seq = 0; seq < total; seq++) {
        if (!_acked.contains(seq)) {
          await _sendData(seq);
          _resends++;
        }
      }
      await Future<void>.delayed(NatP2Protocol.requestInterval);
    }
  }
}
