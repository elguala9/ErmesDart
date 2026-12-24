import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/nat_test_protocol.dart';
import 'nat_rendezvous_liveness.dart';
import 'nat_rendezvous_run.dart';
import 'nat_rendezvous_window.dart';

export 'nat_rendezvous_exception.dart';
export 'nat_rendezvous_keep_warm.dart';
export 'nat_rendezvous_liveness.dart' show RendezvousLiveness;
export 'nat_rendezvous_window.dart';

/// Epoch of this process's first [rendezvous]: peer signals published before
/// it belong to a previous run (see `isSignalFromThisRun`).
int? _runStartEpoch;

/// One [RendezvousLiveness] per orchestrator, installed lazily on the first
/// [rendezvous] call. Keyed by identity so re-rendezvous (after a break) reuses
/// the same handler instead of stacking a new one each time.
final Map<IOrcErmes<BookData>, RendezvousLiveness> _livenessByOrc = {};

/// Repeatedly calls [orc.openConnection] until the peer appears in the
/// connection set or [NatTestProtocol.rendezvousBudget] elapses.
///
/// Attempts are paced by the interval window the signal carries
/// (`secondsIntervalOpening` / `secondsIntervalWindow`): both peers align
/// their dials to the same absolute wall-clock periods
/// (`epoch % periodSec < openSec`), so even when the two processes start
/// minutes apart their dials land in the same slot and their hole-punch
/// packets cross.
///
/// Each attempt re-publishes a fresh signal (the handshake invokes
/// `createSignal`), keeping the NAT mapping alive across the skew between
/// the two peers. Throws [NatRendezvousException] on timeout so the caller
/// can exit non-zero — the test never silently "passes" a peer it could
/// not reach.
Future<void> rendezvous(
  IOrcErmes<BookData> orc,
  String peer, {
  required String tag,
  Duration? budget,
}) async {
  final limit = budget ?? NatTestProtocol.rendezvousBudget;
  final liveness = await _ensureLiveness(orc);
  final runStart = _runStartEpoch ??= nowEpochSeconds();
  await RendezvousRun(
    orc: orc,
    peer: peer,
    tag: tag,
    limit: limit,
    liveness: liveness,
    runStart: runStart,
  ).execute();
}

/// Returns the liveness handler for [orc], installing one on first use.
Future<RendezvousLiveness> _ensureLiveness(IOrcErmes<BookData> orc) async {
  final existing = _livenessByOrc[orc];
  if (existing != null) {
    return existing;
  }
  final liveness = RendezvousLiveness(orc);
  _livenessByOrc[orc] = liveness;
  await liveness.install();
  return liveness;
}
