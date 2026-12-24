part of 'nat_p2_responder.dart';

/// Frame handling for [NatP2Responder]: dispatch, acknowledgement, fragment
/// checksum verification and completion.
extension NatP2ResponderReceive on NatP2Responder {
  /// Registers the message handler that dispatches data and end-of-tests
  /// frames, rejecting frames from unexpected peers.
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
          case DockerMsgType.endOfTests:
            _maybeFinish();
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

  /// Records a received data frame, acks it, and checks for completion. For
  /// `fragmented-break` the ack is withheld unless the reassembled payload
  /// matches its checksum, so a corrupt reassembly is NEVER acknowledged — the
  /// sender keeps resending until a byte-perfect payload arrives (or fails at
  /// its budget). This makes the sender's seq-0 ack a genuine integrity proof.
  void _onData(MessageEnvelope env) {
    if (env.seq == null) {
      return;
    }
    _lastDataMs = _clock.elapsedMilliseconds;
    if (scenario == NatP2Scenario.fragmentedBreak) {
      _onFragment(env);
      if (!_checksumOk) {
        natLog('[$tag] withholding ack: fragment checksum mismatch.');
        return;
      }
    } else {
      _received.add(env.seq!);
    }
    final ack = MessageEnvelope(type: DockerMsgType.ack, seq: env.seq);
    unawaited(_orc.send(ack.encode(), _peer));
    _maybeFinish();
  }

  /// Verifies a reassembled fragmented payload against its expected checksum.
  void _onFragment(MessageEnvelope env) {
    final payload = env.payload ?? Uint8List(0);
    final expected = int.tryParse((env.testName ?? '').split(':').last);
    final actual = NatPayload.checksum(payload);
    _checksumOk = expected != null && expected == actual;
    _received.add(0);
    natLog(
      '[$tag] fragment ${payload.length}B checksum '
      '${_checksumOk ? "OK" : "MISMATCH ($actual != $expected)"}.',
    );
  }

  /// Completes [_finished] once the scenario's success condition is met.
  void _maybeFinish() {
    final complete = scenario == NatP2Scenario.fragmentedBreak
        ? _checksumOk
        : _received.length >= _total;
    if (complete && !_finished.isCompleted) {
      _finished.complete();
    }
  }
}
