
import 'package:cryptdart/types/crypto_algorithm.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../exceptions/ermes_exception.dart';
import '../common/json_reader.dart';
import '../ermes/message_enums.dart';
import '../ermes/protocol_version.dart';

part 'service_message_acknowledge.dart';
part 'service_message_control.dart';
part 'service_message_gone.dart';
part 'service_message_new_key.dart';
part 'service_message_new_pub_key.dart';
part 'service_message_version.dart';
part 'service_messages.g.dart';

/// Service message for control and coordination
/// Uses sealed class pattern for type-safe message handling by reason
sealed class ServiceMessage implements MessageWithId, IErmesSerializable {
  /// Const base constructor storing the shared message id.
  const ServiceMessage({required this.id});

  /// Builds the matching service message subtype from its `reason` field.
  // MANUAL SERIALIZATION: Polymorphic dispatch on json['reason']
  factory ServiceMessage.fromJson(Map<String, dynamic> json) {
    final id = JsonReader.integer(json, 'id');
    final reason = JsonReader.string(json, 'reason');

    switch (reason) {
      case 'x':
        return ServiceMessageConnectionClose(id: id);
      case 'c':
        return ServiceMessageControl(id: id);
      case 'a':
        return _acknowledgeFromJson(id, json);
      case ServiceMessageVersion.reason:
        return ServiceMessageVersion.fromJson(json);
      case ServiceMessageNewKey.reason:
        return ServiceMessageNewKey.fromJson(json);
      case ServiceMessageNewPubKey.reason:
        return ServiceMessageNewPubKey.fromJson(json);
      case ServiceMessageGone.reason:
        return ServiceMessageGone.fromJson(json);
      default:
        if (json['arrayId'] != null) {
          return ServiceMessageArrayRequest.fromJson(json);
        }
        throw ErmesSerializationException(
          'Unknown service message reason: $reason',
        );
    }
  }

  static ServiceMessageAcknowledge _acknowledgeFromJson(
    int id,
    Map<String, dynamic> json,
  ) =>
      ServiceMessageAcknowledge(
        id: id,
        ackCurrentId: JsonReader.optionalInteger(json, 'ackCurrentId'),
        ackLastReceivedId: JsonReader.optionalInteger(
          json,
          'ackLastReceivedId',
        ),
      );

  /// Unique message identifier.
  @override
  final int id;

  /// Serializes this service message to its JSON representation.
  @override
  Map<String, dynamic> toJson();
}
