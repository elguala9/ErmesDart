import 'package:iermes/iermes.dart';

/// Service that manages the storage of messages.
///
/// Note: the DB stores documents of type DataJson & { _id: String }.
class ErmesStorageService<DataJson extends StorageType>
    extends IErmesStorageService<DataJson> {
  /// Creates a storage service delegating to the given repository.
  ErmesStorageService(this._repo);

  final IErmesStorageRepository<DataJson> _repo;

  /// Stores [data] in the underlying repository.
  @override
  Future<void> store(DataJson data) => _repo.store(data);

  /// Retrieves the item for [id].
  @override
  Future<DataJson?> retrieve(IdType id) => _repo.retrieve(id);

  /// Deletes the item for [id].
  @override
  Future<bool> delete(IdType id) => _repo.delete(id);

  /// Clears all stored items.
  @override
  Future<void> clear() => _repo.clear();

  /// Returns the number of stored items.
  @override
  int numberOfElements() => _repo.numberOfElements();

  /// Returns the IDs of all stored items.
  @override
  Future<List<IdType>> listOfIds() => _repo.listOfIds();

  /// Releases the service and destroys the underlying repository.
  @override
  Future<void> destroy() => _repo.destroy();
}
