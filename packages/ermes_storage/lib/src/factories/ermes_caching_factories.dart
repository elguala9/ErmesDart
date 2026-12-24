import 'package:iermes/iermes.dart';

import '../caching_implementation/ermes_caching_repository.dart';
import '../caching_implementation/ermes_caching_service.dart';
import '../ermes_storage_defaults.dart';

/// Creates a caching repository with the given maximum buffer size.
IErmesCachingRepository<T> createErmesCachingRepository<T extends StorageType>([
  int maxBuffer = ErmesStorageDefaults.genericMaxBuffer,
]) => ErmesCachingRepository<T>(maxBuffer);

/// Creates a caching service over the given repository, or over a default
/// repository when none is provided.
IErmesCachingService<T> createErmesCachingService<T extends StorageType>([
  IErmesCachingRepository<T>? repo,
  int maxBuffer = ErmesStorageDefaults.genericMaxBuffer,
]) {
  final repository = repo ?? createErmesCachingRepository<T>(maxBuffer);
  return ErmesCachingService<T>(repository);
}
