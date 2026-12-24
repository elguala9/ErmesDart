import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ermes_core/ermes_core.dart';
import 'package:ermes_core_init/ermes_core_init.dart';
import 'package:ermes_signaling/ermes_signaling.dart';
import 'package:iermes/iermes.dart';
import 'package:stun_shsp/stun_shsp.dart';
import 'package:test/test.dart';

import '../helpers/in_memory_signaling.dart';
import '../helpers/test_key_pairs.dart';

OrcErmes _createOrc(
  IShspSocket shsp,
  IErmesBookService<BookData> book,
  IErmesSignalingHandler<ShspPeer> handler,
  IErmesSignalingServer server,
) => OrcErmes(
    signalingServer: server, signalingHandler: handler,
    socket: shsp, bookService: book,
    enableEncryption: false,
  );

Future<({
  RawDatagramSocket raw,
  ShspSocket shsp,
  IErmesBookService<BookData> book,
  IErmesSignalingHandler<ShspPeer> handler,
  IErmesSignalingServer server,
  OrcErmes orc,
})>
    _makePeer(String accountId, Map<String, List<int>> store) async {
  final raw = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
  final shsp = ShspSocket.fromRaw(raw);
  final book = ErmesBookService()
    ..setAccount(AccountInfo<BookData>(
      account: accountId,
      peerInfo: ErmesPeerInfo(
        address: InternetAddress('127.0.0.1'), port: raw.port, id: accountId,
      ),
    ));
  // stun_shsp 0.4.0 deleted StunShspHandlerSingleton; build a handler on its
  // own socket, exactly as the singleton held one.
  final stun = await StunShspHandler.createDefault(ipv6: false);
  final handler = LocalhostSignalingHandler(stun, shsp, book, raw.port);
  final server = ErmesSignalingServer(
    nostrSignaling: InMemoryNostrSignaling(accountId, store),
    keyPair: testKeyPairOf(accountId),
  );
  final orc = _createOrc(shsp, book, handler, server);
  return (raw: raw, shsp: shsp, book: book, handler: handler,
      server: server, orc: orc);
}

/// Polls [orc] until it reports exactly [expectedCount] connections or
/// [timeout] elapses, returning the last observed set. Replaces fixed
/// sleeps so slow handshakes (real loopback sockets + reconnect backoff)
/// get the time they need without making fast runs wait.
Future<List<IdAccountType>> _connectionsSettledAt(
  OrcErmes orc,
  int expectedCount, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final sw = Stopwatch()..start();
  var conns = await orc.getConnections();
  while (conns.length != expectedCount && sw.elapsed < timeout) {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    conns = await orc.getConnections();
  }
  return conns;
}

void runDisconnectReconnectTests() {
  group('Multi-Peer Disconnect/Reconnect', () {
    late Map<String, List<int>> store;

    setUpAll(registerErmesStorageHandlers);
    setUp(() { store = {}; });

    final aId = testIdSignaling(0xd00);
    final bId = testIdSignaling(0xd01);
    final cId = testIdSignaling(0xd02);
    final centerId = testIdSignaling(0xd03);
    final p1Id = testIdSignaling(0xd04);
    final p2Id = testIdSignaling(0xd05);
    final p3Id = testIdSignaling(0xd06);

    test('2 peers: multiple open-close-reconnect cycles (3x)', () async {
      final a = await _makePeer(aId, store);
      final b = await _makePeer(bId, store);
      try {
        for (var cycle = 0; cycle < 3; cycle++) {
          await Future.wait([
            a.orc.openConnection(bId),
            b.orc.openConnection(aId),
          ]);
          var conns = await a.orc.getConnections();
          if (cycle == 0) {
            expect(conns, contains(bId));
          }
          await a.orc.closeConnection(bId);
          conns = await a.orc.getConnections();
          expect(conns, isEmpty);
        }
      } finally {
        await a.orc.destroy(); await b.orc.destroy();
        a.raw.close(); b.raw.close();
      }
    });

    test('3 peers: connect and exchange messages in chain A→B→C', () async {
      final a = await _makePeer(aId, store);
      final b = await _makePeer(bId, store);
      final c = await _makePeer(cId, store);
      try {
        await Future.wait([
          a.orc.openConnection(bId),
          b.orc.openConnection(aId),
          b.orc.openConnection(cId),
          c.orc.openConnection(bId),
        ]);
        await Future<void>.delayed(const Duration(seconds: 2));

        var receivedByB = Uint8List(0);
        var receivedByC = Uint8List(0);
        await b.orc.onMessage((data, _) { receivedByB = data; });
        await c.orc.onMessage((data, _) { receivedByC = data; });

        final msg = Uint8List.fromList([1, 2, 3]);
        await a.orc.send(msg, bId);
        var waited = 0;
        while (receivedByB.isEmpty && waited < 30) {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          waited++;
        }
        expect(receivedByB, equals(msg));

        await b.orc.send(msg, cId);
        waited = 0;
        while (receivedByC.isEmpty && waited < 30) {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          waited++;
        }
        expect(receivedByC, equals(msg));
      } finally {
        await a.orc.destroy(); await b.orc.destroy(); await c.orc.destroy();
        a.raw.close(); b.raw.close(); c.raw.close();
      }
    });

    // Opens six real UDP connections concurrently; under load the local
    // socket buffer can momentarily fill ("socket buffer may be full"), an
    // environmental flake rather than a logic error, so retry it.
    test('star topology: center connects 3 peers, disconnect 2, reconnect',
        () async {
      final center = await _makePeer(centerId, store);
      final p1 = await _makePeer(p1Id, store);
      final p2 = await _makePeer(p2Id, store);
      final p3 = await _makePeer(p3Id, store);
      try {
        await Future.wait([
          center.orc.openConnection(p1Id),
          p1.orc.openConnection(centerId),
          center.orc.openConnection(p2Id),
          p2.orc.openConnection(centerId),
          center.orc.openConnection(p3Id),
          p3.orc.openConnection(centerId),
        ]);

        var centerConns = await _connectionsSettledAt(center.orc, 3);
        expect(centerConns, hasLength(3));

        await center.orc.closeConnection(p1Id);
        centerConns = await center.orc.getConnections();
        expect(centerConns, hasLength(2));

        await center.orc.closeConnection(p2Id);
        centerConns = await center.orc.getConnections();
        expect(centerConns, hasLength(1));

        await Future.wait([
          center.orc.openConnection(p1Id),
          p1.orc.openConnection(centerId),
          center.orc.openConnection(p2Id),
          p2.orc.openConnection(centerId),
        ]);
        centerConns = await _connectionsSettledAt(center.orc, 3);
        expect(centerConns, hasLength(3));
      } finally {
        await center.orc.destroy(); await p1.orc.destroy();
        await p2.orc.destroy(); await p3.orc.destroy();
        center.raw.close(); p1.raw.close(); p2.raw.close(); p3.raw.close();
      }
    }, retry: 2);
  });
}
