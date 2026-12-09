import 'package:ermes_id_handler/ermes_id_handler.dart';
import 'package:ermes_message_control/ermes_message_control.dart';
import 'package:iermes/iermes.dart';
import 'package:stun_shsp/stun_shsp.dart' show IShspSocket;

import '../peer_connection/ermes_peer_factory.dart';
import '../service/ermes_service_versioning.dart';
import 'orc_ermes_connection_opener.dart';

/// Default period of the missing-id check (RFC ermes-protocol section 9.4)
/// on the OrcErmes production path.
const int defaultMissingMessagesCheckIntervalMs = 1000;

/// Builds the [ErmesPeerConfig] an [OrcConnectionOpener] dials with.
extension OrcOpenerPeerConfig on OrcConnectionOpener {
  /// Peer configuration toward [peer] over [socket] from this opener's
  /// settings. Each call gets its own message control service, so gap
  /// tracking (RFC 9.1, 9.2) is kept per remote peer and address family.
  ErmesPeerConfig peerConfigFor(IdPeer peer, IShspSocket socket) =>
      ErmesPeerConfig(
        remotePeerId: peer,
        socket: socket,
        signalingHandler: signalingHandler,
        ermesBookService: bookService,
        idHandler: IdHandlerServiceFactory.createDefault(),
        timeoutMs: connectionTimeoutMs,
        enableEncryption: enableEncryption,
        versionNegotiation: const ErmesVersionNegotiationOptions(),
        messageControlService: ErmesMessageControlFactory.createBoth().$2,
        missingMessagesCheckIntervalMs: defaultMissingMessagesCheckIntervalMs,
      );
}
