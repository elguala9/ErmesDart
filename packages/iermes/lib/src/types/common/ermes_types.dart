

import '../ermes/ermes.dart';

// Re-export everything from submodules for backward compatibility
export '../converters/converters.dart';
export '../ermes/ermes.dart';
export '../service/service.dart';

// Type aliases for Ermes-specific message types

/// Root message type for Ermes with String integrity check
typedef MessageRootErmes = MessageRoot;

/// Data message type for Ermes
typedef MessageDataErmes = MessageData;

/// Internal message type for Ermes
typedef MessageInternalErmes = InternalMessage;

/// Chunk message type for Ermes
typedef MessageChunkErmes = ChunkMessage;
