part of 'nat_heartbeat_responder.dart';

/// Frame handling for [NatHeartbeatResponder]: handler install, acks and the
/// ready signal.
extension NatHeartbeatResponderFrames on NatHeartbeatResponder {
  /// Installs the message handler that acks `testData` and completes on
  /// `endOfTests`, rejecting frames from unexpected peers.
  Future<void> _installHandler() async {
    await _orc.onMessage((data, from) {
      if (from != _peer) {
        return; // stray traffic from another peer on the shared socket
      }
      try {
        final env = MessageEnvelope.decode(data);
        if (env.type == DockerMsgType.testData) {
          _onData(env);
        } else if (env.type == DockerMsgType.endOfTests) {
          natLog('[$tag] endOfTests received.');
          if (!_finished.isCompleted) {
            _finished.complete();
          }
        }
      } on Object catch (e) {
        natLog(
          '[$tag] WARN: ignored undecodable frame from peer '
          '(${data.length}B): $e',
        );
      }
    });
  }

  /// Records a received heartbeat and sends back its ack.
  void _onData(MessageEnvelope env) {
    if (env.seq == null) {
      return;
    }
    _received++;
    _lastDataMs = _clock.elapsedMilliseconds;
    final ack = MessageEnvelope(type: DockerMsgType.ack, seq: env.seq);
    unawaited(_orc.send(ack.encode(), _peer));
  }

  /// Milliseconds elapsed since the last received heartbeat.
  int _silenceMs() => _clock.elapsedMilliseconds - _lastDataMs;

  /// Sends `ready` until the first heartbeat arrives so a single lost `ready`
  /// cannot stall the initiator (mirrors the burst-mode responder).
  Timer _startReadySignal() {
    void sendReady() {
      if (_received > 0) {
        return;
      }
      const readyMsg = MessageEnvelope(type: DockerMsgType.ready);
      unawaited(_orc.send(readyMsg.encode(), _peer));
    }

    sendReady();
    return Timer.periodic(
      NatTestProtocol.readyResendInterval,
      (_) => sendReady(),
    );
  }
}
