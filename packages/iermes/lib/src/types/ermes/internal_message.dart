part of 'messages.dart';

/// Internal message wrapper with type information
class InternalMessage implements IErmesSerializable {
  /// Creates an internal wrapper pairing a message with its type tag.
  const InternalMessage({
    required this.message,
    required this.type,
  });

  /// Decodes the RFC 7.2 inner payload `{type, message}`; [type] is derived
  /// from the decoded message, there is no outer wrapper on the wire.
  factory InternalMessage.fromJson(Map<String, dynamic> json) {
    final message = MessageType.fromJson(json);
    return InternalMessage(message: message, type: message.getType());
  }

  /// The actual message content
  final MessageType message;

  /// Type of message
  final MessageValue type;

  /// Returns a copy of this wrapper with the given fields replaced.
  InternalMessage copyWith({
    MessageType? message,
    MessageValue? type,
  }) =>
      InternalMessage(
        message: message ?? this.message,
        type: type ?? this.type,
      );

  /// Serializes to the RFC 7.2 inner payload: exactly [message]'s
  /// `{type, message}` object, with no outer wrapper.
  @override
  Map<String, dynamic> toJson() => message.toJson();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InternalMessage &&
          runtimeType == other.runtimeType &&
          message == other.message &&
          type == other.type;

  @override
  int get hashCode => Object.hash(message, type);

  @override
  String toString() =>
      'InternalMessage(message: $message, type: $type)';
}
