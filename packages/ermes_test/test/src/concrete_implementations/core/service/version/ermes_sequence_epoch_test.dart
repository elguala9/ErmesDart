import 'dart:async';
import 'dart:typed_data';

import 'package:ermes_core/ermes_core.dart';
import 'package:ermes_core_init/ermes_core_init.dart';
import 'package:iermes/iermes.dart';
import 'package:test/test.dart';

import '../../../../helpers/test_helpers.dart';
import '../../../../helpers/wait_until.dart';

void main() => testErmesSequenceEpoch();

/// RFC section 5: a counterpart restart or one-sided close is detected by
/// the epoch of its version advert, without relying on encryption keys.
void testErmesSequenceEpoch() {
  _testEpochUnits();
  _testAdvertCodec();
  group('Sequence restart between two services', () {
    setUpAll(registerErmesStorageHandlers);
    late _Node a;
    late _Node b;
    var counter = 0;

    setUp(() async {
      counter++;
      a = _Node('epoch-b-$counter');
      b = _Node('epoch-a-$counter');
      await _connect(a, b);
    });
    tearDown(() {
      a.hangUp();
      b.hangUp();
    });

    Future<void> exchange(int count) async {
      for (var i = 0; i < count; i++) {
        await b.send(i);
        await a.send(100 + i);
      }
      await waitUntil(
          () => a.received.length == count && b.received.length == count);
    }

    /// The first data frame of [from] is lost; it must still be delivered.
    Future<void> expectLossRecovered(_Node from, _Node to) async {
      to.received.clear();
      from.link.drop = true;
      await from.send(201);
      from.link.drop = false;
      await from.send(202);
      await waitUntil(() => to.received.length == 2);
      expect(to.received, unorderedEquals([201, 202]));
    }

    test('restart then re-dial: a lost message is requested', () async {
      await exchange(20);
      a.hangUp();
      b
        ..hangUp()
        ..restart();
      await _connect(a, b);
      await expectLossRecovered(b, a);
      await expectLossRecovered(a, b);
    });

    test('restart under a live transport: a lost message is requested',
        () async {
      await exchange(20);
      b
        ..hangUp()
        ..restart();
      await b.start();
      a.link.target = b.repo;
      b.link.target = a.repo;
      a.link.open();
      b.link.open();
      await b.service.versionNegotiation!.ready;
      await expectLossRecovered(b, a);
      await expectLossRecovered(a, b);
    });

    test('the restarted peer does not request ids of before', () async {
      await exchange(20);
      final before = a.state.idHandler.getCurrent();
      a.hangUp();
      b
        ..hangUp()
        ..restart();
      await _connect(a, b);
      await a.send(1);
      await waitUntil(() => b.received.contains(1));
      // Only frames of the new transport may be missing (a lost advert).
      expect(await b.state.messageControl.idsToRequest(),
          everyElement(greaterThanOrEqualTo(before)));
      expect(a.state.idHandler.getCurrent(), greaterThan(before),
          reason: 'our outbound sequence is never reset');
    });

    test('a plain reconnect keeps gaps and recovers them', () async {
      await exchange(5);
      a.received.clear();
      b.link.drop = true;
      await b.send(77);
      a.hangUp();
      b.hangUp();
      final next = b.state.idHandler.getCurrent();
      await _connect(a, b);
      expect(b.state.idHandler.getCurrent(), greaterThanOrEqualTo(next));
      await waitUntil(() => a.received.contains(77));
      expect(a.received, [77]);
    });
  });
}

void _testEpochUnits() {
  ErmesSequenceEpoch epoch() =>
      ErmesSequenceEpochFactory.create(const ErmesSequenceEpochInput());

  group('ErmesSequenceEpoch', () {
    test('local epochs are unique', () {
      expect(epoch().local, isNot(epoch().local));
    });

    test('same, started and superseded', () {
      final e = epoch();
      expect(e.observe('x'), ErmesEpochChange.started);
      expect(e.observe('x'), ErmesEpochChange.same);
      expect(e.observe('y'), ErmesEpochChange.started);
      expect(e.observe('x'), ErmesEpochChange.superseded);
      expect(e.remote, 'y');
    });

    test('a known epoch wins over a changed public key', () {
      const v4 = ErmesConnectionContext.ipv4;
      final c = OrcConnectionContinuity();
      final held = c.stateFor('p', v4, 'k1')..epoch.observe('x');
      expect(identical(held, c.stateFor('p', v4, 'k2')), isTrue);
    });
  });
}

