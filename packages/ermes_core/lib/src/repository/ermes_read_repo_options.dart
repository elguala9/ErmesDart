import 'package:iermes/iermes.dart';

import '../service/ermes_sequence_sync.dart';
import 'ermes_read_repo_gone.dart';

/// Cache used to deduplicate incoming messages by their integrity hash.
typedef ErmesDeduplicationCache = IGenericCachingRepository<String, bool>;

/// Configuration for `ErmesReadRepo`.
class ErmesReadRepoOptions {
  /// Creates read-repository options with optional buffer/size limits and
  /// processing callbacks.
  const ErmesReadRepoOptions({
    this.maxBufferSize,
    this.maxMessageSize,
    this.callbackOnDataArrived,
    this.callbackOnMessageProcessed,
    this.versionNegotiation,
    this.chunkGroups,
    this.sequenceSync,
  });

  /// Maximum number of buffered not-yet-read messages.
  final int? maxBufferSize;
  /// Maximum allowed reassembled message size.
  final int? maxMessageSize;
  /// Callback invoked when application data arrives.
  final CallbackOnDataArrived? callbackOnDataArrived;
  /// Callback awaited after each message is processed.
  final Future<void> Function()? callbackOnMessageProcessed;
  /// Version negotiation gating inbound envelopes (RFC 7.1); null disables
  /// negotiation for this connection.
  final IErmesVersionNegotiation? versionNegotiation;
  /// Reassembly groups to continue across reconnects (RFC 5); null starts
  /// an empty set.
  final ErmesChunkGroups? chunkGroups;
  /// Detects a new counterpart id sequence (RFC 5); null disables it.
  final ErmesSequenceSync? sequenceSync;
}
