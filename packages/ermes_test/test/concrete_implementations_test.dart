import 'src/concrete_implementations/cipher/cipher_factories_test.dart';
import 'src/concrete_implementations/cipher/directional_keys_test.dart';
import 'src/concrete_implementations/cipher/ecdh_key_exchange_test.dart';
import 'src/concrete_implementations/cipher/ecdh_secure_key_pair_test.dart';
import 'src/concrete_implementations/cipher/ermes_cipher_exceptions_test.dart';
import 'src/concrete_implementations/cipher/ermes_kdf_test.dart';
import 'src/concrete_implementations/cipher/ermes_peer_cipher_impl_test.dart';
import 'src/concrete_implementations/cipher/secure_random_bytes_test.dart';
import 'src/concrete_implementations/cipher/shared_secret_rekey_test.dart';
import 'src/concrete_implementations/cipher/two_peer_cipher_exchange_test.dart';
import 'src/concrete_implementations/core/cipher/ermes_datagram_size_test.dart';
import 'src/concrete_implementations/core/cipher/ermes_encryption_decryption_test.dart';
import 'src/concrete_implementations/core/cipher/ermes_key_message_bounds_test.dart';
import 'src/concrete_implementations/core/ermes_gone_message_test.dart';
import 'src/concrete_implementations/core/ermes_id_no_reuse_test.dart';
import 'src/concrete_implementations/core/orchestrator/ermes_orc_full_flow_test.dart';
import 'src/concrete_implementations/core/orchestrator/ermes_orc_test.dart';
import 'src/concrete_implementations/core/orchestrator/ermes_signal_last_seen_store_test.dart';
import 'src/concrete_implementations/core/orchestrator/ermes_signal_validator_test.dart';
import 'src/concrete_implementations/core/orchestrator/orc_connection_continuity_test.dart';
import 'src/concrete_implementations/core/orchestrator/orc_dual_stack_ids_test.dart';
import 'src/concrete_implementations/core/orchestrator/orc_dual_stack_test.dart';
import 'src/concrete_implementations/core/orchestrator/orc_dual_stack_units_test.dart';
import 'src/concrete_implementations/core/orchestrator/orc_loss_recovery_test.dart';
import 'src/concrete_implementations/core/orchestrator/orc_open_connection_optional_test.dart';
import 'src/concrete_implementations/core/orchestrator/orc_peer_info_from_signal_test.dart';
import 'src/concrete_implementations/core/orchestrator/orc_peer_signal_waiter_test.dart';
import 'src/concrete_implementations/core/orchestrator/orc_publish_refresh_signal_test.dart';
import 'src/concrete_implementations/core/orchestrator/orc_signal_cipher_applier_test.dart';
import 'src/concrete_implementations/core/orchestrator/orc_signal_republish_wiring_test.dart';
import 'src/concrete_implementations/core/orchestrator/orc_symmetric_nat_detector_test.dart';
import 'src/concrete_implementations/core/peer_connection/ermes_connections_handler_test.dart';
import 'src/concrete_implementations/core/peer_connection/ermes_peer_rotation_count_test.dart';
import 'src/concrete_implementations/core/peer_connection/ermes_peer_test.dart';
import 'src/concrete_implementations/core/peer_connection/ermes_redial_test.dart';
import 'src/concrete_implementations/core/peer_connection/fresh_socket_stun_test.dart';
import 'src/concrete_implementations/core/peer_connection/stun_binding_wire_test.dart';
import 'src/concrete_implementations/core/protocol_parameters_test.dart';
import 'src/concrete_implementations/core/pubkey/ermes_pubkey_rotation_test.dart';
import 'src/concrete_implementations/core/pubkey/orc_republished_key_watcher_test.dart';
import 'src/concrete_implementations/core/serialization/ermes_decoder_drop_reasons_test.dart';
import 'src/concrete_implementations/core/serialization/ermes_deduplication_test.dart';
import 'src/concrete_implementations/core/serialization/ermes_envelope_presence_rule_test.dart';
import 'src/concrete_implementations/core/serialization/ermes_inner_payload_wire_shape_test.dart';
import 'src/concrete_implementations/core/serialization/ermes_message_root_codec_test.dart';
import 'src/concrete_implementations/core/serialization/protocol_version_test.dart';
import 'src/concrete_implementations/core/serialization/serialization_registry_test.dart';
import 'src/concrete_implementations/core/service/ermes_core_extended_test.dart';
import 'src/concrete_implementations/core/service/ermes_send_repo_bit_for_bit_test.dart';
import 'src/concrete_implementations/core/service/ermes_service_array_request_test.dart';
import 'src/concrete_implementations/core/service/ermes_service_features_test.dart';
import 'src/concrete_implementations/core/service/ermes_service_retransmission_test.dart';
import 'src/concrete_implementations/core/service/version/ermes_sequence_epoch_test.dart';
import 'src/concrete_implementations/core/service/version/ermes_version_negotiation_test.dart';
import 'src/concrete_implementations/core/service/version/ermes_version_negotiation_unit_test.dart';
import 'src/concrete_implementations/core/signaling/book/ermes_book_impl_test.dart';
import 'src/concrete_implementations/core/signaling/book/ermes_book_service_gap.dart';
import 'src/concrete_implementations/core/signaling/handler/ermes_handshake_test.dart';
import 'src/concrete_implementations/core/signaling/handler/ermes_signal_republisher_test.dart';
import 'src/concrete_implementations/core/signaling/handler/ermes_signaling_factory.dart';
import 'src/concrete_implementations/core/signaling/handler/ermes_signaling_handler_test.dart';
import 'src/concrete_implementations/core/signaling/handler/ermes_signaling_interfaces_test.dart';
import 'src/concrete_implementations/core/signaling/handler/ermes_signaling_reconnector_test.dart';
import 'src/concrete_implementations/core/signaling/handler/ermes_signaling_repository_test.dart';
import 'src/concrete_implementations/core/signaling/handler/signal_ermes_id_signaling_test.dart';
import 'src/concrete_implementations/core/signaling/server/ermes_signaling_server_author_test.dart';
import 'src/concrete_implementations/core/signaling/server/ermes_signaling_server_cache_fallback_test.dart';
import 'src/concrete_implementations/core/signaling/server/ermes_signaling_server_listeners_test.dart';
import 'src/concrete_implementations/core/signaling/server/ermes_signaling_server_malformed_test.dart';
import 'src/concrete_implementations/core/signaling/server/ermes_signaling_server_subscriptions_test.dart';
import 'src/concrete_implementations/core/support/connection_state_test.dart';
import 'src/concrete_implementations/core/support/ermes_factories_test.dart';
import 'src/concrete_implementations/core/support/ermes_id_validator_test.dart';
import 'src/concrete_implementations/core/support/ermes_utility_test.dart';
import 'src/concrete_implementations/core/support/processed_hash_window_test.dart';
import 'src/concrete_implementations/injection/injection_cipher_test.dart';
import 'src/concrete_implementations/injection/injection_id_handler_test.dart';
import 'src/concrete_implementations/injection/injection_message_control_test.dart';
import 'src/concrete_implementations/injection/injection_orc_ermes_test.dart';
import 'src/concrete_implementations/injection/injection_signaling_test.dart';
import 'src/concrete_implementations/injection/injection_storage_test.dart';
import 'src/concrete_implementations/storage/ermes_retention_eviction_test.dart';
import 'src/concrete_implementations/storage/storage_corruption_recovery_test.dart';
import 'src/concrete_implementations/storage/storage_encryption_at_rest_test.dart';
import 'src/concrete_implementations/storage/storage_persistence_test.dart';

