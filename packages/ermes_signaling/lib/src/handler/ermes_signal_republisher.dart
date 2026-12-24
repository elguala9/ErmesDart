import 'dart:async';

import 'package:iermes/iermes.dart';

/// Default minimum time between two republishes (flapping guard). Single
/// source of truth: `ermes_core` re-exports it as its own default.
const Duration defaultSignalRepublishMinInterval = Duration(seconds: 30);

/// Everything an [ErmesSignalRepublisher] needs.
class ErmesSignalRepublisherInput {
  ErmesSignalRepublisherInput({
    required this.server,
    required this.handler,
    this.localPublicKey,
    this.minInterval = defaultSignalRepublishMinInterval,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  final IErmesSignalingServer server;
  final IErmesSignalingHandler<Object?> handler;
  /// Reads our current ECDH public key at each check, so a rotated key
  /// (RFC 8.6) is advertised; `null` (or returning `null`) omits it.
  final String? Function()? localPublicKey;

  /// Minimum time between two publishes (flapping guard).
  final Duration minInterval;

  /// Clock; injectable for tests.
  final DateTime Function() now;
}

/// Share of a signal's refresh horizon after which it is republished.
const double signalRefreshRatio = 0.8;

/// Publishes a new signal once per NAT mapping change, and refreshes the
/// published one before it goes stale or expires (RFC ermes-signaling-nostr
/// section 2, RFC 6.1), so a connected idle peer always has a valid signal
/// on the relay.
class ErmesSignalRepublisher implements IErmesSignalRepublisher {
  ErmesSignalRepublisher._(this._input);

  factory ErmesSignalRepublisher.create(ErmesSignalRepublisherInput input) =>
      ErmesSignalRepublisher._(input);

  final ErmesSignalRepublisherInput _input;
  String? _lastEndpoint;
  DateTime? _lastPublish;
  Duration? _refreshAfter;
  bool _busy = false;
  Timer? _timer;

  @override
  Future<bool> checkNow() async {
    if (_busy) {
      return false;
    }
    _busy = true;
    try {
      return await _checkAndPublish();
    } finally {
      _busy = false;
    }
  }

  Future<bool> _checkAndPublish() async {
    final signal = await _input.handler.createSignal(
      null,
      _input.localPublicKey?.call(),
      await _input.server.getIdAccount(),
    );
    final endpoint = _endpointOf(signal);
    final changed = endpoint != _lastEndpoint;
    if (changed ? _isFlapping() : !_isDueForRefresh()) {
      return false;
    }
    await _input.server.setSignal(signal);
    _lastEndpoint = endpoint;
    _lastPublish = _input.now();
    _refreshAfter = refreshHorizonOf(signal) * signalRefreshRatio;
    return true;
  }

  bool _isFlapping() {
    final last = _lastPublish;
    return last != null && _input.now().difference(last) < _input.minInterval;
  }

  bool _isDueForRefresh() {
    final last = _lastPublish;
    final after = _refreshAfter;
    return last != null &&
        after != null &&
        _input.now().difference(last) >= after;
  }

  String _endpointOf(ISignalErmes s) =>
      '${s.ipv4}:${s.ipv4Port}|${s.ipv6}:${s.ipv6Port}';

  /// Time after which [signal] is no longer usable by a receiver: the
  /// shorter of its lifetime (expire - start) and its republish period
  /// `secondsIntervalOpening` (a receiver drops it as stale at twice that).
  static Duration refreshHorizonOf(ISignalErmes signal) {
    final lifetime = signal.epochTimestampExpireConversation -
        signal.epochTimestampStartConversation;
    final period = signal.secondsIntervalOpening;
    final seconds = period > 0 && period < lifetime ? period : lifetime;
    return Duration(seconds: seconds);
  }

  @override
  void start(Duration interval) {
    stop();
    _timer = Timer.periodic(interval, (_) => unawaited(_safeCheck()));
  }

  Future<void> _safeCheck() async {
    try {
      await checkNow();
    } on Exception {
      // Best-effort: retried at the next tick.
    }
  }

  @override
  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}
