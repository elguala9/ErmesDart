import 'dart:math';

import 'package:iermes/iermes.dart';
import 'package:work_db/work_db.dart';

import '../ermes_storage_defaults.dart';

/// Generic repository for persistent storage backed by work_db.

class ErmesStorageRepository<DataJson extends StorageType>
    extends IErmesStorageRepository<DataJson> {
  /// Creates a repository over [db] for the given [collection], optionally with
  /// a deserialization factory and an encryption service for data at rest.
  ErmesStorageRepository(
    IWorkDb db, [
    String collection = defaultCollection,
    DataJson Function(Map<String, dynamic>)? fromJsonFactory,
    IStorageEncryptionService? encryptionService,
  ]) : _collection = collection,
       _fromJsonFactory = fromJsonFactory,
       _encryptionService = encryptionService,
       _db = db;

  /// Default collection name used when none is provided.
  static const String defaultCollection =
      ErmesStorageDefaults.messagesCollection;

  final IWorkDb _db;
  int _numberOfElements = 0;
  final String _collection;
  final DataJson Function(Map<String, dynamic>)? _fromJsonFactory;
  final IStorageEncryptionService? _encryptionService;

  /// Serializes concurrent store operations to preserve ordering.
  Future<void> _storeQueue = Future.value();

  /// Stores [data], serializing the write behind any in-flight store.
  @override
  Future<void> store(DataJson data) {
    final write = _storeQueue.then((_) => _storeInternal(data));
    // Keep the queue alive after a failed write; the error still reaches the
    // caller through [write].
    _storeQueue = write.catchError((_) {});
    return write;
  }

  /// Performs the actual persistence, applying encryption and tracking count.
  Future<void> _storeInternal(DataJson data) async {
    final id = data.id;

    var serializedData = data.json;
    if (_encryptionService != null) {
      serializedData = _encryptionService.encrypt(serializedData);
    }

    final itemId = ItemId(id: id.toString(), collection: _collection);
    final existingItem = await _db.retrieve(itemId);
    final isNewItem = existingItem == null;

    await _db.createOrUpdate(
      ItemWithId(
        id: id.toString(),
        collection: _collection,
        item: serializedData,
      ),
    );

    if (isNewItem) {
      _numberOfElements++;
    }
  }

  /// Retrieves and deserializes the item for [id], decrypting if configured.
  @override
  Future<DataJson?> retrieve(IdType id) async {
    final result = await _db.retrieve(
      ItemId(id: id.toString(), collection: _collection),
    );

    if (result != null) {
      var deserializedData = Map<String, dynamic>.from(result.item);
      if (_encryptionService != null) {
        deserializedData = _encryptionService.decrypt(deserializedData);
      }
      final fromJsonFactory = _fromJsonFactory;
      if (fromJsonFactory == null) {
        throw ErmesStorageException(
          'No fromJsonFactory supplied for collection $_collection',
        );
      }
      return fromJsonFactory(deserializedData);
    }
    return null;
  }

  /// Deletes the item for [id], updating the element count if it existed.
  @override
  Future<bool> delete(IdType id) async {
    final itemId = ItemId(id: id.toString(), collection: _collection);
    final existingItem = await _db.retrieve(itemId);

    if (existingItem != null) {
      await _db.delete(itemId);
      _numberOfElements = max(0, _numberOfElements - 1);
      return true;
    }
    return false;
  }

  /// Removes all items in the collection and resets the element count.
  @override
  Future<void> clear() async {
    await _db.deleteCollection(_collection);
    _numberOfElements = 0;
  }

  /// Returns the number of stored elements.
  @override
  int numberOfElements() => _numberOfElements;

  /// Returns the IDs of all stored items, parsed as integers.
  @override
  Future<List<IdType>> listOfIds() async {
    final itemIds = await _db.getItemsInCollection(_collection);
    return itemIds.map(_parseId).toList();
  }

  /// Parses a stored item key as an integer id, throwing when not numeric.
  IdType _parseId(String key) {
    final parsed = int.tryParse(key);
    if (parsed == null) {
      throw ErmesStorageException('Stored item key "$key" is not a numeric id');
    }
    return parsed;
  }

  /// Clears the entire database and resets the element count.
  @override
  Future<void> destroy() async {
    await _db.clearDatabase();
    _numberOfElements = 0;
  }
}