Future<void> main() async {
  // Esegui test per le implementazioni concrete
  testErmesCipherExceptions();
  testErmesPeerCipherImplementation();
  testECDHKeyExchange();
  testCipherFactories();
  testTwoPeerCipherExchange();
  testSharedSecretRekey();
  testErmesKdf();
  testErmesProtocolParameters();
  testDirectionalKeys();
  testEcdhSecureKeyPair();
  testSecureRandomBytes();
  testErmesBookRepositoryImplementation();
  testErmesDeduplication();
  testEncryptionDecryption();
  testDatagramSize();
  testErmesPeer();
  testErmesPeerRotationCount();
  testErmesServiceRetransmission();
  testErmesServiceArrayRequest();
  testErmesGoneMessage();
  testErmesVersionNegotiation();
  testErmesSequenceEpoch();
  testErmesVersionNegotiationUnits();
  testSerializationRegistry();

  // Validation
  testErmesIdValidator();

  // Message root build/decode codec (encryption, integrity, dedup)
  testErmesMessageRootCodec();
  testErmesInnerPayloadWireShape();

  // Peer info extraction from signaling data
  testPeerInfoFromSignal();
  testDualStackUnits();
  testOrcDualStack();
  testOrcDualStackIds();
  testOrcConnectionContinuity();
  testOrcLossRecovery();
  testOrcSignalCipherApplier();
  testErmesPubKeyRotation();
  testOrcRepublishedKeyWatcher();
  testStaticSignalOpen();
  testSymmetricNatFailure();
  testOrcSymmetricNatDetector();
  testOrcSignalRepublishWiring();
  testOrchestratorSettingsInjection();
  testErmesSignalRepublisher();
  testOrcPeerSignalWaiter();
  testErmesSignalValidator();
  testErmesSignalLastSeenStore();
  testDecoderDropReasons();
  testKeyMessageBounds();
  testProtocolVersion();
  testErmesEnvelopePresenceRule();
  testErmesIdNoReuse();
  testProcessedHashWindow();

  // OrcErmes and Connections
  testOrcErmes();
  testOrcErmesFullFlow();
  testPublishSignal();
  testRefreshSocket();
  testOrcErmesRedial();
  testOrcErmesSelfDial();
  testErmesConnectionsHandler();

  // Utility tests
  testObservableQueue();
  testChunkHandler();
  testComposeUint8Array();
  testGetMissingIndices();
  testHashUtils();
  testUtilityFunctions();

  // Model tests
  testConnectionState();

  // Factory tests
  testErmesFactories();

  // Handshake tests
  testErmesHandshake();

  // Signaling factory tests
  testErmesSignalingFactories();

  // Book service gap tests
  testErmesBookServiceGaps();

  // Signaling handler tests
  testErmesSignalingHandler();

  // Signaling interfaces contract tests
  testErmesSignalingInterfaces();
  testSignalErmesIdSignaling();

  // Signaling repository tests
  testErmesSignalingRepository();

  // Signaling reconnector, listeners, subscriptions, STUN discovery
  testErmesSignalingReconnector();
  testErmesSignalingServerListeners();
  testErmesSignalingServerMalformed();
  testErmesSignalingServerAuthor();
  testErmesSignalingServerCacheFallback();
  testErmesSignalingServerSubscriptions();
  testFreshSocketStun();
  testStunBindingWire();

  // Core extended tests (ErmesFactory, ShspSocket, OrcErmesAdvancedFactory)
  testErmesCoreExtended();

  // Service features (sendNewKey, sendAgain, listener management)
  testErmesServiceFeatures();
  testErmesSendRepoBitForBit();

  // Storage: persistence, encryption at rest, corruption / recovery
  testStoragePersistence();
  testErmesRetentionEviction();
  testStorageEncryptionAtRest();
  testStorageCorruptionRecovery();

  // Dependency-injection tests
  testInjectionStorage();
  testInjectionMessageControl();
  await testInjectionCipher();
  testInjectionIdHandler();
  testInjectionSignaling();

  // OrcErmes composition-root tests
  testInjectionOrcErmes();
}
