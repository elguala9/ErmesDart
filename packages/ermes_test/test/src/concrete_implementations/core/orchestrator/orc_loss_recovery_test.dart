import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ermes_core/ermes_core.dart';
import 'package:ermes_core_init/ermes_core_init.dart';
import 'package:ermes_signaling/ermes_signaling.dart';
import 'package:stun_shsp/stun_shsp.dart';
import 'package:test/test.dart';

import '../../../helpers/dual_stack_hosts.dart';
import '../../../helpers/in_memory_signaling.dart';
import '../../../helpers/test_helpers.dart';
import '../../../helpers/test_key_pairs.dart';

void main() {
  testOrcLossRecovery();
}

/// Loopback relay standing between two hosts like a NAT: A reaches B at
/// [toB] and B reaches A at [toA]. While [armed], the first large A-to-B
/// datagram is dropped once.
class _LossyRelay {
  _LossyRelay(this.toB, this.toA);

  final RawDatagramSocket toB;
  final RawDatagramSocket toA;
  int portA = 0;
  int portB = 0;
  bool armed = false;
  int dropped = 0;
  int largeAfterDrop = 0;
  int arrayRequests = 0;

  static Future<_LossyRelay> bind() async => _LossyRelay(
    await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0),
    await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0),
  );

  void start() {
    toB.listen((_) => _pump(toB, toA, portB, fromA: true));
    toA.listen((_) => _pump(toA, toB, portA, fromA: false));
  }

  void _pump(RawDatagramSocket inS, RawDatagramSocket outS, int port,
      {required bool fromA}) {
    final d = inS.receive();
    if (d == null) {
      return;
    }
    if (fromA && d.data.length >= 300) {
      if (armed) {
        armed = false;
        dropped++;
        return;
      }
      if (dropped > 0) {
        largeAfterDrop++;
      }
    }
    if (!fromA && latin1.decode(d.data).contains('arrayId')) {
      arrayRequests++;
    }
    outS.send(d.data, InternetAddress.loopbackIPv4, port);
  }

  void close() {
    toB.close();
    toA.close();
  }
}

Future<DualHost> _host(String id, Map<String, List<int>> store, int adv) async {
  final raw = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
  final socket = ShspSocket.fromRaw(raw);
  final book = ErmesBookService();
  final handler = DualSignalHandler(
    await createTestStunShspHandler(),
    socket,
    book,
    port4: adv,
    port6: null,
  );
  final orc = OrcErmes(
    signalingServer: ErmesSignalingServer(
      nostrSignaling: InMemoryNostrSignaling(id, store),
      keyPair: testKeyPairOf(id),
    ),
    signalingHandler: handler,
    socket: socket,
    bookService: book,
    enableEncryption: false,
  );
  final host = DualHost(id, orc, [raw]);
  await orc.onMessage((data, from) => host.received.add(data));
  return host;
}

/// RFC ermes-protocol sections 9.1, 9.2 and 9.4 on the OrcErmes path: a lost
/// datagram is detected as a gap, requested and finally delivered.
void testOrcLossRecovery() {
  group('OrcErmes loss recovery', () {
    setUpAll(registerErmesStorageHandlers);

    test('a dropped datagram is requested and delivered', () async {
      final relay = await _LossyRelay.bind();
      final store = <String, List<int>>{};
      final a = await _host(dualIdA, store, relay.toA.port);
      final b = await _host(dualIdB, store, relay.toB.port);
      relay
        ..portA = a.raws.first.port
        ..portB = b.raws.first.port
        ..start();
      addTearDown(() async {
        await a.close();
        await b.close();
        relay.close();
      });
      await dualConnect(a, b);

      Uint8List payload(int tag) => Uint8List(400)..fillRange(0, 400, tag);
      await a.orc.send(payload(1), dualIdB);
      await dualExpectDelivered(b, payload(1));
      relay.armed = true;
      await a.orc.send(payload(2), dualIdB);
      await a.orc.send(payload(3), dualIdB);

      await dualExpectDelivered(b, payload(3));
      await dualExpectDelivered(b, payload(2));
      expect(relay.dropped, 1);
      expect(relay.arrayRequests, greaterThan(0));
      expect(relay.largeAfterDrop, greaterThan(1));
    });
  });
}
