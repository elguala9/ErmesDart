import 'package:iermes/iermes.dart';

import 'orc_connection_continuity.dart';
import 'orc_ermes_connections.dart';

/// Owns the per-Connection state kept across reconnects (RFC section 5) and
/// drops it on explicit close, so a later open starts a fresh Connection.
mixin OrcErmesContinuity on OrcErmesConnections {
  /// Shared by every opener of this orchestrator.
  final OrcConnectionContinuity continuity =
      OrcConnectionContinuityFactory.create(
    const OrcConnectionContinuityInput(),
  );

  @override
  Future<void> closeConnection(IdPeer peer) async {
    continuity.forget(peer);
    await super.closeConnection(peer);
  }

  @override
  Future<void> closeFamily(IdPeer peer, ErmesConnectionContext family) async {
    continuity.forget(peer, family);
    await super.closeFamily(peer, family);
  }
}
