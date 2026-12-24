part of 'nat_reconnect_initiator.dart';

/// Ready probing and frame handling for [NatReconnectInitiator].
extension NatReconnectInitiatorHandlers on NatReconnectInitiator {
  /// Sends a `ready` probe toward the peer until the survivor's own `ready`
  /// arrives. Its only purpose is to open this side's NAT mapping so the
  /// survivor's frames can cross; the survivor ignores `ready`-typed frames.
  Timer _startReadyProbe() {
    Future<void> sendProbe() async {
      const probe = MessageEnvelope(type: DockerMsgType.ready);
      try {
        await _orc.send(probe.encode(), _peer);
      } on Object catch (_) {
        // Best-effort: the link may still be settling right after the punch.
      }
    }

    unawaited(sendProbe());
    // Probe at the cipher-handshake cadence (500ms), not the slower ready
    // cadence: the encrypted/rekey scenarios that punch this aggressively are
    // the most reliable, so keep the mapping just as fresh here.
    return Timer.periodic(
      NatTestProtocol.handshakeFrameInterval,
      (_) => unawaited(sendProbe()),
    );
  }

  /// Registers the message handler that completes [ready] on the peer's ready,
  /// forwards acks to the pump, and completes [_ended] on end-of-tests.
  Future<void> _install(Completer<void> ready) async {
    await _orc.onMessage((data, from) {
      try {
        final env = MessageEnvelope.decode(data);
        if (env.type == DockerMsgType.ready && !ready.isCompleted) {
          ready.complete();
        } else if (env.type == DockerMsgType.ack && env.seq != null) {
          _pump.onAck(env.seq!);
        } else if (env.type == DockerMsgType.endOfTests &&
            !_ended.isCompleted) {
          _ended.complete();
        }
      } on Object catch (e) {
        natLog('[$tag] WARN: ignored undecodable frame (${data.length}B): $e');
      }
    });
  }
}
