import 'package:ermes_core/ermes_core.dart';
import 'package:iermes/iermes.dart';

/// An [ErmesSendRepo] that records the service messages it is asked to send
/// and the ids it is asked to resend, instead of pushing them to the network.
///
/// It is a real [ErmesSendRepo] subclass: only the two send entry points that
/// hit the transport are overridden, so the rest of the send pipeline runs.
class RecordingSendRepo extends ErmesSendRepo {
  RecordingSendRepo(super._repository, super._idHandler);

  /// Messages handed to [sendMessageType], in order.
  final List<MessageType> sent = [];

  /// Ids handed to [sendAgain], in order.
  final List<IdType> resent = [];

  @override
  Future<void> sendMessageType(List<MessageType> array) async {
    sent.addAll(array);
  }

  @override
  Future<bool> sendAgain(IdType id) async {
    resent.add(id);
    return true;
  }
}
