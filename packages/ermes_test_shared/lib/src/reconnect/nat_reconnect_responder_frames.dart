part of 'nat_reconnect_responder.dart';

/// Frame handling for [NatReconnectResponder]: install, acknowledgement and
/// the ready signal.
extension NatReconnectResponderFrames on NatReconnectResponder {
  /// Registers the message handler that acks data frames and completes on
  /// end-of-tests, rejecting frames from unexpected peers.
  Future<void> _install() async {
    await _orc.onMessage((data, from) {
      if (from != _peer) {
        return; // stray traffic from another peer on the shared socket
      }
      try {
        final env = MessageEnvelope.decode(data);
        if (env.type == DockerMsgType.testData) {
          _onData(env);
        } else if (env.type == DockerMsgType.endOfTests &&
            !_finished.isCompleted) {
          natLog('[$tag] endOfTests received.');
          _finished.complete();
        }
      } on Object catch (e) {
        natLog(
          '[$tag] WARN: ignored undecodable frame from peer '
          '(${data.length}B): $e',
        );
      }
    });
  }

  /// Counts a received heartbeat and acks its sequence number.
  void _onData(MessageEnvelope env) {
    if (env.seq == null) {
      return;
    }
    _received++;
    _lastDataMs = _clock.elapsedMilliseconds;
    final ack = MessageEnvelope(type: DockerMsgType.ack, seq: env.seq);
    unawaited(_orc.send(ack.encode(), _peer));
  }

  /// Milliseconds elapsed since the last data frame arrived.
  int _silenceMs() => _clock.elapsedMilliseconds - _lastDataMs;

  /// Periodically emits `ready` frames so the initiator can (re-)establish the
  /// exchange; failures during a teardown are swallowed.
  Timer _startReadySignal() {
    Future<void> sendReady() async {
      const readyMsg = MessageEnvelope(type: DockerMsgType.ready);
      try {
        await _orc.send(readyMsg.encode(), _peer);
      } on Object catch (_) {
        // Link is torn down between break and re-rendezvous: the ready is
        // best-effort and resumes once the connection is back. Swallowing the
        // error keeps the periodic timer from crashing the survivor process.
      }
    }

    unawaited(sendReady());
    return Timer.periodic(
      NatTestProtocol.readyResendInterval,
      (_) => unawaited(sendReady()),
    );
  }
}
