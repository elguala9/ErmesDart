part of 'nat_load_responder.dart';

/// End-of-run verification for [NatLoadResponder].
extension NatLoadResponderVerify on NatLoadResponder {
  /// Asserts messages were received and no checksum mismatch occurred. For the
  /// size sweep it also requires EVERY size to have arrived (the receiver knows
  /// the expected set from [NatLoadProtocol.sizes]), so a dropped size can no
  /// longer pass just because the others made it.
  void _verify() {
    if (_received.isEmpty) {
      throw StateError('no messages received before endOfTests');
    }
    if (_checksumFailures > 0) {
      throw StateError('$_checksumFailures payload checksum mismatch(es)');
    }
    if (scenario.isSweep) {
      final expected = NatLoadProtocol.sizes().length;
      for (var seq = 0; seq < expected; seq++) {
        if (!_received.contains(seq)) {
          throw StateError(
            'sweep missing size seq=$seq; received '
            '${_received.length}/$expected: $_received',
          );
        }
      }
    }
  }
}
