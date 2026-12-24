part of 'nat_p2_initiator.dart';

/// Frame sending, acknowledgement handling and teardown for [NatP2Initiator].
extension NatP2InitiatorTransport on NatP2Initiator {
  /// Sends a single sequenced data frame, tolerating failures while the link
  /// is down.
  Future<void> _sendData(int seq) async {
    final env = MessageEnvelope(
      type: DockerMsgType.testData,
      testName: 'p2_$seq',
      seq: seq,
      payload: NatPayload.build(8, seq),
    );
    try {
      await _orc.send(env.encode(), _peer);
    } on Object catch (e) {
      natLog('[$tag] send seq=$seq failed (link down?): $e');
    }
  }

  /// Registers the message handler that tracks ready/ack/request/end frames.
  Future<void> _install() async {
    await _orc.onMessage((data, from) {
      try {
        final env = MessageEnvelope.decode(data);
        switch (env.type) {
          case DockerMsgType.ready:
            if (!_ready.isCompleted) {
              _ready.complete();
            }
          case DockerMsgType.ack:
            if (env.seq != null) {
              _acked.add(env.seq!);
              if (!_done.isCompleted) {
                _done.complete();
              }
            }
          case DockerMsgType.requestMissing:
            _onRequestMissing(env.testName);
          case DockerMsgType.endOfTests:
            if (!_done.isCompleted) {
              _done.complete();
            }
          default:
            break;
        }
      } on Object catch (e) {
        natLog('[$tag] WARN: ignored undecodable frame (${data.length}B): $e');
      }
    });
  }

  /// Parses a comma-separated list of requested sequence numbers and resends
  /// each one, on EVERY request (the receiver only asks for still-missing
  /// IDs), so a lost resend is recovered by the next request instead of being
  /// ignored; [_requested] still tracks the distinct set for the metric line.
  void _onRequestMissing(String? list) {
    if (list == null || list.isEmpty) {
      return;
    }
    for (final part in list.split(',')) {
      final seq = int.tryParse(part.trim());
      if (seq == null) {
        continue;
      }
      if (!_requested.contains(seq)) {
        _requested.add(seq);
      }
      natLog('[$tag] resending requested seq=$seq.');
      unawaited(_sendData(seq));
    }
  }

  /// Periodically sends `ready` probes to open this side's NAT mapping until
  /// the peer's ready arrives.
  Timer _startReadyProbe() {
    Future<void> probe() async {
      const p = MessageEnvelope(type: DockerMsgType.ready);
      try {
        await _orc.send(p.encode(), _peer);
      } on Object catch (_) {}
    }

    unawaited(probe());
    return Timer.periodic(
      NatTestProtocol.handshakeFrameInterval,
      (_) => unawaited(probe()),
    );
  }

  /// Signals end-of-tests, prints the metric line, and tears down the peer.
  Future<void> _finish(String metric) async {
    const endOfTests = MessageEnvelope(type: DockerMsgType.endOfTests);
    await _orc.send(endOfTests.encode(), _peer);
    natLog('[$tag] P2 METRICS: $metric');
    await logOwnSignal(tag);
    await Future<void>.delayed(const Duration(seconds: 2));
    await _orc.destroy(force: true);
  }
}
