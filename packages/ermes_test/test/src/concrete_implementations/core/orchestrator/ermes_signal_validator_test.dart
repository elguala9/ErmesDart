import 'package:ermes_cipher/ermes_cipher.dart';
import 'package:ermes_core/ermes_core.dart';
import 'package:ermes_core_init/ermes_core_init.dart';
import 'package:ermes_signaling/ermes_signaling.dart';
import 'package:iermes/iermes.dart';
import 'package:test/test.dart';

import '../../../helpers/in_memory_signaling.dart';
import '../../../helpers/test_key_pairs.dart';

int _now() => DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;

SignalErmes _signal({
  String id = 'peer',
  String key = '',
  int age = 0,
  int? expireIn,
  int period = 60,
  int port = 4000,
}) {
  final start = _now() - age;
  return SignalErmes(
    idSignaling: id,
    publicKey: key,
    ipv6: '',
    ipv6Port: '',
    ipv4: '127.0.0.1',
    ipv4Port: '$port',
    epochTimestampStartConversation: start,
    epochTimestampExpireConversation: expireIn == null
        ? start + 600
        : _now() + expireIn,
    secondsIntervalOpening: period,
  );
}

/// In-memory relay serving one signal per account.
class _OneSignalRelay implements IErmesSignalingServer {
  _OneSignalRelay(this.signal);

  ISignalErmes signal;

  @override
  Future<ISignalErmes> getSignal(
    IdAccountType from, {
    bool forceRefresh = false,
  }) async => signal;

  @override
  Future<void> setSignal(ISignalErmes signal, [IdAccountType? to]) async {}

  @override
  Future<IdAccountType> getIdAccount() async => 'me';

  @override
  Future<void> destroy() async {}

  @override
  void onSignal(
    void Function(ISignalErmes data) callback, [
    IdAccountType? from,
  ]) {}

  @override
  void onError(void Function(Object err) callback) {}

  @override
  void onClose(void Function() callback) {}

  @override
  Future<void> removeAllListeners() async {}

  @override
  Future<bool> isConnected() async => true;
}

void main() {
  setUpAll(registerErmesStorageHandlers);
  testErmesSignalValidator();
}

/// RFC ermes-protocol 6.1 / 6.2 / 8.6: one rule set for every peer signal
/// source (relay waiter, static signal, republish watcher).
void testErmesSignalValidator() {
  group('ErmesSignalValidator (RFC 6.1)', () {
    late IErmesSignalValidator v;
    setUp(
      () => v = ErmesSignalValidatorFactory.create(
        ErmesSignalValidatorInput(lastSeen: ErmesSignalLastSeenStore()),
      ),
    );

    bool usable(ISignalErmes s, {IdPeer? peer}) =>
        v.isUsable(s, ownIdSignaling: 'me', peer: peer);

    test('accepts a fresh signal of another publisher', () {
      expect(usable(_signal()), isTrue);
    });
    test('SignalErmes is expired when expiration equals now', () {
      expect(_signal(expireIn: 0).isExpired(), isTrue);
      expect(_signal(expireIn: 5).isExpired(), isFalse);
    });
    test('rejects expiration not later than now', () {
      expect(usable(_signal(expireIn: 0)), isFalse);
      expect(usable(_signal(expireIn: -1)), isFalse);
    });
    test('rejects a non-positive republish period', () {
      expect(usable(_signal(period: 0)), isFalse);
      expect(usable(_signal(period: -5)), isFalse);
    });
    test('rejects a signal older than twice its period', () {
      expect(usable(_signal(age: 121)), isFalse);
      expect(usable(_signal(age: 100)), isTrue);
    });
    test('rejects a start beyond the clock-skew tolerance', () {
      expect(usable(_signal(age: -60)), isFalse);
    });
    test('rejects our own signal', () {
      expect(usable(_signal(id: 'me')), isFalse);
    });
    test('rejects a regression for the same counterpart', () {
      v.accept('p', _signal());
      expect(usable(_signal(age: 30), peer: 'p'), isFalse);
      expect(usable(_signal(age: 30), peer: 'q'), isTrue);
    });
  });
  _testStatic();
  _testRepublished();
}

void _testStatic() {
  group('static peer signal validation (RFC 6.2)', () {
    test('an invalid static signal is rejected before dialing', () async {
      final a = await createInMemoryPeer(
        keyPair: testKeyPair(31),
        store: {},
        subscriptions: {},
      );
      final peer = testIdSignaling(32);
      for (final bad in [
        _signal(id: 'b', expireIn: 0),
        _signal(id: 'b', age: 300),
        _signal(id: 'b', period: 0),
      ]) {
        await expectLater(
          a.orc.openConnection(peer, staticPeerSignal: bad),
          throwsA(isA<CoreException>()),
        );
      }
      expect(await a.orc.getConnections(), isNot(contains(peer)));
      await a.orc.destroy(force: true);
    });
  });
}

void _testRepublished() {
  group('republished key validation (RFC 8.6)', () {
    test('an expired republished key is never trusted', () async {
      final ke = await ECDHKeyExchangeService.generateNewService();
      final old = await ECDHKeyExchangeService.generateNewService();
      final rotated = await ECDHKeyExchangeService.generateNewService();
      final applier = OrcSignalCipherApplier(ke)
        ..apply(
          'r',
          old.publicKey,
          ErmesConnectionContext.ipv4,
          idSignaling: 'peer',
        );
      final lastSeen = ErmesSignalLastSeenStore();
      final relay = _OneSignalRelay(
        _signal(key: rotated.publicKey, expireIn: 0),
      );
      expect(
        await rederiveOnRepublishedSignal(relay, applier, lastSeen, 'r'),
        isFalse,
        reason: 'expired',
      );
      relay.signal = _signal(key: rotated.publicKey, age: 300);
      expect(
        await rederiveOnRepublishedSignal(relay, applier, lastSeen, 'r'),
        isFalse,
        reason: 'stale',
      );
      relay.signal = _signal(key: rotated.publicKey);
      expect(
        await rederiveOnRepublishedSignal(relay, applier, lastSeen, 'r'),
        isTrue,
        reason: 'valid rotation',
      );
    });
  });
}
