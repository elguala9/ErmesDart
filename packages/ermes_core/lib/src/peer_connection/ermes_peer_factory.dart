import 'package:iermes/iermes.dart';
import 'package:stun_shsp/stun_shsp.dart';

import '../repository/ermes_read_repo_gone.dart';
import '../repository/ermes_repository_factory.dart';
import '../service/ermes_sequence_epoch.dart';
import '../service/ermes_service_factory.dart';
import '../service/ermes_service_versioning.dart';
import '../support/ermes_defaults.dart';
import 'ermes_peer.dart';

/// Configuration object for creating ErmesPeer instances
///
/// Aggregates all parameters needed to instantiate and configure a peer
/// connection, including transport, service options, and storage.

class ErmesPeerConfig {
  /// Creates a configuration for ErmesPeer
  const ErmesPeerConfig({
    required this.remotePeerId,
    required this.socket,
    required this.signalingHandler,
    required this.ermesBookService,
    required this.idHandler,
    this.storageAndCaching,
    this.messageControlService,
    this.missingMessagesCheckIntervalMs,
    this.timeoutMs = defaultConnectionTimeoutMs,
    this.maxBufferSize,
    this.maxMessageSize,
    this.enableEncryption = true,
    this.versionNegotiation = const ErmesVersionNegotiationOptions(),
    this.chunkGroups,
    this.sequenceEpoch,
  });

  /// Account ID of the remote peer
  final IdAccountType remotePeerId;

  /// Socket for low-level communication
  final IShspSocket socket;

  /// Handler for SHSP signaling protocol
  final IErmesSignalingHandler<ShspPeer> signalingHandler;

  /// Service to retrieve peer information
  final IErmesBookService<Object> ermesBookService;

  /// Service for ID generation and tracking
  final IIdHandlerService idHandler;

  /// Optional storage and caching service for both ErmesService and
  /// ErmesPeer offline queue
  final IErmesStorageAndCaching<MessageType>? storageAndCaching;

  /// Optional service for missing message control
  final IErmesMessageControlService? messageControlService;

  /// Interval (ms) for periodic missing message checks
  final int? missingMessagesCheckIntervalMs;

  /// Connection timeout in milliseconds (default: defaultConnectionTimeoutMs)
  final int timeoutMs;

  /// Maximum buffer size for message assembly (default: 100)
  final int? maxBufferSize;

  /// Maximum individual message size in bytes (default: 65KB)
  final int? maxMessageSize;

  /// Enable encryption for peer communication (default: true)
  final bool enableEncryption;

  /// RFC 7.1 version negotiation, on by default (the advert is mandatory);
  /// only an explicit null disables it.
  final ErmesVersionNegotiationOptions? versionNegotiation;

  /// Reassembly groups kept across reconnects (RFC 5); null starts empty.
  final ErmesChunkGroups? chunkGroups;

  /// Id sequence epochs kept across reconnects (RFC 5); null starts new.
  final ErmesSequenceEpoch? sequenceEpoch;
}

/// Factory for creating and configuring ErmesPeer instances
///
/// Orchestrates the creation of all required components:
/// - ErmesRepository for transport
/// - ErmesService for messaging protocol
/// - ErmesConnection for connection management
/// - ErmesPeer facade for user-facing API

class ErmesPeerFactory {
  /// Private constructor to prevent instantiation.
  ErmesPeerFactory._();

  /// Creates a fully configured ErmesPeer instance
  ///
  /// Internally:
  /// 1. Creates ErmesRepository via ErmesRepositoryFactory.create()
  /// 2. Creates ErmesService via ErmesServiceFactory.createService()
  /// 3. Creates ErmesConnection wrapping the service and repository
  /// 4. Returns ErmesPeer facade aggregating the above components
  ///
  /// [config] Configuration object with all required parameters
  ///
  /// Returns: A configured ErmesPeer instance ready for use
  
  static ErmesPeer create(ErmesPeerConfig config) {
    // Step 1: Create the transport repository
    final repository = ErmesRepositoryFactory.create(
      remotePeerId: config.remotePeerId,
      socket: config.socket,
      signalHandler: config.signalingHandler,
      ermesBookService: config.ermesBookService,
      timeoutMs: config.timeoutMs,
    );

    // Step 2: Create the messaging service
    final service = ErmesServiceFactory.createService(
      config.maxBufferSize,
      config.maxMessageSize,
      repository,
      config.idHandler,
      null, // callbackOnDataArrived - will be registered on demand
      config.storageAndCaching,
      config.messageControlService,
      config.missingMessagesCheckIntervalMs,
      versionNegotiation: config.versionNegotiation,
      chunkGroups: config.chunkGroups,
      sequenceEpoch: config.sequenceEpoch,
    );

    // Step 3: Create and return the peer facade
    return ErmesPeer.create(
      service: service,
      remotePeerId: config.remotePeerId,
      enableEncryption: config.enableEncryption,
    );
  }
}
