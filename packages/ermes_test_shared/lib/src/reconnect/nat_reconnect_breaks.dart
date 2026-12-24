import 'dart:async';

import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/message_envelope.dart';
import '../bootstrap/nat_test_protocol.dart';
import '../config/nat_log.dart';
import '../config/nat_rendezvous.dart';
import '../heartbeat_p2/nat_heartbeat_pump.dart';
import 'nat_reconnect_protocol.dart';

part 'nat_reconnect_breaks_flaps.dart';
part 'nat_reconnect_breaks_outage.dart';

/// In-process implementations of the P1 break/restore sequences, run on the
/// LOCAL peer. Each returns the scenario's greppable metric line.
///
/// The break is produced from Dart (close / pause the local link) rather than
/// with OS firewall rules, so the driver scripts stay portable across Linux
/// and Windows and need no elevated privileges, while still exercising the
/// core's silence-detection and re-rendezvous path.
class ReconnectBreaks {
  /// Creates the break driver bound to [_orc], the remote [_peer] and the
  /// heartbeat [_pump], for the given [scenario], prefixing logs with [tag].
  ReconnectBreaks(
    this._orc,
    this._peer,
    this._pump, {
    required this.scenario,
    required this.tag,
  });

  /// Orchestrator used to close/reopen connections and send frames.
  final IOrcErmes<BookData> _orc;

  /// Identifier of the remote peer.
  final String _peer;

  /// Heartbeat pump driving the steady exchange and measuring loss.
  final HeartbeatPump _pump;

  /// The reconnection scenario being exercised.
  final NatReconnectScenario scenario;

  /// Log prefix identifying this peer in the greppable output.
  final String tag;
}
