import 'package:iermes/iermes.dart';

/// In-memory repository with a maximum capacity and a FIFO/LIFO eviction policy.
class ErmesCachingRepository<D extends StorageType>
    extends IErmesCachingRepository<D> {
  /// Creates a caching repository holding at most [maxBuffer] elements.
  ErmesCachingRepository(this.maxBuffer);
  final Map<IdType, D> _buffer = {};

  /// Maximum number of elements retained before the oldest is evicted.
  final int maxBuffer;

  /// Stores [data], updating an existing entry and evicting the oldest if full.
  @override
  Future<void> store(D data) async {
    final id = data.id;

    // If the element already exists, remove it so it is re-inserted (update).
    _buffer.remove(id);
    _buffer[id] = data;

    // If the capacity is exceeded, evict the oldest element.
    if (numberOfElements() > maxBuffer) {
      final oldestKey = _buffer.keys.first;
      _buffer.remove(oldestKey);
    }
  }

  /// Returns the cached element for [id], or null if absent.
  @override
  Future<D?> retrieve(IdType id) async => _buffer[id];

  /// Removes the element for [id], returning true if one was present.
  @override
  Future<bool> delete(IdType id) async => _buffer.remove(id) != null;

  /// Removes all cached elements.
  @override
  Future<void> clear() async {
    _buffer.clear();
  }

  /// Returns the number of cached elements.
  @override
  int numberOfElements() => _buffer.length;

  /// Returns the IDs of all cached elements.
  @override
  Future<List<IdType>> listOfIds() async => _buffer.keys.toList();

  /// Releases the repository, clearing all cached elements.
  @override
  Future<void> destroy() async {
    await clear();
  }
}
