import 'dart:async';

import 'package:iermes/iermes.dart';

import '../support/exceptions.dart';
import 'ermes_signal_last_seen_store.dart';
import 'ermes_signal_validator.dart';

/// Polls the relay for a usable peer signal while keeping our own signal
/// fresh, so two peers waiting on each other always see a live counterpart.
///
/// Previously the wait only read: a peer blocked here stopped advertising,
/// its signal aged past the stale threshold, and the counterpart waited for
/// a republish that only came on the next dial — each side ended up dialing
/// one window after the other and their punches never overlapped.
class OrcPeerSignalWaiter {
  /// Creates a waiter reading from [_server] and republishing our signal
  /// through [_publish]; it gives up after [maxAttempts] polls spaced by
  /// [pollInterval] so the outer rendezvous loop can re-pace. [lastSeen]
  /// tracks the newest accepted signal per counterpart (RFC section 6.1); a
  /// private store is used when none is shared.
  OrcPeerSignalWaiter(
    this._server,
    this._publish, {
    this.maxAttempts = 60,
    this.pollInterval = const Duration(seconds: 1),
    IErmesSignalLastSeenStore? lastSeen,
  }) : lastSeen = lastSeen ?? ErmesSignalLastSeenStore();

  final IErmesSignalingServer _server;
  final Future<ISignalErmes> Function(IdPeer peer) _publish;

  /// Polls before giving up.
  final int maxAttempts;

  /// Delay between two polls.
  final Duration pollInterval;

  /// Newest accepted signal start per counterpart.
  final IErmesSignalLastSeenStore lastSeen;

  /// RFC section 6.1 rule set shared with the other signal consumers.
  late final IErmesSignalValidator validator =
      ErmesSignalValidatorFactory.create(
        ErmesSignalValidatorInput(lastSeen: lastSeen),
      );

  /// Seconds a signal start may lie in the future before it is rejected as
  /// not yet valid: absorbs clock skew between peers.
  static const int clockSkewToleranceSeconds =
      ErmesSignalValidator.clockSkewToleranceSeconds;

  /// Waits for a usable signal of [peer], republishing [ourSignal] every
  /// half of its declared period. Throws [CoreException] after
  /// [maxAttempts] polls.
  Future<ISignalErmes> wait(IdPeer peer, ISignalErmes ourSignal) async {
    final sincePublish = Stopwatch()..start();
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        // Relay first, cached signal when the relay answers empty: a relay
        // read alone can keep failing while a valid signal sits in the cache,
        // stalling the dial. Stale or expired signals are still rejected by
        // [isUsable].
        final s = await _server.getSignal(peer);
        if (isUsable(s, ourSignal, peer: peer)) {
          return accept(peer, s);
        }
      } on Exception {
        // peer hasn't published yet — keep polling
      }
      await _republishIfDue(peer, ourSignal, sincePublish);
      await Future<void>.delayed(pollInterval);
    }
    throw CoreException(
      'Timeout waiting for peer signal after $maxAttempts attempts',
    );
  }

  /// True when [s] passes the RFC section 6.1 rule set (see
  /// [IErmesSignalValidator.isUsable]) against our own [ourSignal]; with
  /// [peer], also not older than the last signal accepted for it.
  bool isUsable(ISignalErmes s, ISignalErmes ourSignal, {IdPeer? peer}) =>
      validator.isUsable(s, ownIdSignaling: ourSignal.idSignaling, peer: peer);

  /// Records [s] as the newest accepted signal of [peer] and returns it.
  ISignalErmes accept(IdPeer peer, ISignalErmes s) => validator.accept(peer, s);

  Future<void> _republishIfDue(
    IdPeer peer,
    ISignalErmes ourSignal,
    Stopwatch sincePublish,
  ) async {
    final period = ourSignal.secondsIntervalOpening;
    if (period <= 0 || sincePublish.elapsed.inSeconds * 2 < period) {
      return;
    }
    sincePublish.reset();
    try {
      await _publish(peer);
    } on Exception {
      // Best-effort: retried at the next due tick.
    }
  }
}
