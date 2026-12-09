import 'dart:async';

/// Drives the periodic acknowledge of RFC section 9.2: one acknowledge per
/// timer tick when something changed since the previous one, plus one every
/// [threshold] received data messages. An acknowledge lets the counterpart
/// evict acknowledged entries from its retransmission mapping (RFC 10.2)
/// and detect a trailing gap from our `ackCurrentId`.
class AcknowledgeScheduler {
  /// Creates a scheduler that calls [sendAcknowledge] while [isOpen];
  /// [currentId] is the next id our id handler would issue.
  AcknowledgeScheduler({
    required void Function() sendAcknowledge,
    required int Function() currentId,
    required this.threshold,
    required bool Function() isOpen,
  })  : _send = sendAcknowledge,
        _currentId = currentId,
        _isOpen = isOpen,
        _sentMark = currentId();

  /// Received data messages that trigger an acknowledge on their own.
  final int threshold;

  final void Function() _send;
  final int Function() _currentId;
  final bool Function() _isOpen;

  Timer? _timer;

  /// Data messages received since the last acknowledge.
  int _received = 0;

  /// Next id to issue right after the last acknowledge; a different value
  /// means we sent something the counterpart has not been told about.
  int _sentMark;

  /// Data messages received since the last acknowledge.
  int get pendingReceived => _received;

  /// Counts one received data message; acknowledges on [threshold].
  void onDataReceived() {
    _received++;
    if (_received >= threshold) {
      acknowledge();
    }
  }

  /// Timer path: acknowledges only when data arrived or we sent since the
  /// last acknowledge, so an idle link carries no acknowledge traffic.
  void tick() {
    if (_received > 0 || _currentId() != _sentMark) {
      acknowledge();
    }
  }

  /// Sends one acknowledge now, unless the link is down.
  void acknowledge() {
    if (!_isOpen()) {
      return;
    }
    _received = 0;
    _send();
    _sentMark = _currentId();
  }

  /// Starts the periodic timer at [intervalMs]; restarts if running.
  void start(int intervalMs) {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(milliseconds: intervalMs), (_) => tick());
  }

  /// Stops the periodic timer.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}
