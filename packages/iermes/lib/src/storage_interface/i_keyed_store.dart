/// Base contract shared by keyed storage and caching interfaces.
///
/// Holds the operations that do not depend on how an element is written
/// (store signatures differ between implementations). Storage and caching
/// interfaces extend it and add their own `store` shape.
abstract class IKeyedStore<TId, TData> {
  /// Retrieve an element by its ID
  ///
  /// Returns the element if found, null otherwise
  Future<TData?> retrieve(TId id);

  /// Delete an element by its ID
  ///
  /// Returns true if an element existed and was removed, false otherwise
  Future<bool> delete(TId id);

  /// Clear all stored elements
  Future<void> clear();

  /// Get the number of stored elements
  ///
  /// Returns the count of elements in storage
  int numberOfElements();

  /// Get a list of all stored element IDs
  ///
  /// Returns a list of all IDs in storage
  Future<List<TId>> listOfIds();

  /// Destroy the storage and free all resources
  Future<void> destroy();
}
