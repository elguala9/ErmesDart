part of 'nat_encrypted_exchange.dart';

/// Initiator and responder flows, the encrypted burst and the sequence checks
/// for [NatEncryptedExchange].
extension NatEncryptedExchangeFlows on NatEncryptedExchange {
  /// Waits for the peer to be ready, sends the encrypted burst, verifies all
  /// acks arrived and that ciphertext was on the wire, then shuts down.
  Future<void> _runInitiator() async {
    final sw = Stopwatch()..start();
    natLog('[$tag] Cipher ready; waiting for peer ready...');
    await _ready.future.timeout(NatTestProtocol.readyTimeout);
    // `cipherEncrypts` is a LOCAL check that the registered cipher turns the
    // plaintext into non-matching ciphertext (the same transform orc.send
    // applies) — NOT an observation of the socket bytes, which the API does not
    // expose. The end-to-end decrypt proof is that every message is acked
    // below: the responder can only ack a testData it decoded, i.e. decrypted.
    final cipherEncrypts = await _sendBurst();
    if (!cipherEncrypts) {
      throw StateError('Cipher produced no ciphertext (local encrypt check)');
    }
    await _done.future.timeout(NatTestProtocol.ackTimeout);
    _verify(_acked, 'ACK');
    natLog(
      '[$tag] METRIC: encrypted handshakeMs=${sw.elapsedMilliseconds} '
      'messages=${_acked.length} cipherEncrypts=$cipherEncrypts',
    );
    await send(const MessageEnvelope(type: DockerMsgType.endOfTests));
    await shutdown();
  }

  /// Periodically advertises readiness, waits for the full sequence and
  /// end-of-tests, verifies every message arrived, then shuts down.
  Future<void> _runResponder() async {
    natLog(
      '[$tag] ${NatTestProtocol.cipherReadyMarker} encrypted exchange up.',
    );
    final pings = _startReadyPings();
    try {
      await _finished.future.timeout(NatTestProtocol.responderExchangeTimeout);
    } finally {
      pings.cancel();
    }
    _verify(_received, 'testData');
    natLog('[$tag] Encrypted sequence received and acknowledged.');
    await shutdown();
  }

  /// Sends the encrypted burst; returns true when the cipher demonstrably
  /// turns the plaintext envelope into ciphertext (the transform the wire
  /// carries).
  Future<bool> _sendBurst() async {
    var ciphertextOnWire = true;
    for (var seq = 0; seq < NatTestProtocol.messageCount; seq++) {
      final env = MessageEnvelope(
        type: DockerMsgType.testData,
        testName: 'enc_$seq',
        seq: seq,
        payload: Uint8List.fromList([seq, seq + 1, seq + 2, 0xCA, 0xFE]),
      );
      if (seq == 0) {
        ciphertextOnWire = session.producesCiphertextFor(env.encode());
      }
      await send(env);
      natLog(
        '[$tag] >> SENT (encrypted) ${env.describe()} '
        'to=${shortId(peer)}',
      );
    }
    return ciphertextOnWire;
  }

  /// Starts a timer that repeatedly sends `ready` frames until the first
  /// data frame is received, returning the timer so it can be cancelled.
  Timer _startReadyPings() {
    void ping() {
      if (_received.isNotEmpty) {
        return;
      }
      unawaited(send(const MessageEnvelope(type: DockerMsgType.ready)));
    }

    ping();
    return Timer.periodic(NatTestProtocol.readyResendInterval, (_) => ping());
  }

  /// Asserts [got] contains every sequence number 0..messageCount-1,
  /// throwing a [StateError] describing the first gap or count mismatch.
  void _verify(Set<int> got, String what) {
    for (var seq = 0; seq < NatTestProtocol.messageCount; seq++) {
      if (!got.contains(seq)) {
        throw StateError('Missing $what seq=$seq; got: $got');
      }
    }
    if (got.length != NatTestProtocol.messageCount) {
      throw StateError(
        'Expected ${NatTestProtocol.messageCount} $what, got ${got.length}',
      );
    }
  }
}
