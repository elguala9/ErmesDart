part of 'nat_load_responder.dart';

/// Run lifecycle and frame handling for [NatLoadResponder]: handler install,
/// checksum verification, acknowledgements and the ready signal.
extension NatLoadResponderFrames on NatLoadResponder {
  Future<void> run() async {
    await _install();
    await rendezvous(_orc, _peer, tag: tag);
    final ready = _startReadySignal();
    natLog('[$tag] scenario=${scenario.id}; receiving + acking.');
    try {
      await _finished.future.timeout(NatLoadProtocol.budget);
    } finally {
      ready.cancel();
    }
    _verify();
    natLog(
      '[$tag] LOAD METRICS: ${scenario.id} received=${_received.length} '
      'keepalives=$_keepalives checksumFailures=$_checksumFailures',
    );
    await Future<void>.delayed(const Duration(seconds: 2));
    await _orc.destroy(force: true);
  }

  /// Installs the handler routing `testData`, `keepalive`, and `endOfTests`.
  Future<void> _install() async {
    await _orc.onMessage((data, from) {
      if (from != _peer) {
        return; // stray traffic from another peer on the shared socket
      }
      try {
        final env = MessageEnvelope.decode(data);
        switch (env.type) {
          case DockerMsgType.testData:
            _onData(env);
          case DockerMsgType.keepalive:
            _keepalives++;
          case DockerMsgType.endOfTests:
            if (!_finished.isCompleted) {
              _finished.complete();
            }
          default:
            break;
        }
      } on Object catch (e) {
        natLog(
          '[$tag] WARN: ignored undecodable frame from peer '
          '(${data.length}B): $e',
        );
      }
    });
  }

  /// Verifies the payload checksum, records the sequence, and acks it.
  void _onData(MessageEnvelope env) {
    if (env.seq == null) {
      return;
    }
    _verifyChecksum(env);
    _received.add(env.seq!);
    final ack = MessageEnvelope(type: DockerMsgType.ack, seq: env.seq);
    unawaited(_orc.send(ack.encode(), _peer));
  }

  /// Sized payloads carry `sz:<seq>:<checksum>` in [MessageEnvelope.testName];
  /// recompute over the reassembled bytes and count any mismatch.
  void _verifyChecksum(MessageEnvelope env) {
    final name = env.testName ?? '';
    if (!name.startsWith('sz:')) {
      return;
    }
    final expected = int.tryParse(name.split(':').last);
    final actual = NatPayload.checksum(env.payload ?? Uint8List(0));
    if (expected == null || expected != actual) {
      _checksumFailures++;
      natLog(
        '[$tag] checksum MISMATCH seq=${env.seq} '
        '($actual != $expected, ${env.payload?.length ?? 0}B).',
      );
    }
  }

  /// Sends `ready` immediately and periodically until the sender begins.
  Timer _startReadySignal() {
    Future<void> sendReady() async {
      const readyMsg = MessageEnvelope(type: DockerMsgType.ready);
      try {
        await _orc.send(readyMsg.encode(), _peer);
      } on Object catch (_) {}
    }

    unawaited(sendReady());
    return Timer.periodic(
      NatTestProtocol.readyResendInterval,
      (_) => unawaited(sendReady()),
    );
  }
}
