/// Default values shared by the storage and caching factories and classes.
class ErmesStorageDefaults {
  const ErmesStorageDefaults._();

  /// Default collection name for stored messages.
  static const String messagesCollection = 'ermes_messages';

  /// Default maximum number of elements kept in a message cache.
  static const int maxCachedElements = 100;

  /// Default maximum number of elements kept in a generic cache.
  static const int genericMaxBuffer = 1000;
}
