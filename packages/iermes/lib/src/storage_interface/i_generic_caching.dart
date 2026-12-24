import 'i_keyed_store.dart';

abstract class IGenericCachingRepository<TId, TData>
    implements IKeyedStore<TId, TData> {
  Future<void> store(TId id, TData data);
}

abstract class IGenericCachingService<TId, TData>
    implements IGenericCachingRepository<TId, TData> {}
