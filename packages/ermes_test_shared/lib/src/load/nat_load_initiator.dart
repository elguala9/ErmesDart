import 'dart:async';

import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/message_envelope.dart';
import '../bootstrap/nat_payload.dart';
import '../bootstrap/nat_test_protocol.dart';
import '../config/nat_log.dart';
import '../config/nat_rendezvous.dart';
import '../config/nat_verbose.dart';
import 'nat_load_metrics.dart';
import 'nat_load_protocol.dart';

part 'nat_load_initiator_flows.dart';
part 'nat_load_initiator_transport.dart';

/// Local peer (role A, the sender) for the P4 load and P5 adverse scenarios.
///
/// Drives one of three flows — a sustained sequenced stream, a payload-size
/// sweep, or an idle-then-resume keepalive — measuring latency and loss, then
/// prints the scenario's greppable metric line. P5 degradation is applied to
/// the path by the workflow; this engine is identical, it just must still pass.
class NatLoadInitiator {
  /// Creates the sender bound to [_orc], the remote [_peer] id, the selected
  /// load [scenario], and a log [tag].
  NatLoadInitiator(
    this._orc,
    this._peer, {
    required this.scenario,
    required this.tag,
  });

  /// Orchestrator used to send data and receive acks.
  final IOrcErmes<BookData> _orc;

  /// Id of the remote receiver peer.
  final String _peer;

  /// The P4/P5 load scenario this initiator drives.
  final NatLoadScenario scenario;

  /// Prefix used to label this role's log lines.
  final String tag;

  /// Sequence numbers acknowledged by the receiver.
  final Set<int> _acked = <int>{};

  /// Send timestamp (ms) per sequence number, for RTT measurement.
  final Map<int, int> _sentAtMs = <int, int>{};

  /// Accumulator for latency, retransmit, and duplicate metrics.
  final LoadMetrics _metrics = LoadMetrics();

  /// Times the peer was observed dropping out of the connection set mid-stream
  /// (a spurious disconnect the slow/jittery path should NOT have caused).
  /// Measured by [_startDisconnectMonitor]; reported by `latency-jitter`.
  int _falseDisconnects = 0;

  /// Completes when the receiver signals `ready`.
  final Completer<void> _ready = Completer<void>();

  /// Monotonic clock backing all latency measurements.
  final Stopwatch _clock = Stopwatch();

  /// Runs the selected scenario end to end and tears the orchestrator down.
  Future<void> run() async {
    await _install();
    natLog('[$tag] scenario=${scenario.id}; startup grace.');
    await Future<void>.delayed(NatTestProtocol.initiatorStartupGrace);
    await rendezvous(_orc, _peer, tag: tag);
    final probe = _startReadyProbe();
    try {
      await _ready.future.timeout(NatTestProtocol.readyTimeout);
    } finally {
      probe.cancel();
    }
    _clock.start();
    final metric = scenario.isKeepalive
        ? await _keepalive()
        : scenario.isSweep
        ? await _sweep()
        : await _sequenced();
    await _finish(metric);
  }
}
