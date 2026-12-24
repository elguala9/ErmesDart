import 'dart:async';
import 'dart:io';

import 'stun_binding_wire.dart';

/// Public IP/port pair returned by STUN discovery.
typedef PublicAddress = ({String publicIp, int publicPort});

/// Lightweight STUN Binding Request via a fresh temporary UDP socket.
///
/// Used as the primary discovery path because it avoids the dual-stack
/// quirks of the shared `stun_shsp` handler. Returns `null` when no
/// custom STUN server is configured, when DNS resolution fails, or when
/// the request times out.
Future<PublicAddress?> freshSocketStun({
  required String? customStunHost,
  required int? customStunPort,
}) async {
  if (customStunHost == null || customStunPort == null) {
    return null;
  }

  final addrs = await InternetAddress.lookup(
    customStunHost,
    type: InternetAddressType.IPv4,
  );
  if (addrs.isEmpty) {
    return null;
  }

  RawDatagramSocket? sock;
  try {
    sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    final result = await _queryBinding(sock, addrs.first, customStunPort);
    sock.close();
    return result == null
        ? null
        : (publicIp: result.ip, publicPort: result.port);
  } on Exception {
    sock?.close();
    return null;
  }
}

/// Sends one Binding Request on [sock] and waits for a mapped address, or
/// `null` on timeout.
Future<StunBindingAddress?> _queryBinding(
  RawDatagramSocket sock,
  InternetAddress target,
  int port,
) async {
  sock.send(buildStunBindingRequest(), target, port);
  final completer = Completer<StunBindingAddress?>();
  final sub = sock.listen((ev) => _onSocketEvent(ev, sock, completer));
  final result = await completer.future.timeout(
    stunQueryTimeout,
    onTimeout: () => null,
  );
  await sub.cancel();
  return result;
}

/// Completes [completer] with the first readable Binding Success Response.
void _onSocketEvent(
  RawSocketEvent ev,
  RawDatagramSocket sock,
  Completer<StunBindingAddress?> completer,
) {
  if (ev != RawSocketEvent.read || completer.isCompleted) {
    return;
  }
  final dg = sock.receive();
  if (dg == null || dg.data.length < stunHeaderLength) {
    return;
  }
  final parsed = parseXorMappedAddress(dg.data);
  if (parsed != null) {
    completer.complete(parsed);
  }
}
