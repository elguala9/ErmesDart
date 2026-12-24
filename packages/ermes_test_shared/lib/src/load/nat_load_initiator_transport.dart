part of 'nat_load_initiator.dart';

/// Transport, acknowledgement and teardown helpers for [NatLoadInitiator].
extension NatLoadInitiatorTransport on NatLoadInitiator {
  /// Retransmits any un-acked sequence until all [total] are acknowledged or
  /// the budget elapses.
  Future<void> _drain(int total) async {
    final sw = Stopwatch()..start();
    while (_acked.length < total) {
      if (sw.elapsed > NatLoadProtocol.budget) {
        throw StateError('only ${_acked.length}/$total acked before budget');
      }
      for (var seq = 0; seq < total; seq++) {
        if (!_acked.contains(seq)) {
          _metrics.retransmits++;
          await _sendData(seq);
        }
      }
      await Future<void>.delayed(NatLoadProtocol.retransmitTimeout);
    }
  }

  /// Sends [env] and retransmits until [seq] is acked or the budget elapses.
  Future<void> _sendUntilAcked(int seq, MessageEnvelope env) async {
    final sw = Stopwatch()..start();
    while (!_acked.contains(seq)) {
      if (sw.elapsed > NatLoadProtocol.budget) {
        throw StateError('seq=$seq never acked within budget');
      }
      await _send(env);
      var waited = Duration.zero;
      while (!_acked.contains(seq) &&
          waited < NatLoadProtocol.retransmitTimeout) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        waited += const Duration(milliseconds: 100);
      }
      if (!_acked.contains(seq)) {
        _metrics.retransmits++;
      }
    }
  }

  /// Builds a small sequenced `testData` envelope for [seq]. The payload is
  /// deterministic and its checksum is carried in the `sz:<seq>:<checksum>`
  /// name so the receiver validates the CONTENT of every sequenced frame (not
  /// just its seq) via the same path the size sweep uses.
  MessageEnvelope _dataEnv(int seq) {
    final payload = NatPayload.build(8, seq);
    final sum = NatPayload.checksum(payload);
    return MessageEnvelope(
      type: DockerMsgType.testData,
      testName: 'sz:$seq:$sum',
      seq: seq,
      payload: payload,
    );
  }

  /// Records the send time for [seq] (once) and sends its data envelope.
  Future<void> _sendData(int seq) async {
    _sentAtMs.putIfAbsent(seq, () => _clock.elapsedMilliseconds);
    await _send(_dataEnv(seq));
  }

  /// Sends [env] to the peer; a send failure (degraded path) is logged only.
  Future<void> _send(MessageEnvelope env) async {
    try {
      await _orc.send(env.encode(), _peer);
    } on Object catch (e) {
      natLog('[$tag] send ${env.type.name} failed (path degraded?): $e');
    }
  }

  /// Installs the handler tracking `ready` and `ack` frames from the receiver.
  Future<void> _install() async {
    await _orc.onMessage((data, from) {
      try {
        final env = MessageEnvelope.decode(data);
        if (env.type == DockerMsgType.ready && !_ready.isCompleted) {
          _ready.complete();
        } else if (env.type == DockerMsgType.ack && env.seq != null) {
          _onAck(env.seq!);
        }
      } on Object catch (e) {
        natLog('[$tag] WARN: ignored undecodable frame (${data.length}B): $e');
      }
    });
  }

  /// Records an ack for [seq], counting duplicates and measuring its RTT.
  void _onAck(int seq) {
    if (_acked.contains(seq)) {
      _metrics.duplicates++;
      return;
    }
    _acked.add(seq);
    final sent = _sentAtMs[seq];
    if (sent != null) {
      _metrics.addRtt(_clock.elapsedMilliseconds - sent);
    }
  }

  /// Periodically probes the peer with `ready` until the handshake completes.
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

  /// Signals `endOfTests`, prints [metric], and tears the orchestrator down.
  Future<void> _finish(String metric) async {
    const endOfTests = MessageEnvelope(type: DockerMsgType.endOfTests);
    await _orc.send(endOfTests.encode(), _peer);
    natLog('[$tag] LOAD METRICS: $metric');
    await logOwnSignal(tag);
    await Future<void>.delayed(const Duration(seconds: 2));
    await _orc.destroy(force: true);
  }
}
