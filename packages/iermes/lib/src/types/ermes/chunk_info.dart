part of 'messages.dart';

/// Information about a chunk in a sequence
@JsonSerializable()
class ChunkInfo implements IErmesSerializable {
  /// Creates chunk metadata identifying a chunk and its received indexes.
  const ChunkInfo({
    required this.chunkId,
    this.index,
  });

  /// Builds a [ChunkInfo] from its JSON representation.
  factory ChunkInfo.fromJson(
    Map<String, dynamic> json,
  ) =>
      _$ChunkInfoFromJson(json);

  /// Identifier of the chunk sequence.
  final int chunkId;
  /// Indexes of the chunks referenced, when applicable.
  final List<int>? index;

  /// Returns a copy of this chunk info with the given fields replaced.
  ChunkInfo copyWith({
    int? chunkId,
    List<int>? index,
  }) =>
      ChunkInfo(
        chunkId: chunkId ?? this.chunkId,
        index: index ?? this.index,
      );

  /// Serializes this chunk info to its JSON representation.
  @override
  Map<String, dynamic> toJson() => _$ChunkInfoToJson(this);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChunkInfo &&
          runtimeType == other.runtimeType &&
          chunkId == other.chunkId &&
          index == other.index;

  @override
  int get hashCode => Object.hash(chunkId, index);

  @override
  String toString() =>
      'ChunkInfo(chunkId: $chunkId, index: $index)';
}
