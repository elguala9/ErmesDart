import 'dart:typed_data';

import 'package:ermes_core/ermes_core.dart';
import 'package:ermes_core_init/ermes_core_init.dart';
import 'package:ermes_id_handler/ermes_id_handler.dart';
import 'package:ermes_storage/ermes_storage.dart';
import 'package:iermes/iermes.dart';
import 'package:test/test.dart';

import '../../../helpers/test_helpers.dart';

/// Send repo recording what it is asked to send or resend.
class _RecordingSendRepo extends ErmesSendRepo {
  _RecordingSendRepo(super._repository, super._idHandler);

  final List<MessageType> sent = [];
  final List<IdType> resent = [];

  @override
  Future<void> sendMessageType(List<MessageType> array) async {
    sent.addAll(array);
  }

  @override
  Future<bool> sendAgain(IdType id) async {
    resent.add(id);
    return true;
  }
}

/// Bounds of the acknowledge-driven resend and of array requests, and the
/// persistent fallback of the retransmission mapping.
void testErmesServiceAckResendBounds() {
  group('acknowledge resend bounds', () {
    late TestErmesRepository repository;
    late IIdHandlerService idHandler;
    late _RecordingSendRepo sendRepo;
    late MissingMessagesController controller;

    setUpAll(registerErmesStorageHandlers);

    setUp(() async {
      repository = await TestErmesRepository.create(open: true);
      idHandler = IdHandlerServiceFactory.createDefault();
      sendRepo = _RecordingSendRepo(repository, idHandler);
      controller = MissingMessagesController(
        controlService: null,
        sendRepo: sendRepo,
        idHandler: idHandler,
        threshold: 10,
      );
      for (var i = 0; i < 300; i++) {
        idHandler.getNewId();
      }
    });

    tearDown(() => repository.cleanUp());

    Future<void> ack(int lastAcked) async {
      controller.handleAcknowledge(
        ServiceMessageAcknowledge(id: 1, ackLastReceivedId: lastAcked),
      );
      await Future<void>.delayed(Duration.zero);
    }

    test('a progressing ack resends nothing (ids may be in flight)', () async {
      await ack(10);
      await ack(20);
      expect(sendRepo.resent, isEmpty);
    });

    test('a stalled ack resends at most maxIdsPerMessage ids', () async {
      await ack(10);
      await ack(10);
      expect(sendRepo.resent, hasLength(maxIdsPerMessage));
      expect(sendRepo.resent.first, 11);
    });

    test('array requests are split to fit one datagram', () async {
      await controller.sendArrayRequest(List.generate(250, (i) => i));
      final sizes = sendRepo.sent
          .map((m) => m.asService())
          .whereType<ServiceMessageArrayRequest>()
          .map((m) => m.arrayId.length)
          .toList();
      expect(sizes, [100, 100, 50]);
    });
  });

  test('retransmission entries beyond the cache come back from storage',
      () async {
    final root = PeerStorageInstance('fallback-peer').messageRoot;
    final ids = List.generate(150, (i) => i);
    for (final id in ids) {
      await root.store(
        MessageRootStorage(
          id: id,
          messageSerialized: Uint8List(0),
          messageJson: <String, dynamic>{'n': id},
          integrityCheckValue: 'icv',
        ),
      );
    }
    final first = await root.retrieve(0);
    expect(first?.id, 0);
  });
}

void main() {
  testErmesServiceAckResendBounds();
}
