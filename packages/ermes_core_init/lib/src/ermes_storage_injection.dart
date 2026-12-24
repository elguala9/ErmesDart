import 'package:ermes_storage/ermes_storage.dart';
import 'package:singleton_manager/singleton_manager.dart';

/// Registers the message-root and message-type storage/caching handlers.
///
/// `ErmesSendRepo` and `ErmesReadRepo` resolve these at `openConnection` time
/// through `ermes_core`'s `getErmesStorageAndCachingMessagesHandlerBase*`
/// accessors.
///
/// Idempotent: each handler is only registered when absent, so it is safe to
/// call from both test setup and [ErmesInjector] without clobbering an instance
/// a test already put in place.
void registerErmesStorageHandlers({String key = 'default'}) {
  registerIfAbsent<ErmesStorageAndCachingMessagesHandlerBaseMessageRoot>(
    key: key,
    create: ErmesStorageAndCachingMessagesHandlerBaseMessageRoot.new,
  );
  registerIfAbsent<ErmesStorageAndCachingMessagesHandlerBaseMessageType>(
    key: key,
    create: ErmesStorageAndCachingMessagesHandlerBaseMessageType.new,
  );
}

/// Registers the instance produced by [create] under [key] unless one of the
/// same type is already present.
void registerIfAbsent<T extends Object>({
  required String key,
  required T Function() create,
}) {
  final registry = RegistryManager.instance;
  if (registry.getInstanceNullable<T>(key: key) == null) {
    registry.setInstance<T>(create(), key: key);
  }
}
