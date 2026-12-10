import 'package:iermes/iermes.dart';
import 'package:stun_shsp/stun_shsp.dart' show IShspSocket;

import '../peer_connection/ermes_peer_factory.dart';
import '../service/ermes_service_versioning.dart';
import 'orc_connection_continuity.dart';
import 'orc_ermes_connection_opener.dart';

/// Default period of the missing-id check (RFC ermes-protocol section 9.4)
/// on the OrcErmes production path.
const int defaultMissingMessagesCheckIntervalMs = 1000;

/// Builds the [ErmesPeerConfig] an [OrcConnectionOpener] dials with.
extension OrcOpenerPeerConfig on OrcConnectionOpener {
  /// Peer configuration toward [peer] over [socket] from this opener's
  /// settings. Id sequence, gap tracking (RFC 9.1, 9.2) and reassembly
  /// groups come from [state], kept per peer and family across reconnects.
  ErmesPeerConfig peerConfigFor(
    IdPeer peer,
    IShspSocket socket,
    OrcConnectionState state,
  ) =>
      ErmesPeerConfig(
        remotePeerId: peer,
        socket: socket,
        signalingHandler: signalingHandler,
        ermesBookService: bookService,
        idHandler: state.idHandler,
        timeoutMs: connectionTimeoutMs,
        enableEncryption: enableEncryption,
        versionNegotiation: const ErmesVersionNegotiationOptions(),
        messageControlService: state.messageControl,
        chunkGroups: state.chunkGroups,
        missingMessagesCheckIntervalMs: defaultMissingMessagesCheckIntervalMs,
      );
}