void _testAdvertCodec() {
  group('ServiceMessageVersion sequence fields', () {
    test('round trip', () {
      const msg = ServiceMessageVersion(
          id: 4, version: ProtocolVersion.current, epoch: 'e', firstId: 3);
      expect(ServiceMessage.fromJson(msg.toJson()), msg);
    });

    test('absent, partial or malformed pairs are ignored', () {
      const base = {'id': 1, 'reason': 'v', 'version': '3.0', 'ack': false};
      const plain =
          ServiceMessageVersion(id: 1, version: ProtocolVersion.current);
      expect(plain.toJson(), base, reason: 'nothing new on the wire');
      for (final extra in <Map<String, Object>>[
        {},
        {'epoch': 'e'},
        {'firstId': 1},
        {'epoch': 5, 'firstId': 1},
        {'epoch': 'e', 'firstId': -1},
      ]) {
        expect(ServiceMessage.fromJson({...base, ...extra}), plain);
      }
    });

    test('a restart on a live transport forgets the processed hashes', () {
      final state = OrcConnectionState('');
      final sync = ErmesSequenceSyncFactory.create(ErmesSequenceSyncInput(
          epoch: state.epoch, idHandler: state.idHandler));
      MessageType advert(String epoch) =>
          MessageType.service(ServiceMessageVersion(
              id: 0,
              version: ProtocolVersion.current,
              epoch: epoch,
              firstId: 0));
      final hashes = {'held'};
      expect(sync.admit(advert('x'), state.chunkGroups, hashes), isTrue);
      expect(hashes, {'held'}, reason: 'frames held for negotiation');
      state.idHandler.getNewId();
      expect(sync.admit(advert('y'), state.chunkGroups, hashes), isTrue);
      expect(hashes, isEmpty);
      expect(sync.firstId, 1);
      expect(sync.admit(advert('x'), state.chunkGroups, hashes), isFalse);
    });

    test('an advert without epoch leaves the inbound state alone', () {
      final state = OrcConnectionState('');
      final sync = ErmesSequenceSyncFactory.create(ErmesSequenceSyncInput(
          epoch: state.epoch,
          idHandler: state.idHandler,
          messageControl: state.messageControl));
      state.messageControl.idArrived(5);
      const legacy = MessageType.service(ServiceMessageVersion(
          id: 6, version: ProtocolVersion.current));
      expect(sync.admit(legacy, state.chunkGroups, {}), isTrue);
      expect(state.messageControl.numberOfMissingIds(), 5);
      expect(state.epoch.remote, isNull);
    });
  });
}

/// One peer process: [state] survives [hangUp], [restart] renews it.
class _Node {
  _Node(this.peerId);

  final String peerId;
  final List<int> received = [];
  OrcConnectionState state = OrcConnectionState('');
  late TestErmesRepository repo;
  late ErmesService service;
  late _Link link;

  void restart() => state = OrcConnectionState('');

  Future<void> start() async {
    repo = await TestErmesRepository.create(open: true, peerId: peerId);
    link = _Link();
    repo.onSend = link.carry;
    service = ErmesServiceFactory.createService(
      100, 1024, repo, state.idHandler,
      (data) => received.add(data.first), null, state.messageControl, 50,
      versionNegotiation: const ErmesVersionNegotiationOptions(
          resendInterval: Duration(milliseconds: 40)),
      chunkGroups: state.chunkGroups,
      sequenceEpoch: state.epoch,
    );
  }

  Future<void> send(int value) => service.send(Uint8List.fromList([value]));

  void hangUp() {
    link.up = false;
    service.close();
    repo.cleanUp();
  }
}

/// Retargetable one-way link; frames sent while down are lost.
class _Link {
  late TestErmesRepository target;
  bool up = false;
  bool drop = false;

  void open() => up = true;

  void carry(Uint8List frame) {
    if (up && !drop) {
      scheduleMicrotask(() => target.simulateDataReceived(frame));
    }
  }
}

Future<void> _connect(_Node a, _Node b) async {
  await a.start();
  await b.start();
  a.link.target = b.repo;
  b.link.target = a.repo;
  a.link.open();
  b.link.open();
  await a.service.versionNegotiation!.ready;
  await b.service.versionNegotiation!.ready;
}
