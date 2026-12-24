import 'dart:async';

import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/message_envelope.dart';
import '../bootstrap/nat_test_protocol.dart';
import 'nat_liveness_stats.dart';
import 'nat_log.dart';
import 'nat_rendezvous_keep_warm.dart';
import 'nat_traffic_diag.dart';

/// Shortest round-trip confirm granted to a punched attempt.
const Duration minConfirmWindow = Duration(seconds: 5);

/// Confirm window for a punch with [remaining] budget left. The window spans
/// more than one full period so a correctly aligned re-punch still has time to
/// cross. It is never clamped below [minConfirmWindow]: a punch that lands as
/// the budget runs out would otherwise get a 0s confirm and discard a working
/// link.
Duration confirmWindowFor(Duration remaining) {
  if (remaining >= NatTestProtocol.rendezvousReconfirmWindow) {
    return NatTestProtocol.rendezvousReconfirmWindow;
  }
  return remaining < minConfirmWindow ? minConfirmWindow : remaining;
}

/// Confirms that a punched channel actually carries data both ways.
///
/// Installs a permanent message handler (callbacks accumulate in the core, so
/// it coexists with each scenario's own handler) that auto-replies a
/// [DockerMsgType.rendezvousPong] to every [DockerMsgType.rendezvousPing] it
/// sees. [confirmRoundTrip] floods pings at the peer and only returns true once
/// a fresh pong comes back — proof the hole punch crossed in both directions.
class RendezvousLiveness {
  /// Creates the liveness helper bound to the given orchestrator.
  RendezvousLiveness(this._orc);

  /// Orchestrator used to send and receive ping/pong frames.
  final IOrcErmes<BookData> _orc;

  /// Count of pongs received per peer, keyed by peer id.
  final Map<String, int> _pongCount = {};

  /// Per-attempt traffic counters, printed after every confirm window so a
  /// failed round trip shows whether frames never left, never arrived, or
  /// arrived undecodable.
  final _stats = LivenessStats();

  /// Installs the message handler that auto-replies to pings and tallies pongs.
  Future<void> install() async {
    await _orc.onMessage((data, from) {
      _stats.received++;
      final DockerMsgType type;
      try {
        type = MessageEnvelope.decode(data).type;
      } on Object catch (e) {
        _stats.undecodable++;
        _stats.lastDecodeError = '$e (${data.length}B)';
        return; // not a frame we care about
      }
      if (type == DockerMsgType.rendezvousPing) {
        unawaited(_send(DockerMsgType.rendezvousPong, from));
      } else if (type == DockerMsgType.rendezvousPong) {
        _pongCount[from] = (_pongCount[from] ?? 0) + 1;
      }
    });
  }

  /// Floods [DockerMsgType.rendezvousPing] at [peer] until a fresh pong returns
  /// or [window] elapses. [window] defaults to the short
  /// [NatTestProtocol.rendezvousConfirmWindow] burst; the rendezvous loop
  /// passes its full remaining budget so the punched mapping is held warm
  /// continuously (a cold re-punch never traverses a port-restricted NAT
  /// after a long outage).
  Future<bool> confirmRoundTrip(String peer, {Duration? window}) async {
    final limit = window ?? NatTestProtocol.rendezvousConfirmWindow;
    final baseline = _pongCount[peer] ?? 0;
    final sw = Stopwatch()..start();
    _stats.reset();
    try {
      while (sw.elapsed < limit) {
        await _send(DockerMsgType.rendezvousPing, peer);
        if ((_pongCount[peer] ?? 0) > baseline) {
          return true;
        }
        await Future<void>.delayed(NatTestProtocol.rendezvousPingInterval);
      }
      return (_pongCount[peer] ?? 0) > baseline;
    } finally {
      natLog(
        '[LIVENESS-DIAG] confirm ${sw.elapsed.inSeconds}s: $_stats '
        'pongs=${(_pongCount[peer] ?? 0) - baseline}',
      );
      logNatTrafficDiag('NET', 'confirm');
    }
  }

  /// Keeps a punched mapping warm across the gap between synchronized windows
  /// by emitting a low-rate [DockerMsgType.rendezvousPing] at [peer] for
  /// [duration]. Unlike [confirmRoundTrip] it never waits on a pong.
  ///
  /// The peer ping alone is NOT enough: [IOrcErmes.send] throws immediately
  /// whenever no [ErmesPeer] is registered for [peer], so each tick also fires
  /// a STUN binding request on the shared SHSP socket, which refreshes the very
  /// mapping the owner signal advertises.
  Future<void> keepWarm(String peer, Duration duration) async {
    final sw = Stopwatch()..start();
    while (sw.elapsed < duration) {
      await _send(DockerMsgType.rendezvousPing, peer);
      await refreshOwnNatMapping();
      await Future<void>.delayed(NatTestProtocol.rendezvousKeepWarmInterval);
    }
  }

  /// Best-effort send of a single control frame of [type] to [peer].
  Future<void> _send(DockerMsgType type, String peer) async {
    try {
      await _orc.send(MessageEnvelope(type: type).encode(), peer);
      _stats.sent++;
    } on Object catch (e) {
      _stats.sendFailed++;
      _stats.lastSendError = e;
      // Best-effort: the link may still be settling or already gone.
    }
  }
}
