import 'package:iermes/iermes.dart';

import '../repository/ermes_send_repo.dart';

/// Most ids named by one array request or resent per acknowledge, so each
/// array request fits one datagram.
const int maxIdsPerMessage = 100;

/// Outbound retransmission messages of [MissingMessagesController]: array
/// requests for inbound gaps and resends of our own ids.
mixin MissingMessagesSenders {
  /// Repository the messages are sent through.
  ErmesSendRepo get sendRepo;

  /// Id handler minting the service message ids.
  IIdHandlerService get idHandler;

  /// Sends [ServiceMessageArrayRequest]s naming the inbound [ids] we lack,
  /// at most [maxIdsPerMessage] per request so each fits one datagram.
  Future<void> sendArrayRequest(List<IdType> ids) async {
    for (var i = 0; i < ids.length; i += maxIdsPerMessage) {
      final end = (i + maxIdsPerMessage).clamp(0, ids.length);
      final msg = ServiceMessageArrayRequest(
        id: idHandler.getNewId(),
        arrayId: List<int>.of(ids.sublist(i, end)),
      );
      await sendRepo.sendMessageType([MessageType.service(msg)]);
    }
  }

  /// Resends our own outbound [ids]; used when the peer sends an array
  /// request or an acknowledge reveals a gap. Ids no longer held are
  /// reported in a single [ServiceMessageGone] (RFC section 10.2).
  Future<void> sendMissingMessages(List<IdType> ids) async {
    final gone = <IdType>[];
    for (final id in ids) {
      if (!await sendRepo.sendAgain(id)) {
        gone.add(id);
      }
    }
    if (gone.isEmpty) {
      return;
    }
    final msg = ServiceMessageGone(id: idHandler.getNewId(), arrayId: gone);
    await sendRepo.sendMessageType([MessageType.service(msg)]);
  }
}
