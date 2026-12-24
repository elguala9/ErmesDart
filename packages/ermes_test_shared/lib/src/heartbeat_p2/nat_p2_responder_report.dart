part of 'nat_p2_responder.dart';

/// Missing-ID requests, ready signalling, verification and the metric line
/// for [NatP2Responder].
extension NatP2ResponderReport on NatP2Responder {
  /// Lists the sequence numbers still missing and asks the sender for exactly
  /// those — the explicit missing-ID request path `gap-detection` exercises.
  Timer _startMissingRequester() =>
      Timer.periodic(NatP2Protocol.requestInterval, (_) {
        final missing = <int>[];
        for (var seq = 0; seq < _total; seq++) {
          if (!_received.contains(seq)) {
            missing.add(seq);
          }
        }
        if (missing.isEmpty) {
          return;
        }
        for (final m in missing) {
          if (!_requested.contains(m)) {
            _requested.add(m);
          }
        }
        final env = MessageEnvelope(
          type: DockerMsgType.requestMissing,
          testName: missing.join(','),
        );
        natLog('[$tag] requesting missing IDs: $missing');
        unawaited(_orc.send(env.encode(), _peer));
      });

  /// Periodically emits `ready` frames so the initiator knows to start sending.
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

  /// Asserts the final received set is complete (or checksum matched),
  /// throwing when a gap remains.
  void _verify() {
    if (scenario == NatP2Scenario.fragmentedBreak) {
      if (!_checksumOk) {
        throw StateError('fragmented payload checksum never matched');
      }
      return;
    }
    for (var seq = 0; seq < _total; seq++) {
      if (!_received.contains(seq)) {
        throw StateError(
          'missing seq=$seq; received ${_received.length}'
          '/$_total: $_received',
        );
      }
    }
  }

  /// Builds the greppable metric line for the active scenario. `gaps` is
  /// derived from the received set (0 by construction once [_verify] has
  /// passed, but computed rather than asserted true).
  String _metric() {
    final gaps = _total - _received.length;
    switch (scenario) {
      case NatP2Scenario.losslessReconnect:
        return 'lossless-reconnect delivered=${_received.length} gaps=$gaps';
      case NatP2Scenario.fragmentedBreak:
        return 'fragmented-break checksumOk=$_checksumOk';
      case NatP2Scenario.gapDetection:
        return 'gap-detection requested=$_requested '
            'delivered=${_received.length} gaps=$gaps';
    }
  }
}
