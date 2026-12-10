import 'ermes_signaling_server.dart';

/// Factory for creating ErmesSignalingServer instances
///
/// This factory creates signaling server instances that implement
/// the IErmesSignalingServer interface, encapsulating Nostr signaling
/// details so callers only need ermes_signaling.

class ErmesSignalingServerFactory {
  ErmesSignalingServerFactory._();

  /// Creates a signaling server from Nostr key strings.
  ///
  /// [pubkey] The Nostr public key hex
  /// [privkey] The Nostr private key hex
  /// [relayUrls] List of relay WebSocket URLs
  /// The IdSignaling is the Nostr public key.
  static Future<ErmesSignalingServer> createFromKeys({
    required String pubkey,
    required String privkey,
    List<String> relayUrls = const ['wss://relay.damus.io'],
    bool useCompression = false,
    int maxDedupRecords = defaultMaxDedupRecords,
  }) => ErmesSignalingServer.fromKeys(
    pubkey: pubkey,
    privkey: privkey,
    relayUrls: relayUrls,
    useCompression: useCompression,
    maxDedupRecords: maxDedupRecords,
  );

  /// Creates a signaling server from a [NostrConfig] JSON file.
  ///
  /// [configPath] Path to the JSON config file (default: nostr_config.json)
  /// The IdSignaling is the Nostr public key.
  static Future<ErmesSignalingServer> createFromConfig({
    String configPath = 'nostr_config.json',
    bool useCompression = false,
    int maxDedupRecords = defaultMaxDedupRecords,
  }) => ErmesSignalingServer.fromConfig(
    configPath: configPath,
    useCompression: useCompression,
    maxDedupRecords: maxDedupRecords,
  );
}
