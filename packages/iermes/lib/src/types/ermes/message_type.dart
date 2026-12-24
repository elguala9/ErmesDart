import '../../exceptions/ermes_exception.dart';
import '../common/json_reader.dart';
import '../common/storage_types.dart';
import '../service/service_messages.dart';
import 'message_enums.dart';
import 'messages.dart';

part 'message_type_variants.dart';

/// Union type for all possible message types
/// Using sealed class pattern for type-safe pattern matching
sealed class MessageType implements IErmesSerializable, StorageType {
  /// Const base constructor for sealed subtypes.
  const MessageType();

  /// Builds the matching [MessageType] subtype from JSON by its `type` tag.
  // MANUAL SERIALIZATION: Sealed class dispatch
  factory MessageType.fromJson(Map<String, dynamic> json) {
    final type = JsonReader.string(json, 'type');
    final message = JsonReader.map(json, 'message');

    return switch (type) {
      'data' => MessageType.data(MessageData.fromJson(message)),
      'chunk' => MessageType.chunk(ChunkMessage.fromJson(message)),
      'service' => MessageType.service(ServiceMessage.fromJson(message)),
      _ => throw ErmesSerializationException('Unknown message type: $type'),
    };
  }

  /// Base message data
  const factory MessageType.data(MessageData message) = _MessageTypeData;

  /// Chunk message
  const factory MessageType.chunk(ChunkMessage message) = _MessageTypeChunk;

  /// Service message
  const factory MessageType.service(ServiceMessage message) =
      _MessageTypeService;

  /// Get the message type value
  MessageValue getType() => switch (this) {
        _MessageTypeData() => MessageValue.base,
        _MessageTypeChunk() => MessageValue.chunk,
        _MessageTypeService() => MessageValue.service,
      };

  /// Get the message ID
  int getId() => switch (this) {
        _MessageTypeData(:final message) => message.id,
        _MessageTypeChunk(:final message) => message.id,
        _MessageTypeService(:final message) => message.id,
      };

  /// Message id delegated to the wrapped message.
  @override
  int get id => getId();

  /// JSON view of this message, equivalent to [toJson].
  @override
  Map<String, dynamic> get json => toJson();

  /// Get as MessageData if this is a data message
  MessageData? asData() => switch (this) {
        _MessageTypeData(:final message) => message,
        _ => null,
      };

  /// Get as ChunkMessage if this is a chunk message
  ChunkMessage? asChunk() => switch (this) {
        _MessageTypeChunk(:final message) => message,
        _ => null,
      };

  /// Get as ServiceMessage if this is a service message
  ServiceMessage? asService() => switch (this) {
        _MessageTypeService(:final message) => message,
        _ => null,
      };

  /// Serializes the wrapped message to JSON, tagging it with its type.
  // MANUAL SERIALIZATION: Sealed class dispatch
  @override
  Map<String, dynamic> toJson({bool includePrivate = false}) => switch (this) {
        _MessageTypeData(:final message) => {
          'type': 'data',
          'message': message.toJson(),
        },
        _MessageTypeChunk(:final message) => {
          'type': 'chunk',
          'message': message.toJson(),
        },
        _MessageTypeService(:final message) => {
          'type': 'service',
          'message': message.toJson(),
        },
      };
}
