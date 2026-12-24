import 'package:iermes/iermes.dart';

import '../peer_connection/ermes_peer.dart';
import '../support/ermes_defaults.dart';
import '../support/ermes_log.dart';
import 'orc_peer_signal_waiter.dart';

final _log = ermesLoggerFor('OrcFresherSignalWatcher');

/// Watches a freshly dialed peer for either a live connection or a peer
/// signal fresher than the one in use, on behalf of `OrcConnectionOpener`.
class OrcFresherSignalWatcher {
  /// Creates a watcher polling [signalingServer] and filtering signals
  /// through [signalWaiter].
  OrcFresherSignalWatcher(this.signalingServer, this.signalWaiter);

  /// Relay the peer signal is polled from.
  final IErmesSignalingServer signalingServer;

  /// Decides whether a polled peer signal is usable.
  final OrcPeerSignalWaiter signalWaiter;

  static const Duration _confirmPollInterval =
      Duration(milliseconds: defaultConfirmPollIntervalMs);

  // How long a fresh dial is watched for a live connection or a superseding
  // (fresher) peer signal. Deliberately short and independent of
  // connectionTimeoutMs: this watch runs its FULL budget whenever the dialed
  // peer does not flip `isConnected()` (e.g. right after a reconnect), so a
  // long value would stall every such open. Re-attempts against a stale port
  // are the OUTER rendezvous loop's job (it re-punches each window); the real
  // stale-signal defence is [OrcPeerSignalWaiter.isUsable] up front.
  static const int _redialConfirmMs = 5000;

  /// Watch budget for a dial given the opener's [connectionTimeoutMs].
  static Duration budgetFor(int connectionTimeoutMs) => Duration(
        milliseconds: connectionTimeoutMs < _redialConfirmMs
            ? connectionTimeoutMs
            : _redialConfirmMs,
      );

  /// Returns `null` once any of [peers] connects or the budget runs out (caller
  /// keeps the optimistic peer), or a peer signal newer than the last one
  /// accepted for [peer] when one appears so the caller can re-dial toward
  /// the live mapping. The returned signal is recorded as last seen.
  Future<ISignalErmes?> awaitConnectionOrFresher(
    IdPeer peer,
    Iterable<ErmesPeer> peers,
    Stopwatch sw,
    Duration budget,
    ISignalErmes ourSignal,
  ) async {
    while (sw.elapsed < budget) {
      if (peers.any((p) => p.isConnected())) {
        return null;
      }
      try {
        final s = await signalingServer.getSignal(peer, forceRefresh: true);
        if (signalWaiter.isUsable(s, ourSignal, peer: peer) &&
            signalWaiter.lastSeen.isFresher(peer, s)) {
          return signalWaiter.accept(peer, s);
        }
      } on Exception catch (e, stackTrace) {
        // Transient relay read failure: keep polling, but leave a trace.
        _log.fine('Transient relay read failure, polling again', e, stackTrace);
      }
      await Future<void>.delayed(_confirmPollInterval);
    }
    return null;
  }
}
