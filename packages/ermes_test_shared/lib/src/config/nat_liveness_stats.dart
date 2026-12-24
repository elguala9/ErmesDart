/// Traffic counters for one [RendezvousLiveness.confirmRoundTrip] window.
class LivenessStats {
  /// Frames successfully handed to the orchestrator.
  int sent = 0;

  /// Frames the orchestrator refused to send.
  int sendFailed = 0;

  /// Frames received by the message handler.
  int received = 0;

  /// Received frames that could not be decoded.
  int undecodable = 0;

  /// Last send error, if any.
  Object? lastSendError;

  /// Last decode error, if any.
  String? lastDecodeError;

  /// Clears all counters before a new confirm window.
  void reset() {
    sent = sendFailed = received = undecodable = 0;
    lastSendError = lastDecodeError = null;
  }

  @override
  String toString() =>
      'sent=$sent sendFailed=$sendFailed received=$received '
      'undecodable=$undecodable lastSendError=$lastSendError '
      'lastDecodeError=$lastDecodeError';
}
