import 'dart:async';
import 'dart:typed_data';

import 'package:ermes_cipher/ermes_cipher.dart';
import 'package:ermes_core/ermes_core.dart';
import 'package:ermes_core_init/ermes_core_init.dart';
import 'package:ermes_id_handler/ermes_id_handler.dart';
import 'package:iermes/iermes.dart';
import 'package:test/test.dart';

import '../../../helpers/test_helpers.dart';

void main() {
  testErmesPeerRotationCount();
}

/// Polls [condition] until true or [timeout] elapses.
Future<void> _waitFor(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final end = DateTime.now().add(timeout);
  while (!condition() && DateTime.now().isBefore(end)) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

ErmesService _service(TestErmesRepository repo) =>
    ErmesServiceFactory.createService(
      100, 1024, repo, IdHandlerServiceFactory.createDefault(),
      null, null, null, null,
    );

/// RFC 8.3: N counts every envelope this peer sends under the current
/// outbound key (data, each fragment, service messages); received messages
/// are never counted.
void testErmesPeerRotationCount() {
  group('Key rotation counts sent envelopes only (RFC 8.3)', () {
    var counter = 0;
    late TestErmesRepository repoA;
    late TestErmesRepository repoB;
    late ErmesService serviceA;
    late ErmesService serviceB;

    setUpAll(registerErmesStorageHandlers);

    setUp(() async {
      counter++;
      repoA = await TestErmesRepository.create(
        open: true, peerId: 'rot-count-b-$counter',
      );
      repoB = await TestErmesRepository.create(
        open: true, peerId: 'rot-count-a-$counter',
      );
      repoA.onSend = (f) => scheduleMicrotask(
            () => repoB.simulateDataReceived(f),
          );
      repoB.onSend = (f) => scheduleMicrotask(
            () => repoA.simulateDataReceived(f),
          );
      serviceA = _service(repoA);
      serviceB = _service(repoB);
      ErmesPeerCipherHandler().set(repoB.cipherKey, ErmesPeerCipher());
    });

    tearDown(() {
      serviceA.close();
      serviceB.close();
      repoA.cleanUp();
      repoB.cleanUp();
      ErmesPeerCipherHandler()
        ..remove(repoA.cipherKey)
        ..remove(repoB.cipherKey);
    });

    test('N received messages do not rotate; N sent ones do', () async {
      final cipherB = ErmesPeerCipherHandler().get(repoB.cipherKey)!;
      final peerB = ErmesPeer.create(service: serviceB, remotePeerId: 'a');
      await peerB.initialize();
      var received = 0;
      peerB.addOnMessageListener((_) => received++);
      final n = ErmesProtocolParameters.current.sessionKeyRotationMessages;
      final payload = Uint8List.fromList([1, 2, 3]);

      for (var i = 0; i < n; i++) {
        await serviceA.send(payload);
      }
      await _waitFor(() => received >= n);
      expect(received, equals(n));
      expect(cipherB.hasEncryptCipher, isFalse);

      for (var i = 0; i < n - 1; i++) {
        await peerB.send(payload);
      }
      expect(cipherB.hasEncryptCipher, isFalse);

      await peerB.send(payload);
      await _waitFor(() => cipherB.hasEncryptCipher);
      expect(cipherB.hasEncryptCipher, isTrue);
      await peerB.dispose();
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('each fragment of a payload counts as one envelope', () async {
      final cipherB = ErmesPeerCipherHandler().get(repoB.cipherKey)!;
      final rotator =
          ErmesPeerKeyRotator(service: serviceB, intervalMessages: 3)
            ..start();
      repoB.onSend = null; // only the sender side matters here

      await serviceB.send(Uint8List(2500));
      await _waitFor(() => cipherB.hasEncryptCipher);

      expect(cipherB.hasEncryptCipher, isTrue);
      rotator.dispose();
    });

    test('a single small payload does not reach N = 3', () async {
      final cipherB = ErmesPeerCipherHandler().get(repoB.cipherKey)!;
      final rotator =
          ErmesPeerKeyRotator(service: serviceB, intervalMessages: 3)
            ..start();

      await serviceB.send(Uint8List.fromList([1]));
      await serviceB.send(Uint8List.fromList([2]));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(cipherB.hasEncryptCipher, isFalse);
      rotator.dispose();
    });

    test('dispose stops counting sent envelopes', () async {
      final cipherB = ErmesPeerCipherHandler().get(repoB.cipherKey)!;
      ErmesPeerKeyRotator(service: serviceB, intervalMessages: 1)
        ..start()
        ..dispose();

      await serviceB.send(Uint8List.fromList([1]));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(cipherB.hasEncryptCipher, isFalse);
    });
  });
}
