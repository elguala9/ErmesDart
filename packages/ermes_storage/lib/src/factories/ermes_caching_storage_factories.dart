import 'package:iermes/iermes.dart';
import 'package:work_db/work_db.dart';

import '../ermes_storage_and_caching.dart';
import '../ermes_storage_defaults.dart';
import 'ermes_caching_factories.dart';
import 'ermes_storage_factories.dart';

/// Creates a combined storage and caching system.
IErmesStorageAndCaching<T> createErmesStorageAndCaching<T extends StorageType>(
  IWorkDb db, {
  String collection = ErmesStorageDefaults.messagesCollection,
  int maxNumberOfElementCached = ErmesStorageDefaults.maxCachedElements,
  CachingMode cachingMode = CachingMode.fifo,
}) {
  // Create the storage repository and service.
  final storageRepo = createErmesStorageRepository<T>(
    db,
    collection: collection,
  );
  final storageService = createErmesStorageService(storageRepo);

  // Create the caching repository and service.
  final cachingService = createErmesCachingService<T>(
    createErmesCachingRepository<T>(maxNumberOfElementCached),
  );

  // Create and return the combined storage and caching system.
  return ErmesStorageAndCaching<T>(
    storageService,
    cachingService,
    maxNumberOfElementCached: maxNumberOfElementCached,
    cachingMode: cachingMode,
  );
}
