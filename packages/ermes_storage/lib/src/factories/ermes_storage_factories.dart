import 'package:iermes/iermes.dart';
import 'package:work_db/work_db.dart';

import '../ermes_storage_defaults.dart';
import '../storage_implementation/ermes_storage_repository.dart';
import '../storage_implementation/ermes_storage_service.dart';

/// Creates a storage repository for the given database and collection.
IErmesStorageRepository<T> createErmesStorageRepository<T extends StorageType>(
  IWorkDb db, {
  String collection = ErmesStorageDefaults.messagesCollection,
  T Function(Map<String, dynamic>)? fromJsonFactory,
}) => ErmesStorageRepository<T>(db, collection, fromJsonFactory);

/// Creates a storage service over the given repository.
IErmesStorageService<T> createErmesStorageService<T extends StorageType>(
  IErmesStorageRepository<T> repo,
) => ErmesStorageService<T>(repo);
