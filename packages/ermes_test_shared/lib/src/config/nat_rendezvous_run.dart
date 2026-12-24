import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/nat_stun_wire.dart';
import 'nat_log.dart';
import 'nat_rendezvous_diag.dart';
import 'nat_rendezvous_exception.dart';
import 'nat_rendezvous_liveness.dart';
import 'nat_rendezvous_window.dart';
import 'nat_signal_freshness.dart';
import 'nat_socket_diag.dart';
import 'nat_traffic_diag.dart';
import 'nat_verbose.dart';

/// One rendezvous run: repeatedly dials [_peer] inside the synchronized
/// windows until the round trip is confirmed or the budget runs out.
class RendezvousRun {
  /// Creates a run against [_peer] that stops after [_limit] wall-clock time.
  RendezvousRun({
    required IOrcErmes<BookData> orc,
    required String peer,
    required String tag,
    required Duration limit,
    required RendezvousLiveness liveness,
    required int runStart,
  }) : _orc = orc,
       _peer = peer,
       _tag = tag,
       _limit = limit,
       _liveness = liveness,
       _runStart = runStart;

  final IOrcErmes<BookData> _orc;
  final String _peer;
  final String _tag;
  final Duration _limit;
  final RendezvousLiveness _liveness;
  final int _runStart;
  final Stopwatch _clock = Stopwatch()..start();
  int _attempt = 0;
  Object? _lastError;
  StunAddress? _lastExt;

  /// Runs attempts until the peer is confirmed. Throws
  /// [NatRendezvousException] when the budget elapses first.
  Future<void> execute() async {
    while (_clock.elapsed < _limit) {
      final window = await resolveRendezvousWindow();
      final untilOpen = secondsUntilWindowOpen(window);
      if (untilOpen > 0) {
        natLog(
          '[$_tag] Outside rendezvous window (open ${window.openSec}s every '
          '${window.periodSec}s); next window in ${untilOpen}s '
          '(${_clock.elapsed.inSeconds}s elapsed)...',
        );
        await Future<void>.delayed(Duration(seconds: untilOpen));
        continue;
      }
      _attempt++;
      if (await _dialOnce(window)) {
        return;
      }
      if (!await _paceToNextSlot(window)) {
        break;
      }
    }
    throw NatRendezvousException(_peer, _attempt, _lastError);
  }

  /// Holds the mapping warm until the next slot. Returns false when there is
  /// not enough budget left for another window.
  Future<bool> _paceToNextSlot(RendezvousWindow window) async {
    final toNext = secondsToNextPeriod(window);
    if ((_limit - _clock.elapsed).inSeconds <= toNext) {
      return false;
    }
    natLog(
      '[$_tag] Window done; holding mapping warm for ${toNext}s until '
      'the next synchronized slot.',
    );
    await _liveness.keepWarm(_peer, Duration(seconds: toNext));
    return true;
  }

  /// One dial inside an open window. Returns true once the round trip is
  /// confirmed.
  Future<bool> _dialOnce(RendezvousWindow window) async {
    try {
      natLog(
        '[$_tag] Rendezvous attempt $_attempt to $_peer in window '
        '(${_clock.elapsed.inSeconds}s elapsed)...',
      );
      _lastExt = await logPunchDiag(_tag, _attempt, window, _lastExt);
      logShspSocketHealth(_tag, _attempt);
      // Skip a previous run's leftover signal (still unexpired on the relay)
      // in favour of the one the peer publishes as it dials this window.
      await awaitPeerSignalFromThisRun(_tag, _peer, _runStart);
      // Cap the dial by the remaining budget: one hung attempt must not
      // outlive the rendezvous by minutes.
      await _orc.openConnection(_peer).timeout(_limit - _clock.elapsed);
      // Logged on EVERY attempt so a stalled re-punch shows whether the break
      // is on the publish side (OWN SIGNAL never changes) or the read side
      // (DIALED PEER SIGNAL stays pinned at the pre-break endpoint).
      await logOwnSignal(_tag);
      await logDialedPeerSignal(_tag, _peer);
      logNatTrafficDiag(_tag, 'dial');
      return await _afterDial();
    } on Exception catch (e) {
      _lastError = e;
      natLog('[$_tag] Attempt $_attempt failed: $e');
      await logOwnSignal(_tag);
      return false;
    }
  }

  /// Checks the connection set after a dial and confirms the round trip.
  Future<bool> _afterDial() async {
    final conns = await _orc.getConnections();
    if (!conns.contains(_peer)) {
      _lastError = 'openConnection returned but peer not in connection set';
      natLog('[$_tag] Attempt $_attempt incomplete: $_lastError');
      return false;
    }
    natLog(
      '[$_tag] Punched to $_peer on attempt $_attempt '
      '(${_clock.elapsed.inSeconds}s); confirming round-trip '
      '(holding mapping warm)...',
    );
    if (await _confirmPunch()) {
      natLog(
        '[$_tag] Round-trip confirmed with $_peer '
        '(${_clock.elapsed.inSeconds}s).',
      );
      await logOwnSignal(_tag);
      return true;
    }
    // Punched but no round trip: the mapping stays warm for the next window.
    _lastError = 'punched but no round-trip (packets did not cross)';
    natLog('[$_tag] Attempt $_attempt: $_lastError; re-punching next window.');
    return false;
  }

  /// Floods pings for a bounded confirm window; see [confirmWindowFor].
  Future<bool> _confirmPunch() => _liveness.confirmRoundTrip(
    _peer,
    window: confirmWindowFor(_limit - _clock.elapsed),
  );
}
