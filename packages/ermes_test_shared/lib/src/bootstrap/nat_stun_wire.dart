// Low-level STUN Binding client used by the NAT diagnostics. stdout is the
// test transport in CI; printing is intentional.

import 'dart:async';
import 'dart:io';

import 'package:ermes_signaling/ermes_signaling.dart';

/// A reflexive (public) IP/port pair reported by a STUN server.
typedef StunAddress = StunBindingAddress;

/// Sends STUN Binding Requests from a single bound UDP socket and returns the
/// reflexive address each server reports. Reusing ONE socket across servers is
/// exactly what lets the caller tell an endpoint-independent (cone) mapping
/// from an endpoint-dependent (symmetric) one.
class StunProbe {
  /// Wraps [_sock] and starts listening for STUN responses on it. A socket
  /// error (e.g. the network briefly going unreachable on a CI runner) is
  /// swallowed so it can never surface as an unhandled async error.
  StunProbe(this._sock) {
    _sub = _sock.listen(_onEvent, onError: (Object _) {});
  }

  final RawDatagramSocket _sock;
  late final StreamSubscription<RawSocketEvent> _sub;
  Completer<StunAddress?>? _pending;

  void _onEvent(RawSocketEvent ev) {
    if (ev != RawSocketEvent.read) {
      return;
    }
    final dg = _sock.receive();
    if (dg == null || dg.data.length < 20) {
      return;
    }
    final parsed = parseXorMappedAddress(dg.data);
    final pending = _pending;
    if (parsed != null && pending != null && !pending.isCompleted) {
      pending.complete(parsed);
    }
  }

  /// Queries [addr]:[port] and returns its reflexive address, or null on a
  /// 3s timeout. Calls must be serialized (one request in flight at a time).
  Future<StunAddress?> query(InternetAddress addr, int port) {
    final completer = _pending = Completer<StunAddress?>();
    try {
      // send() throws synchronously when the network is unreachable; treat
      // that as "no answer" rather than letting it abort the caller.
      _sock.send(buildStunBindingRequest(), addr, port);
    } on Object {
      return Future<StunAddress?>.value();
    }
    return completer.future.timeout(stunQueryTimeout, onTimeout: () => null);
  }

  /// Cancels the listener and closes the underlying socket.
  Future<void> close() async {
    await _sub.cancel();
    _sock.close();
  }
}
