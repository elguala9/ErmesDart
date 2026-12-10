import 'package:ermes_id_handler/ermes_id_handler.dart';
import 'package:ermes_message_control/ermes_message_control.dart';
import 'package:iermes/iermes.dart';

import '../repository/ermes_read_repo_gone.dart';

/// Per-Connection state that survives a reconnect (RFC section 5): the
/// outbound id sequence, the inbound gap tracking and the partially
/// reassembled `refId` groups. Only the SHSP transport is rebuilt.
class OrcConnectionState {
  /// Fresh state for a Connection whose counterpart advertises
  /// [remotePublicKey].
  OrcConnectionState(this.remotePublicKey)
      : idHandler = IdHandlerServiceFactory.createDefault(),
        messageControl = ErmesMessageControlFactory.createBoth().$2,
        chunkGroups = ErmesChunkGroups();

  /// Counterpart public key this incarnation is bound to; follows in-band
  /// `newpubkey` rotations (RFC 8.6).
  String remotePublicKey;

  /// Outbound id sequence (RFC 9).
  final IIdHandlerService idHandler;

  /// Inbound gap tracking (RFC 9.1, 9.2).
  final IErmesMessageControlService messageControl;

  /// Partially reassembled fragment groups (RFC 7.3).
  final ErmesChunkGroups chunkGroups;
}

/// Input of [OrcConnectionContinuityFactory].
class OrcConnectionContinuityInput {
  /// Creates the (empty) input.
  const OrcConnectionContinuityInput();
}

/// Factory of [OrcConnectionContinuity].
class OrcConnectionContinuityFactory {
  OrcConnectionContinuityFactory._();

  /// Creates an empty continuity store.
  static OrcConnectionContinuity create(OrcConnectionContinuityInput input) =>
      OrcConnectionContinuity();
}

/// Keeps [OrcConnectionState] per remote peer and address family across
/// re-dials. A new state starts only on explicit close ([forget]) or when
/// the counterpart restarted, detected by a signal carrying a public key
/// other than the one this incarnation is bound to (RFC 5, 6.1).
class OrcConnectionContinuity {
  final Map<String, OrcConnectionState> _states = {};

  /// State of the [context] Connection toward [peer], dialed with a signal
  /// advertising [remotePublicKey].
  OrcConnectionState stateFor(
    IdPeer peer,
    ErmesConnectionContext context,
    String remotePublicKey,
  ) {
    final key = peerCipherKey(peer, context);
    final held = _states[key];
    if (held != null && !_restarted(held, remotePublicKey)) {
      return held;
    }
    return _states[key] = OrcConnectionState(remotePublicKey);
  }

  /// Keeps [state] bound to the counterpart key across in-band rotations
  /// received by [service].
  void track(OrcConnectionState state, IErmesService service) =>
      service.addOnNewPubKeyListener((m) => state.remotePublicKey = m.key);

  /// Drops the state toward [peer] ([context] only, when given).
  void forget(IdPeer peer, [ErmesConnectionContext? context]) {
    for (final c in ErmesConnectionContext.values) {
      if (context == null || context == c) {
        _states.remove(peerCipherKey(peer, c));
      }
    }
  }

  static bool _restarted(OrcConnectionState held, String remotePublicKey) =>
      remotePublicKey.isNotEmpty &&
      held.remotePublicKey.isNotEmpty &&
      held.remotePublicKey != remotePublicKey;
}
