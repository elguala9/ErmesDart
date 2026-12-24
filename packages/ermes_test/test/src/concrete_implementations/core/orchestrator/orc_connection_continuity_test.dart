// ignore_for_file: lines_longer_than_80_chars
import 'dart:async';
import 'dart:typed_data';

import 'package:ermes_core/ermes_core.dart';
import 'package:ermes_core_init/ermes_core_init.dart';
import 'package:iermes/iermes.dart';
import 'package:test/test.dart';

import '../../../helpers/json_object.dart';
import '../../../helpers/test_helpers.dart';
import '../../../helpers/wait_until.dart';

const _v4 = ErmesConnectionContext.ipv4;
const _v6 = ErmesConnectionContext.ipv6;
final String _peer = 'c' * 64;

void main() {
  testOrcConnectionContinuity();
}

/// RFC section 5: a reconnect continues the same Connection (id sequence,
/// gap tracking, partial refId groups); only an explicit close or a
/// counterpart restart starts a fresh one.
void testOrcConnectionContinuity() {
  group('OrcConnectionContinuity', () {
    OrcConnectionContinuity store() => OrcConnectionContinuityFactory.create(
        const OrcConnectionContinuityInput());

    test('a re-dial with the same key reuses the state', () {
      final c = store();
      expect(identical(c.stateFor(_peer, _v4, 'k'), c.stateFor(_peer, _v4, 'k')), isTrue);
    });

    test('families keep separate states', () {
      final c = store();
      expect(identical(c.stateFor(_peer, _v4, 'k'), c.stateFor(_peer, _v6, 'k')), isFalse);
    });

    test('a new counterpart key (restart) starts a fresh state', () {
      final c = store();
      final first = c.stateFor(_peer, _v4, 'k1');
      expect(identical(first, c.stateFor(_peer, _v4, 'k2')), isFalse);
    });

    test('without encryption keys the state is kept', () {
      final c = store();
      expect(identical(c.stateFor(_peer, _v4, ''), c.stateFor(_peer, _v4, '')), isTrue);
    });

    test('forget drops one family or every family', () {
      final c = store();
      final s4 = c.stateFor(_peer, _v4, 'k');
      final s6 = c.stateFor(_peer, _v6, 'k');
      c.forget(_peer, _v4);
      expect(identical(s4, c.stateFor(_peer, _v4, 'k')), isFalse);
      expect(identical(s6, c.stateFor(_peer, _v6, 'k')), isTrue);
      c.forget(_peer);
      expect(identical(s6, c.stateFor(_peer, _v6, 'k')), isFalse);
    });
  });

  _testReconnectMidTransfer();
}

void _testReconnectMidTransfer() {
  group('Reconnect mid-transfer', () {
    setUpAll(registerErmesStorageHandlers);
    var counter = 0;

    Future<(ErmesService, TestErmesRepository)> incarnation(
      OrcConnectionState state,
      String peerId,
      List<TypeOfDataExternal> arrived,
    ) async {
      final repo = await TestErmesRepository.create(peerId: peerId);
      final service = ErmesServiceFactory.createService(100, 1024, repo,
          state.idHandler, arrived.add, null, state.messageControl, null,
          chunkGroups: state.chunkGroups);
      return (service, repo);
    }

    test('reassembly completes and the id sequence continues', () async {
      final peerId = 'reconnect-peer-${++counter}';
      final continuity = OrcConnectionContinuity();
      final arrived = <TypeOfDataExternal>[];
      final state = continuity.stateFor(peerId, _v4, 'k');
      final (s1, r1) = await incarnation(state, peerId, arrived);
      var lastId = -1;
      s1.ermesSendRepo.addOnMessageSentListener((m) => lastId = m.id);
      await s1.send(Uint8List.fromList([9]));
      _receive(r1, _chunk(0, 0));
      _receive(r1, _chunk(1, 1));
      await _settle();
      s1.close();
      r1.cleanUp();

      final again = continuity.stateFor(peerId, _v4, 'k');
      expect(identical(again, state), isTrue);
      final (s2, r2) = await incarnation(again, peerId, arrived);
      addTearDown(() {
        s2.close();
        r2.cleanUp();
      });
      expect(s2.ermesReadRepo.hasPendingGroup('grp'), isTrue);
      _receive(r2, _chunk(2, 2));
      await waitUntil(
        () => arrived.isNotEmpty,
        description: 'the gap-filled group is reassembled',
      );
      expect(arrived, hasLength(1));
      expect(arrived.single, equals(Uint8List.fromList([0, 1, 2])));
      expect(await again.messageControl.idsToRequest(), isEmpty);

      var nextId = -1;
      s2.ermesSendRepo.addOnMessageSentListener((m) => nextId = m.id);
      await s2.send(Uint8List.fromList([8]));
      expect(nextId, greaterThan(lastId));
    });
  });
}

/// Bounded wait for in-flight frames when there is no observable condition
/// to poll (the assertion that follows is a negative or count-only check).
const Duration _settleWindow = Duration(milliseconds: 50);

Future<void> _settle() => Future<void>.delayed(_settleWindow);

MessageType _chunk(int id, int index) => MessageType.chunk(ChunkMessage(
    data: Uint8List.fromList([index]), index: index, roof: 3, id: id, refId: 'grp'));

void _receive(TestErmesRepository repo, MessageType message) {
  final internal = InternalMessage(message: message, type: message.getType());
  final serialized = objectToUint8Array(internal);
  final root = MessageRoot(
    messageSerialized: Uint8List(0),
    messageJson: decodeJsonObject(serialized),
    integrityCheckValue: calculateHashSync(serialized),
  );
  repo.simulateDataReceived(objectToUint8Array(root));
}
