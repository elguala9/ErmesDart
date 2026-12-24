part of 'messages.dart';

/// Chunk message for large data transfers
@JsonSerializable()
class ChunkMessage implements MessageWithId, IErmesSerializable {
  /// Creates a chunk belonging to a larger fragmented message.
  const ChunkMessage({
    required this.id,
    required this.data,
    required this.refId,
    required this.index,
    required this.roof,
  });

  /// Builds a [ChunkMessage] from its JSON representation.
  factory ChunkMessage.fromJson(
    Map<String, dynamic> json,
  ) =>
      _$ChunkMessageFromJson(json);

  /// Unique message identifier.
  @override
  final int id;

  /// Raw payload bytes for this chunk.
  @JsonKey(
    fromJson: _uint8ListFromJson,
    toJson: _uint8ListToJson,
  )
  final Uint8List data;
  /// Reference id linking all chunks of the same original message.
  final String refId;
  /// Position of this chunk within the sequence.
  final int index;
  /// Total number of chunks in the sequence.
  final int roof;

  /// Returns a copy of this chunk with the given fields replaced.
  ChunkMessage copyWith({
    int? id,
    Uint8List? data,
    String? refId,
    int? index,
    int? roof,
  }) =>
      ChunkMessage(
        id: id ?? this.id,
        data: data ?? this.data,
        refId: refId ?? this.refId,
        index: index ?? this.index,
        roof: roof ?? this.roof,
      );

  /// Serializes this chunk to its JSON representation.
  @override
  Map<String, dynamic> toJson() => _$ChunkMessageToJson(this);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChunkMessage &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          data == other.data &&
          refId == other.refId &&
          index == other.index &&
          roof == other.roof;

  @override
  int get hashCode => Object.hash(id, data, refId, index, roof);

  @override
  String toString() =>
      'ChunkMessage(id: $id, data: $data, refId: $refId, '
      'index: $index, roof: $roof)';
}
