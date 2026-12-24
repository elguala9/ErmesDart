part of 'nat_rekey_exchange.dart';

/// Initiator and responder flows, heartbeat sending, key rotation and the
/// boundary verification for [NatRekeyExchange].
extension NatRekeyExchangeFlows on NatRekeyExchange {
  /// Sends heartbeats under the old key, rotates the key, sends more
  /// heartbeats under the new key, then verifies none were lost at the
  /// boundary before ending the tests.
  Future<void> _runInitiator() async {
    await _ready.future.timeout(NatTestProtocol.readyTimeout);
    final beforeKey = await _sendHeartbeats(
      0,
      NatTestProtocol.rekeyBeforeMessages,
    );
    await _rotateKey();
    final afterKey = await _sendHeartbeats(
      NatTestProtocol.rekeyBeforeMessages,
      NatTestProtocol.rekeyAfterMessages,
    );
    final boundaryFailures = _sent.difference(_acked).length;
    natLog(
      '[$tag] METRIC: rekey beforeKey=$beforeKey afterKey=$afterKey '
      'boundaryFailures=$boundaryFailures',
    );
    if (boundaryFailures != 0) {
      throw StateError('Lost $boundaryFailures heartbeat(s) across the rekey');
    }
    await send(const MessageEnvelope(type: DockerMsgType.endOfTests));
    await shutdown();
  }

  /// Emits the ready marker, keeps pinging until data flows, waits for the
  /// end-of-tests marker, then verifies heartbeats crossed the rekey boundary.
  Future<void> _runResponder() async {
    natLog('[$tag] ${NatTestProtocol.cipherReadyMarker} rekey exchange up.');
    final pings = _startReadyPings();
    try {
      await _finished.future.timeout(NatTestProtocol.responderExchangeTimeout);
    } finally {
      pings.cancel();
    }
    _verifyAcrossBoundary();
    natLog('[$tag] Heartbeats received before and after the rekey.');
    await shutdown();
  }

  /// Sends [count] heartbeats from [start] and waits for every ACK.
  Future<int> _sendHeartbeats(int start, int count) async {
    final target = <int>{};
    for (var i = 0; i < count; i++) {
      final seq = start + i;
      target.add(seq);
      _sent.add(seq);
      await send(
        MessageEnvelope(
          type: DockerMsgType.testData,
          testName: 'hb_$seq',
          seq: seq,
          payload: Uint8List.fromList([seq & 0xff, 0xBE, 0xEF]),
        ),
      );
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
    }
    final sw = Stopwatch()..start();
    while (!_acked.containsAll(target)) {
      if (sw.elapsed > NatTestProtocol.ackTimeout) {
        break;
      }
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
    }
    return target.where(_acked.contains).length;
  }

  /// Announces the new key under the OLD key, waits for the peer to register
  /// it, then switches the encrypt cipher so later heartbeats use the new key.
  Future<void> _rotateKey() async {
    final newKeyHex = session.rotateEncryptKeyDeferred();
    natLog('[$tag] Announcing rotated key (under old key)...');
    final sw = Stopwatch()..start();
    while (!_rotationAck.isCompleted) {
      if (sw.elapsed > NatTestProtocol.ackTimeout) {
        throw StateError('Peer never acknowledged the rotated key');
      }
      await send(
        MessageEnvelope(
          type: DockerMsgType.newKey,
          testName: newKeyHex,
          seq: NatRekeyExchange.rotationSeq,
        ),
      );
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
    }
    session.commitRotatedEncryptKey();
    natLog('[$tag] Peer acknowledged; encrypt cipher switched to new key.');
  }

  /// Starts a timer that resends `ready` until the first heartbeat arrives.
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

  /// Asserts EVERY heartbeat crossed the rekey boundary: the full
  /// [rekeyBeforeMessages] + [rekeyAfterMessages] sequence must have arrived
  /// (each frame is decoded only after decryption, so receiving the
  /// post-rotation seqs proves they were decryptable), and at least one must
  /// have arrived before the rotation was announced.
  ///
  /// Note: [registerRotatedDecrypt] adds the new key WITHOUT dropping the old
  /// one (needed for in-flight frames), so this proves the peer can decrypt
  /// after the rotation, not that the sender switched keys — the sender side
  /// enforces the switch via [commitRotatedEncryptKey] and boundaryFailures.
  void _verifyAcrossBoundary() {
    if (_receivedBeforeRotation <= 0) {
      throw StateError('No heartbeats received before the rekey');
    }
    const before = NatTestProtocol.rekeyBeforeMessages;
    const after = NatTestProtocol.rekeyAfterMessages;
    for (var seq = 0; seq < before + after; seq++) {
      if (!_received.contains(seq)) {
        throw StateError(
          'rekey missing heartbeat seq=$seq; received: '
          '$_received',
        );
      }
    }
  }
}
