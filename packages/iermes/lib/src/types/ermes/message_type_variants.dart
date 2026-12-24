part of 'message_type.dart';

/// Concrete [MessageType] variant wrapping a [MessageData].
class _MessageTypeData extends MessageType {
  const _MessageTypeData(this.message);
  /// The wrapped data message.
  final MessageData message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _MessageTypeData &&
          runtimeType == other.runtimeType &&
          message == other.message;

  @override
  int get hashCode => Object.hash(runtimeType, message);

  @override
  String toString() => 'MessageType.data($message)';
}

/// Concrete [MessageType] variant wrapping a [ChunkMessage].
class _MessageTypeChunk extends MessageType {
  const _MessageTypeChunk(this.message);
  /// The wrapped chunk message.
  final ChunkMessage message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _MessageTypeChunk &&
          runtimeType == other.runtimeType &&
          message == other.message;

  @override
  int get hashCode => Object.hash(runtimeType, message);

  @override
  String toString() => 'MessageType.chunk($message)';
}

/// Concrete [MessageType] variant wrapping a [ServiceMessage].
class _MessageTypeService extends MessageType {
  const _MessageTypeService(this.message);
  /// The wrapped service message.
  final ServiceMessage message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _MessageTypeService &&
          runtimeType == other.runtimeType &&
          message == other.message;

  @override
  int get hashCode => Object.hash(runtimeType, message);

  @override
  String toString() => 'MessageType.service($message)';
}
