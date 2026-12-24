import 'package:iermes/iermes.dart';

import '../support/exceptions.dart';
import 'byte_helpers.dart';

export 'byte_helpers.dart';

/// Class used to handle chunk assembly
class ChunkHandler {
  /// Creates a handler for a chunked message identified by [_id].
  ///
  /// [roof] is the total expected number of chunks (must be positive).
  /// [maxTotalSize] optionally caps the cumulative size of received data.
  ChunkHandler(this._id, int roof, {int? maxTotalSize})
    : _roof = (roof > 0)
        ? roof
        : throw ErmesValidationException(
            'roof must be positive, got: $roof',
          ),
      _maxTotalSize = maxTotalSize;

  /// Identifier of the chunked message being assembled.
  final IdChunkType _id;

  /// Total number of chunks expected for a complete message.
  final int _roof;

  /// Optional maximum cumulative size (bytes) of assembled data.
  final int? _maxTotalSize;

  /// Running total of bytes received so far.
  int _currentTotalSize = 0;

  /// Received chunks keyed by their index.
  final Map<IdType, TypeOfData> _chunks = {};

  /// Whether all expected chunks have been received.
  bool _isCompleted = false;

  /// Returns the identifier of the chunked message.
  IdChunkType getId() => _id;

  /// Number of distinct chunks received so far.
  int get receivedCount => _chunks.length;

  /// Adds a chunk to the handler
  /// Returns the complete data if this is the last chunk, otherwise null
  TypeOfData? addChunk(ChunkMessage chunk) {
    if (chunk.index < 0 || chunk.index >= _roof) {
      throw ErmesValidationException(
        'Chunk index ${chunk.index} out of range [0, $_roof)',
      );
    }
    if (_chunks.containsKey(chunk.index)) {
      return null;
    }

    if (_maxTotalSize != null &&
        _currentTotalSize + chunk.data.length > _maxTotalSize) {
      throw CoreException(
        'Total chunk data exceeds max size of $_maxTotalSize',
      );
    }

    _chunks[chunk.index] = chunk.data;
    _currentTotalSize += chunk.data.length;

    if (_roof == _chunks.length) {
      _isCompleted = true;
      return _handleLastChunk();
    }

    return null;
  }

  /// Builds the final message once the last chunk arrives, throwing if any
  /// chunk is still missing.
  TypeOfData _handleLastChunk() {
    final message = createData();
    if (message == null) {
      throw CoreException('Chunks are missing');
    }
    return message;
  }

  /// Creates the original message by merging the chunks
  /// Returns null if not all chunks have been received
  TypeOfData? createData() {
    if (!_isCompleted) {
      return null;
    }
    final sorted = _chunks.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return composeUint8Array(sorted.map((e) => e.value).toList());
  }

  /// Returns the indices of missing chunks
  List<int> getMissingChunkIndices() =>
      getMissingIndices(_chunks.keys.toList(), _roof);
}
