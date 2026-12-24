
import 'package:iermes/iermes.dart';
import 'package:work_db/work_db.dart';

import '../storage/id_handler_storage_repository.dart';
import '../storage/id_handler_storage_service.dart';

/// Factory for creating ID handler storage components
class IdHandlerStorageFactory {
  /// Private constructor to prevent instantiation of this static factory.
  IdHandlerStorageFactory._();

  /// Create a complete ID handler storage system with default in-memory work_db
  static IIdHandlerStorageService createDefault() =>
      IdHandlerStorageService.inMemory();

  /// Create an ID handler storage system with a custom [IWorkDbSync] instance
  static IIdHandlerStorageService createWithDb(IWorkDbSync db,
          [String collection = _defaultCollection]) =>
      IdHandlerStorageService(
        IdHandlerStorageRepository.fromDb(db, collection),
      );

  /// Default collection name used to store ID handler state.
  static const String _defaultCollection = 'id_handler';
}
