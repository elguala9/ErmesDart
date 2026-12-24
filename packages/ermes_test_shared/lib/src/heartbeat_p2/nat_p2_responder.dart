import 'dart:async';
import 'dart:typed_data';

import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/message_envelope.dart';
import '../bootstrap/nat_payload.dart';
import '../bootstrap/nat_test_protocol.dart';
import '../config/nat_log.dart';
import '../config/nat_rendezvous.dart';
import 'nat_p2_protocol.dart';

part 'nat_p2_responder_receive.dart';
part 'nat_p2_responder_report.dart';

/// Survivor (role B, the receiver) for the P2 message-reliability scenarios.
///
/// ACKs every `testData`, tracks which sequence numbers arrived, and — for
/// `gap-detection` — proactively requests the IDs still missing. Verifies the
/// final set has no gaps (and, for `fragmented-break`, that the reassembled
/// payload checksum matches) before declaring PASS.
class NatP2Responder {
  /// Creates the responder bound to [_orc] and the remote [_peer], for the
  /// given [scenario], prefixing logs with [tag].
  NatP2Responder(
    this._orc,
    this._peer, {
    required this.scenario,
    required this.tag,
  });

  /// Orchestrator used to receive frames and send acks.
  final IOrcErmes<BookData> _orc;

  /// Identifier of the remote peer this responder talks to.
  final String _peer;

  /// The reliability scenario being verified.
  final NatP2Scenario scenario;

  /// Log prefix identifying this peer in the greppable output.
  final String tag;

  /// Sequence numbers received so far.
  final Set<int> _received = <int>{};

  /// Sequence numbers already requested from the sender.
  final List<int> _requested = <int>[];

  /// Completes once the expected set (or checksum) is satisfied.
  final Completer<void> _finished = Completer<void>();

  /// Clock used to measure link silence.
  final Stopwatch _clock = Stopwatch();

  /// Whether the reassembled fragmented payload matched its checksum.
  bool _checksumOk = false;

  /// Timestamp (ms) of the last data frame, used for silence detection.
  int _lastDataMs = 0;

  /// Expected total number of sequenced messages for the active scenario.
  int get _total => scenario == NatP2Scenario.gapDetection
      ? NatP2Protocol.gapTotalMessages
      : NatP2Protocol.losslessMessages;

  /// These scenarios' initiator tears the link down mid-stream and re-punches,
  /// so this side must re-rendezvous too (see [_survivorLoop]).
  bool get _breaks =>
      scenario == NatP2Scenario.losslessReconnect ||
      scenario == NatP2Scenario.fragmentedBreak;

  /// Runs the full receiver flow: install, rendezvous, receive/verify the
  /// scenario's stream, print the metric line, then tear down.
  Future<void> run() async {
    await _install();
    await rendezvous(_orc, _peer, tag: tag);
    _clock.start();
    _lastDataMs = _clock.elapsedMilliseconds;
    final ready = _startReadySignal();
    natLog('[$tag] scenario=${scenario.id}; receiving.');
    Timer? requester;
    if (scenario == NatP2Scenario.gapDetection) {
      requester = _startMissingRequester();
    }
    final survivor = _breaks ? _survivorLoop() : Future<void>.value();
    try {
      await _finished.future.timeout(NatP2Protocol.receiveBudget);
    } finally {
      ready.cancel();
      requester?.cancel();
    }
    await survivor;
    _verify();
    natLog('[$tag] P2 METRICS: ${_metric()}');
    await Future<void>.delayed(const Duration(seconds: 2));
    await _orc.destroy(force: true);
  }

  /// Milliseconds elapsed since the last data frame arrived.
  int _silenceMs() => _clock.elapsedMilliseconds - _lastDataMs;

  /// Re-rendezvous whenever the link falls silent past
  /// [NatTestProtocol.linkSilenceThreshold]. The initiator closes the
  /// connection and re-punches mid-stream; without a matching re-punch here
  /// the resumed data never crosses the now-stale NAT mapping and the receive
  /// budget simply times out. Mirrors `NatReconnectResponder._survivorLoop`.
  Future<void> _survivorLoop() async {
    final threshold = NatTestProtocol.linkSilenceThreshold.inMilliseconds;
    while (!_finished.isCompleted) {
      await Future<void>.delayed(NatTestProtocol.heartbeatInterval);
      if (_finished.isCompleted || _silenceMs() < threshold) {
        continue;
      }
      natLog('[$tag] link silent ${_silenceMs()}ms — re-rendezvous.');
      try {
        await rendezvous(_orc, _peer, tag: tag);
      } on Object catch (e) {
        natLog('[$tag] re-rendezvous failed: $e');
      }
      _lastDataMs = _clock.elapsedMilliseconds;
    }
  }
}
