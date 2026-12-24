import 'package:iermes/iermes.dart';

import '../support/ermes_defaults.dart';
import '../support/storage_singletons.dart';
import 'ermes_datagram_sizer.dart';

/// Single authority for the outbound `maxByte` limit: validates it against
/// [defaultMaxSize] and returns the raw chunk budget for [ErmesDatagramSizer].
/// Throws [ErmesValidationException] when [maxByte] exceeds [defaultMaxSize].
int sendChunkBudgetFor(int maxByte) {
  if (maxByte > defaultMaxSize) {
    throw ErmesValidationException(
      'maxByte cannot exceed $defaultMaxSize, got $maxByte',
    );
  }
  return (maxByte + maxHeader - sendChunkBudgetOffsetBytes)
      .clamp(1, ermesMaxDatagramBytes);
}

/// Persisted sent-envelope storage of the peer identified by [cipherKey].
IErmesStorageAndCachingMessages<MessageRootStorage> sendStorageRootFor(
  String cipherKey,
) => getErmesStorageAndCachingMessagesHandlerBaseMessageRoot()
    .forPeer(cipherKey)
    .messageRoot;
