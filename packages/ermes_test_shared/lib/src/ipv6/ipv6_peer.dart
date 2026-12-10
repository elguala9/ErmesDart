import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ermes_core/ermes_core.dart';
import 'package:ermes_signaling/ermes_signaling.dart';
import 'package:iermes/iermes.dart';
import 'package:stun_shsp/stun_shsp.dart';

import 'ipv6_file_nostr.dart';
import 'ipv6_peer_config.dart';
import 'ipv6_signal_handler.dart';

/// Number of data frames each side must receive.
const int ipv6MessageCount = 10;

/// Builds an IPv6-only OrcErmes bound to the container's address.
Future<OrcErmes> createIpv6Orc(Ipv6PeerConfig c) async {
  final raw = await RawDatagramSocket.bind(
    InternetAddress(c.selfAddress),
    c.port,
  );
  final socket = ShspSocket.fromRaw(raw);
  final book = ErmesBookService();
  final stun = await StunShspHandler.createDefault();
  final handler = Ipv6SignalHandler(
    stun,
    socket,
    book,
    address: c.selfAddress,
    port: raw.port,
  );
  return OrcErmes(
    signalingServer: ErmesSignalingServer(
      nostrSignaling: Ipv6FileNostr(c.selfId, c.sharedDir),
      keyPair: c.selfKeyPair,
    ),
    signalingHandler: handler,
    socketIpv6: socket,
    bookService: book,
    enableEncryption: false,
  );
}

/// Retries `openConnection` until the peer's signal is readable and the
/// Connection opens, or [limit] elapses.
Future<void> ipv6Connect(OrcErmes orc, String peer, Duration limit) async {
  final end = DateTime.now().add(limit);
  while (true) {
    try {
      await orc.openConnection(peer);
      return;
    } on Object catch (e) {
      if (DateTime.now().isAfter(end)) {
        throw StateError('openConnection to $peer failed: $e');
      }
      stdout.writeln('openConnection retry: $e');
      await Future<void>.delayed(const Duration(seconds: 1));
    }
  }
}

/// Throws unless the only Connection to [peer] runs over IPv6.
void ipv6ExpectFamily(OrcErmes orc, String peer) {
  final families = {
    for (final k in orc.getConnectionKeys())
      if (k.peer == peer) k.context,
  };
  if (families.length != 1 || families.first != ErmesConnectionContext.ipv6) {
    throw StateError('Expected one IPv6 Connection, got $families');
  }
}

/// Sends every data frame plus a `done` marker (once all peer frames have
/// arrived) every 500 ms until the peer has also reported done.
Future<void> ipv6Exchange(OrcErmes orc, String peer, Duration limit) async {
  final got = <int>{};
  final peerDone = Completer<void>();
  await orc.onMessage((data, from) {
    if (from != peer || data.isEmpty) {
      return;
    }
    if (data[0] == 0 && data.length == 2) {
      got.add(data[1]);
    }
    if (data[0] == 1 && !peerDone.isCompleted) {
      peerDone.complete();
    }
  });
  final timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
    for (var i = 0; i < ipv6MessageCount; i++) {
      unawaited(orc.send(Uint8List.fromList([0, i]), peer));
    }
    if (got.length == ipv6MessageCount) {
      unawaited(orc.send(Uint8List.fromList([1]), peer));
    }
  });
  try {
    await peerDone.future.timeout(limit);
    while (got.length < ipv6MessageCount) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    // Keep announcing done so the peer also sees it before we stop.
    await Future<void>.delayed(const Duration(seconds: 3));
  } finally {
    timer.cancel();
  }
}
