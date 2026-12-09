import 'package:ermes_core/ermes_core.dart';
import 'package:ermes_core_init/ermes_core_init.dart';
import 'package:ermes_id_handler/ermes_id_handler.dart';
import 'package:ermes_message_control/ermes_message_control.dart';
import 'package:iermes/iermes.dart';
import 'package:test/test.dart';

import '../../../helpers/test_helpers.dart';

/// Send repo that records the service messages it is asked to send.
class _RecordingSendRepo extends ErmesSendRepo {
  _RecordingSendRepo(super._repository, super._idHandler);

  final List<MessageType> sent = [];

  @override
  Future<void> sendMessageType(List<MessageType> array) async {
    sent.addAll(array);
  }
}

/// Minimal host of [ErmesServiceSenders] over real collaborators.
class _Sender with ErmesServiceSenders {
  _Sender(this.idHandler, this.ermesSendRepo);

  @override
  final IIdHandlerService idHandler;

  @override
  final ErmesSendRepo ermesSendRepo;

  @override
  IErmesMessageControlService? get ermesMessageControlService => null;
}

ServiceMessageAcknowledge _lastAck(_RecordingSendRepo repo) {
  final service = repo.sent.last.asService();
  if (service is! ServiceMessageAcknowledge) {
    throw StateError('last sent message is not an acknowledge');
  }
  return service;
}

/// RFC 9.2: `ackCurrentId` is the sender's highest sent id, not the next id.
void testErmesServiceAckHighestSent() {
  group('ackCurrentId is the highest sent id', () {
    late TestErmesRepository repository;
    late IIdHandlerService idHandler;
    late _RecordingSendRepo sendRepo;

    setUpAll(registerErmesStorageHandlers);

    setUp(() async {
      repository = await TestErmesRepository.create(open: true);
      idHandler = IdHandlerServiceFactory.createDefault();
      sendRepo = _RecordingSendRepo(repository, idHandler);
    });

    tearDown(() => repository.cleanUp());

    test('after ids 0..4 the ack carries 4 and no missing id', () async {
      for (var i = 0; i < 5; i++) {
        idHandler.getNewId();
      }
      _Sender(idHandler, sendRepo).sendAcknowledge();
      final ack = _lastAck(sendRepo);
      expect(ack.id, 5);
      expect(ack.ackCurrentId, 4);

      final (_, control) = ErmesMessageControlFactory.createBoth();
      for (var i = 0; i <= 5; i++) {
        control.idArrived(i);
      }
      MissingMessagesController(
        controlService: control,
        sendRepo: sendRepo,
        idHandler: IdHandlerServiceFactory.createDefault(),
        threshold: 0,
      ).handleAcknowledge(ack);
      expect(await control.idsToRequest(), isEmpty);
      expect(control.numberOfMissingIds(), 0);
    });

    test('before the first send ackCurrentId is omitted', () {
      _Sender(idHandler, sendRepo).sendAcknowledge();
      final ack = _lastAck(sendRepo);
      expect(ack.id, 0);
      expect(ack.ackCurrentId, isNull);
    });

    test('peer acknowledging our highest sent id triggers no resend', () {
      for (var i = 0; i < 5; i++) {
        idHandler.getNewId();
      }
      MissingMessagesController(
        controlService: null,
        sendRepo: sendRepo,
        idHandler: idHandler,
        threshold: 0,
      ).handleAcknowledge(
        const ServiceMessageAcknowledge(id: 9, ackLastReceivedId: 4),
      );
      expect(sendRepo.sent, isEmpty);
      expect(idHandler.getCurrent(), 5);
    });
  });
}

void main() {
  testErmesServiceAckHighestSent();
}
