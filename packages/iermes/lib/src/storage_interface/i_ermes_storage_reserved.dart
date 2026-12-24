import '../../iermes.dart';

/// Reserved interface for storage and caching operations
///
/// This interface provides the base operations for storing and retrieving
/// messages, avoiding code duplication between storage and caching
/// implementations. The lookup, delete, count and clear operations are
/// inherited from [IKeyedStore]; only the message-keyed `store` is declared
/// here.
abstract class IErmesStorageAndCachingReserved<DataJson>
    implements IKeyedStore<IdType, DataJson> {
  /// Store a message
  ///
  /// [data] The message to store
  Future<void> store(DataJson data);
}
