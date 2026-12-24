import 'package:ermes_core/ermes_core.dart';
import 'package:ermes_core_init/ermes_core_init.dart';
import 'package:ermes_signaling/ermes_signaling.dart';
import 'package:iermes/iermes.dart';
import 'package:singleton_manager/singleton_manager.dart';
import 'package:test/test.dart';

import '../../../helpers/in_memory_signaling.dart';
import '../../../helpers/test_key_pairs.dart';
import '../../../helpers/wait_until.dart';

String _id(int v) => testIdSignaling(v);

SignalErmes _staticSignal(String idSignaling, int port) {
  final ts = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
  return SignalErmes(
    idSignaling: idSignaling,
    ipv4: '127.0.0.1',
    ipv4Port: port.toString(),
    ipv6: '',
    ipv6Port: '',
    publicKey: '',
    epochTimestampStartConversation: ts,
    epochTimestampExpireConversation: ts + 600,
  );
}

const _fast = OrcSignalRepublishSettings(
  checkInterval: Duration(milliseconds: 150),
  minInterval: Duration.zero,
);

void main() {
  setUpAll(registerErmesStorageHandlers);
  testOrcSignalRepublishWiring();
  testOrchestratorSettingsInjection();
}

/// Opens a static (relay-free) connection between two in-memory peers, the
/// first one using [settings], and returns the shared relay store.
Future<(Map<String, List<int>>, OrcErmes, OrcErmes)> _connectedPair(
  int base,
  OrcSignalRepublishSettings settings,
) async {
  final store = <String, List<int>>{};
  final a = await createInMemoryPeer(
    keyPair: testKeyPair(base),
    store: store,
    subscriptions: {},
    republishSettings: settings,
  );
  final b = await createInMemoryPeer(
    keyPair: testKeyPair(base + 1),
    store: store,
    subscriptions: {},
    republishSettings: const OrcSignalRepublishSettings.disabled(),
  );
  await Future.wait([
    a.orc.openConnection(
      _id(base + 1),
      staticPeerSignal: _staticSignal('b', b.raw.port),
    ),
    b.orc.openConnection(
      _id(base),
      staticPeerSignal: _staticSignal('a', a.raw.port),
    ),
  ]);
  return (store, a.orc, b.orc);
}

/// Bounded window for negative assertions ("nothing is published"): long
/// enough for several republisher checks at [_fast] to have run.
const Duration _quietWindow = Duration(milliseconds: 600);

Future<void> _waitQuiet() => Future<void>.delayed(_quietWindow);

void testOrcSignalRepublishWiring() {
  group('OrcErmes signal republisher', () {
    test('defaults: enabled, 60 s check, 30 s flapping guard', () {
      const s = OrcSignalRepublishSettings();
      expect(s.enabled, isTrue);
      expect(s.checkInterval, const Duration(seconds: 60));
      expect(s.minInterval, const Duration(seconds: 30));
      expect(const OrcSignalRepublishSettings.disabled().enabled, isFalse);
    });

    test('started by openConnection: publishes once per mapping', () async {
      final (store, a, b) = await _connectedPair(41, _fast);
      expect(store, isEmpty);
      await waitUntil(
        () => store.isNotEmpty,
        description: 'first check publishes the mapping',
      );
      store.clear();
      await _waitQuiet();
      expect(store, isEmpty, reason: 'unchanged mapping is not republished');
      await a.destroy();
      await b.destroy();
    });

    test('rotation-style republish does not cause a second publish', () async {
      final (store, a, b) = await _connectedPair(43, _fast);
      await waitUntil(() => store.isNotEmpty);
      await a.publishSignal();
      store.clear();
      await _waitQuiet();
      expect(store, isEmpty);
      await a.destroy();
      await b.destroy();
    });

    test('stopped by destroy', () async {
      final (store, a, b) = await _connectedPair(45, _fast);
      await a.destroy();
      await b.destroy();
      store.clear();
      await _waitQuiet();
      expect(store, isEmpty);
    });

    test('disabled settings never publish', () async {
      final (store, a, b) = await _connectedPair(
        47,
        const OrcSignalRepublishSettings.disabled(),
      );
      await _waitQuiet();
      expect(store, isEmpty);
      await a.destroy();
      await b.destroy();
    });
  });
}

void testOrchestratorSettingsInjection() {
  group('registerOrchestratorSettings', () {
    test('registers republish settings and NAT detector', () {
      const key = 'orc-settings-ok';
      registerOrchestratorSettings(
        key: key,
        signalRepublish: _fast,
        symmetricNatMaxFailedAttempts: 10,
      );
      final r = RegistryManager.instance;
      expect(r.getInstance<OrcSignalRepublishSettings>(key: key), same(_fast));
      final d = r.getInstance<OrcSymmetricNatDetector>(key: key);
      expect(d.maxFailedAttempts, 10);
      expect(d.enabled, isTrue);
    });

    test('NAT detection is off by default', () {
      expect(defaultSymmetricNatMaxFailedAttempts, 0);
      expect(OrcSymmetricNatDetector().enabled, isFalse);
    });

    test('rejects a negative NAT threshold', () {
      expect(
        () => registerOrchestratorSettings(
          key: 'orc-settings-bad',
          signalRepublish: _fast,
          symmetricNatMaxFailedAttempts: -1,
        ),
        throwsA(isA<ErmesValidationException>()),
      );
    });
  });
}
