import 'dart:async';

import 'package:iermes/iermes.dart';

import '../repository/ermes_send_repo.dart';
import 'ermes_service_missing_senders.dart';

export 'ermes_service_missing_senders.dart';

/// Coordinates the four retransmission paths for [ErmesService]:
/// periodic timer, threshold-based, acknowledge-driven and explicit
/// peer requests. Keeps the timer + threshold logic out of the main
/// service class.
class MissingMessagesController with MissingMessagesSenders {
  MissingMessagesController({
    required this.controlService,
    required this.sendRepo,
    required this.idHandler,
    required this.threshold,
    bool Function()? isOpen,
    this.minRequestInterval = const Duration(milliseconds: 500),
  }) : _isOpen = isOpen ?? _alwaysOpen;

  static bool _alwaysOpen() => true;

  final IErmesMessageControlService? controlService;
  @override
  final ErmesSendRepo sendRepo;
  @override
  final IIdHandlerService idHandler;
  final int threshold;

  /// Minimum spacing between two array requests. Every request consumes an
  /// outbound id; unthrottled, requests lost on a dead link open new gaps at
  /// the peer, which requests them back — a request storm across an outage.
  final Duration minRequestInterval;

  /// Whether the link is up; no array request is sent while it is down.
  final bool Function() _isOpen;

  Timer? _interval;

  /// `ackLastReceivedId` of the previous acknowledge.
  IdType? _lastAcked;

  /// Whether an array request is currently being sent.
  bool _requesting = false;

  /// When the last array request was sent; `null` before the first one.
  DateTime? _lastRequest;

  /// Periodic/threshold/control path (RFC section 9.4): asks the peer,
  /// through a [ServiceMessageArrayRequest], for every inbound id still
  /// missing. Skipped while the link is down, while a request is in flight
  /// or within [minRequestInterval] of the previous one.
  Future<void> handleMissingMessages() async {
    if (controlService == null || !_canRequest()) {
      return;
    }
    _requesting = true;
    try {
      final ids = await controlService!.idsToRequest();
      if (ids.isNotEmpty && _isOpen()) {
        _lastRequest = DateTime.now();
        await sendArrayRequest(ids);
      }
    } finally {
      _requesting = false;
    }
  }

  bool _canRequest() {
    if (_requesting || !_isOpen()) {
      return false;
    }
    final last = _lastRequest;
    return last == null ||
        DateTime.now().difference(last) >= minRequestInterval;
  }

  /// Threshold path: invoked after each successfully processed message.
  Future<void> checkAndRequestMissingMessages() async {
    if (controlService == null) {
      return;
    }
    final missing = controlService!.numberOfMissingIds();
    if (missing < threshold) {
      return;
    }
    await handleMissingMessages();
  }

  /// Acknowledge path (RFC section 9.2): records the peer's trailing ids
  /// (`ackCurrentId`) as missing, evicts acknowledged ids from the
  /// retransmission mapping and resends our gap implied by
  /// `ackLastReceivedId`.
  void handleAcknowledge(ServiceMessageAcknowledge mess) {
    final peerCurrent = mess.ackCurrentId;
    if (peerCurrent != null) {
      controlService?.counterpartCurrentId(peerCurrent);
    }
    final lastAcked = mess.ackLastReceivedId;
    if (lastAcked == null) {
      return;
    }
    // RFC 10.2: ids the peer acknowledged leave the retransmission mapping.
    unawaited(sendRepo.retention.evictAcknowledged(lastAcked));
    // Ids past lastAcked may still be in flight: resend only when two acks
    // in a row report no progress, and at most maxIdsPerMessage of them.
    final stalled = lastAcked == _lastAcked;
    _lastAcked = lastAcked;
    // getCurrent() is the next id to issue: our highest sent id is one less.
    final gap = idHandler.getCurrent() - 1 - lastAcked;
    if (!stalled || gap <= 0) {
      return;
    }
    final count = gap.clamp(0, maxIdsPerMessage);
    unawaited(
      sendMissingMessages(List.generate(count, (i) => lastAcked + 1 + i)),
    );
  }

  void start(int intervalMs) {
    _interval?.cancel();
    _interval = Timer.periodic(
      Duration(milliseconds: intervalMs),
      (_) => handleMissingMessages(),
    );
  }

  void stop() {
    _interval?.cancel();
    _interval = null;
  }
}
