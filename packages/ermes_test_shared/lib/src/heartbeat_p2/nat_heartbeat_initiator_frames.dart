part of 'nat_heartbeat_initiator.dart';

/// Frame handling for [NatHeartbeatInitiator]: handler install, silence
/// tracking and heartbeat sending.
extension NatHeartbeatInitiatorFrames on NatHeartbeatInitiator {
  /// Installs the message handler that tracks peer `ready` and `ack` frames,
  /// completing [ready] on the first `ready`.
  Future<void> _installHandler(Completer<void> ready) async {
    await _orc.onMessage((data, from) {
      try {
        final env = MessageEnvelope.decode(data);
        if (env.type == DockerMsgType.ready) {
          if (!ready.isCompleted) {
            natLog('[$tag] Peer signalled ready.');
            ready.complete();
          }
        } else if (env.type == DockerMsgType.ack && env.seq != null) {
          _acked.add(env.seq!);
          _lastAckMs = _clock.elapsedMilliseconds;
        }
      } on Object catch (e) {
        natLog('[$tag] WARN: ignored undecodable frame (${data.length}B): $e');
      }
    });
  }

  /// Milliseconds elapsed since the last acknowledged heartbeat.
  int _silenceMs() => _clock.elapsedMilliseconds - _lastAckMs;

  /// Sends one sequenced heartbeat; a send failure (link down) is logged only.
  Future<void> _sendHeartbeat() async {
    final seq = _nextSeq++;
    final env = MessageEnvelope(
      type: DockerMsgType.testData,
      testName: 'hb_$seq',
      seq: seq,
      payload: Uint8List.fromList([seq & 0xff]),
    );
    _sent.add(seq);
    try {
      await _orc.send(env.encode(), _peer);
    } on Object catch (e) {
      natLog('[$tag] heartbeat seq=$seq send failed (link down?): $e');
    }
  }
}
