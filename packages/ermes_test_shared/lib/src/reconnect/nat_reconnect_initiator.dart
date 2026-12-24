import 'dart:async';

import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/message_envelope.dart';
import '../bootstrap/nat_test_protocol.dart';
import '../config/nat_log.dart';
import '../config/nat_rendezvous.dart';
import '../config/nat_verbose.dart';
import '../heartbeat_p2/nat_heartbeat_pump.dart';
import 'nat_reconnect_breaks.dart';
import 'nat_reconnect_protocol.dart';

part 'nat_reconnect_initiator_handlers.dart';
part 'nat_reconnect_initiator_scenario.dart';

/// Local peer (role A) for the P1 disconnection / reconnection scenarios.
///
/// Establishes a steady heartbeat, then hands off to [ReconnectBreaks] which
/// produces the break IN-PROCESS (no firewall/root needed) and verifies the
/// exchange resumes. Prints one greppable metric line the job asserts on.
class NatReconnectInitiator {
  /// Creates the initiator bound to [_orc] and the remote [_peer], for the
  /// given [scenario], prefixing logs with [tag] and building its own pump.
  NatReconnectInitiator(
    this._orc,
    this._peer, {
    required this.scenario,
    required this.tag,
  }) : _pump = HeartbeatPump(_orc, _peer, tag: tag);

  /// Orchestrator used to open connections and send/receive frames.
  final IOrcErmes<BookData> _orc;

  /// Identifier of the remote peer.
  final String _peer;

  /// The reconnection scenario being exercised.
  final NatReconnectScenario scenario;

  /// Log prefix identifying this peer in the greppable output.
  final String tag;

  /// Heartbeat pump driving the steady exchange.
  final HeartbeatPump _pump;

  /// Completes when the peer signals end-of-tests.
  final Completer<void> _ended = Completer<void>();

  /// Runs the full initiator flow: install, rendezvous, ready handshake, reach
  /// a steady exchange, run the break scenario, then tear down.
  Future<void> run() async {
    final ready = Completer<void>();
    await _install(ready);
    natLog('[$tag] scenario=${scenario.id}; startup grace.');
    await Future<void>.delayed(NatTestProtocol.initiatorStartupGrace);
    await rendezvous(_orc, _peer, tag: tag);
    // Keep punching outbound while waiting for the survivor's `ready`: a
    // passive wait never opens this side's NAT mapping toward the peer, so
    // the survivor's `ready` frames would be dropped at our NAT and both
    // sides would time out.
    final probe = _startReadyProbe();
    try {
      await ready.future.timeout(NatTestProtocol.readyTimeout);
    } finally {
      probe.cancel();
    }

    _pump.startClock();
    await _pump.pumpUntil(
      () => _pump.ackedCount >= NatReconnectProtocol.preBreakHeartbeats,
      budget: NatTestProtocol.readyTimeout,
      what: 'steady exchange',
    );
    natLog('[$tag] ${NatTestProtocol.steadyExchangeMarker} ready to break.');

    final metric = await _runScenario();
    await _finish(metric);
  }
}
