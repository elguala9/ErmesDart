import 'dart:async';
import 'dart:typed_data';

import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';

import '../bootstrap/message_envelope.dart';
import '../bootstrap/nat_payload.dart';
import '../bootstrap/nat_test_protocol.dart';
import '../config/nat_log.dart';
import '../config/nat_rendezvous.dart';
import 'nat_load_protocol.dart';

part 'nat_load_responder_frames.dart';
part 'nat_load_responder_verify.dart';

/// Survivor (role B, the receiver) for the P4 load and P5 adverse scenarios.
///
/// ACKs every `testData` (so the sender can measure latency and loss),
/// verifies the checksum of every sized payload, ignores keepalive traffic,
/// and finishes when the sender sends `endOfTests`. A single checksum mismatch
/// or zero received messages fails the run.
class NatLoadResponder {
  /// Creates the receiver bound to [_orc], the remote [_peer] id, the selected
  /// load [scenario], and a log [tag].
  NatLoadResponder(
    this._orc,
    this._peer, {
    required this.scenario,
    required this.tag,
  });

  /// Orchestrator used to receive data and send acks.
  final IOrcErmes<BookData> _orc;

  /// Id of the remote sender peer.
  final String _peer;

  /// The P4/P5 load scenario this responder services.
  final NatLoadScenario scenario;

  /// Prefix used to label this role's log lines.
  final String tag;

  /// Distinct sequence numbers received.
  final Set<int> _received = <int>{};

  /// Completes when the sender's `endOfTests` frame arrives.
  final Completer<void> _finished = Completer<void>();

  /// Count of payloads whose checksum did not match.
  int _checksumFailures = 0;

  /// Count of keepalive frames received during the idle window.
  int _keepalives = 0;
}
