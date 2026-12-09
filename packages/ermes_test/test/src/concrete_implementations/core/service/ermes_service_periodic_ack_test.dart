import 'dart:async';
import 'dart:typed_data';

import 'package:ermes_core/ermes_core.dart';
import 'package:ermes_core_init/ermes_core_init.dart';
import 'package:ermes_id_handler/ermes_id_handler.dart';
import 'package:ermes_message_control/ermes_message_control.dart';
import 'package:test/test.dart';

import '../../../helpers/test_helpers.dart';

int _counter = 0;

/// Two real [ErmesService]s with message control and a periodic check,
/// wired back to back over [TestErmesRepository].
class _AckPair {
  _AckPair(this.repoA, this.repoB, this.a, this.b);

  static Future<_AckPair> create(int intervalMs) async {
    _counter++;
    final repoA = await TestErmesRepository.create(
      open: true, peerId: 'ack-b-$_counter',
    );
    final repoB = await TestErmesRepository.create(
      open: true, peerId: 'ack-a-$_counter',
    );
    repoA.onSend =
        (f) => scheduleMicrotask(() => repoB.simulateDataReceived(f));
    repoB.onSend =
        (f) => scheduleMicrotask(() => repoA.simulateDataReceived(f));
    return _AckPair(
      repoA, repoB, _service(repoA, intervalMs), _service(repoB, intervalMs),
    );
  }

  static ErmesService _service(TestErmesRepository repo, int? intervalMs) =>
      ErmesServiceFactory.createService(
        100, 1024, repo, IdHandlerServiceFactory.createDefault(), null, null,
        ErmesMessageControlFactory.createBoth().$2, intervalMs,
      );

  final TestErmesRepository repoA;
  final TestErmesRepository repoB;
  final ErmesService a;
  final ErmesService b;

  Future<List<int>> heldByA() => a.ermesSendRepo.storageRoot.listOfIds();

  void dispose() {
    a.close();
    b.close();
    repoA.cleanUp();
    repoB.cleanUp();
  }
}

/// RFC 9.2 / 10.2: peers acknowledge periodically and on threshold, and the
/// sender evicts acknowledged ids from its retransmission mapping.
void testErmesServicePeriodicAck() {
  group('periodic acknowledge', () {
    setUpAll(registerErmesStorageHandlers);

    test('acknowledged ids leave the sender retransmission store', () async {
      final pair = await _AckPair.create(100);
      addTearDown(pair.dispose);
      for (var i = 0; i < 5; i++) {
        await pair.a.send(Uint8List.fromList([i]));
      }
      expect(await pair.heldByA(), isNotEmpty);
      var held = <int>[0];
      final end = DateTime.now().add(const Duration(seconds: 3));
      while (DateTime.now().isBefore(end)) {
        held = (await pair.heldByA()).where((id) => id < 5).toList();
        if (held.isEmpty) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(held, isEmpty);
    });
  });

  group('AcknowledgeScheduler', () {
    late int sent;
    late int current;
    late bool open;
    late AcknowledgeScheduler scheduler;

    setUp(() {
      sent = 0;
      current = 0;
      open = true;
      scheduler = AcknowledgeScheduler(
        sendAcknowledge: () {
          sent++;
          current++;
        },
        currentId: () => current,
        threshold: 3,
        isOpen: () => open,
      );
    });

    test('idle tick sends nothing', () {
      scheduler.tick();
      expect(sent, 0);
    });

    test('tick acknowledges after a send or a receive, then goes idle', () {
      current = 4;
      scheduler.tick();
      expect(sent, 1);
      scheduler.tick();
      expect(sent, 1);
      scheduler
        ..onDataReceived()
        ..tick();
      expect(sent, 2);
    });

    test('acknowledges every threshold received messages', () {
      for (var i = 0; i < 7; i++) {
        scheduler.onDataReceived();
      }
      expect(sent, 2);
      expect(scheduler.pendingReceived, 1);
    });

    test('sends nothing while the link is down', () {
      open = false;
      current = 2;
      scheduler.tick();
      expect(sent, 0);
    });

    test('stop cancels the periodic timer', () async {
      current = 1;
      scheduler
        ..start(10)
        ..stop();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(sent, 0);
    });
  });
}

void main() {
  testErmesServicePeriodicAck();
}
