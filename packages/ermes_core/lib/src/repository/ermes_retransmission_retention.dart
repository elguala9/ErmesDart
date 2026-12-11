import 'dart:async';

import 'package:iermes/iermes.dart';

/// Retention window of the retransmission mapping fixed by protocol
/// version 3.0 (RFC sections 7.5 and 10.2).
final Duration ermesRetransmissionRetention =
    ErmesProtocolParameters.current.retentionWindow;

/// Period of the background sweep evicting expired entries nobody
/// retrieves or acknowledges (RFC section 10.2).
const Duration ermesRetransmissionSweepInterval = Duration(seconds: 60);

/// Applies the RFC section 10.2 eviction rules to the outbound
/// retransmission mapping held in [storage] (cache and persistent storage):
/// entries acknowledged by the counterpart are evicted, and unacknowledged
/// entries older than [window] are evicted too.
class ErmesRetransmissionRetention {
  /// Creates a retention policy over [storage]; [clock] defaults to
  /// [DateTime.now] and [window] to [ermesRetransmissionRetention].
  ErmesRetransmissionRetention({
    required this.storage,
    DateTime Function()? clock,
    Duration? window,
  })  : window = window ?? ermesRetransmissionRetention,
        _clock = clock ?? DateTime.now;

  /// Mapping of outbound ids to their stored roots.
  final IErmesStorageAndCachingMessages<MessageRootStorage> storage;

  /// Maximum age of an unacknowledged entry.
  final Duration window;

  final DateTime Function() _clock;

  /// Stores [root] stamped with the current time.
  Future<void> store(MessageRootStorage root) => storage.store(
        root.copyWith(storedAtMs: _clock().millisecondsSinceEpoch),
      );

  /// Returns the root stored for [id], or null when absent or expired.
  /// An expired (or unstamped legacy) entry is evicted on access, so it
  /// can never be resurrected from persistent storage.
  Future<MessageRootStorage?> retrieve(IdType id) async {
    final root = await storage.retrieve(id);
    if (root == null) {
      return null;
    }
    if (_isExpired(root)) {
      await storage.delete(id);
      return null;
    }
    return root;
  }

  /// Tail of the eviction queue: evictions run one at a time, so two
  /// acknowledges never delete the same entry concurrently.
  Future<void> _evicting = Future<void>.value();

  /// Evicts every entry with an id up to and including [lastAcked]
  /// (acknowledged via `ackLastReceivedId`), then every expired entry.
  /// Queued behind any eviction still running; a failed earlier eviction
  /// does not block later ones.
  Future<void> evictAcknowledged(IdType lastAcked) => _evicting = _evicting
      .then((_) {}, onError: (Object _) {})
      .then((_) => _evictUpTo(lastAcked));

  Future<void> _evictUpTo(IdType lastAcked) async {
    for (final id in await storage.listOfIds()) {
      if (id <= lastAcked) {
        await storage.delete(id);
      } else {
        await retrieve(id);
      }
    }
  }

  /// Evicts every entry older than [window]; queued like
  /// [evictAcknowledged].
  Future<void> evictExpired() => _evicting = _evicting
      .then((_) {}, onError: (Object _) {})
      .then((_) => _evictExpired());

  Future<void> _evictExpired() async {
    for (final id in await storage.listOfIds()) {
      await retrieve(id);
    }
  }

  Timer? _sweep;

  /// Runs [evictExpired] every [interval] until [stopSweep]; restarts if
  /// running. Without it, an entry nobody retrieves or acknowledges would
  /// outlive the retention window.
  void startSweep([Duration interval = ermesRetransmissionSweepInterval]) {
    _sweep?.cancel();
    _sweep = Timer.periodic(interval, (_) => unawaited(_sweepOnce()));
  }

  Future<void> _sweepOnce() async {
    try {
      await evictExpired();
    } on Exception {
      // Best-effort: retried at the next tick.
    }
  }

  /// Stops the sweep started by [startSweep].
  void stopSweep() {
    _sweep?.cancel();
    _sweep = null;
  }

  bool _isExpired(MessageRootStorage root) {
    final storedAt = root.storedAtMs;
    if (storedAt == null) {
      return true;
    }
    final age = _clock().millisecondsSinceEpoch - storedAt;
    return age > window.inMilliseconds;
  }
}
