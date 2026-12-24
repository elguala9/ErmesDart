import 'package:nostr_signaling/nostr_signaling.dart';
import 'package:singleton_manager/singleton_manager.dart';

import '../support/exceptions.dart';
import 'ermes_signaling_server.dart';

/// Prefix of the registry keys the standalone factories park their Nostr
/// client under.
///
/// These factories are the non-DI entry points: each builds one signaling
/// client and hands it straight to the returned server. They still need
/// somewhere in the registry to build it, so every call gets its own key —
/// otherwise two servers created in the same process (e.g. both sides of a
/// two-peer test) would overwrite each other's client. `default` is left to
/// the injector-driven graph.
const String ermesSignalingFactoryKeyPrefix = 'ermes_signaling_factory';

/// Counts factory calls so each one registers under a distinct key.
int _factoryCallCount = 0;

/// Creates a signaling server from Nostr key strings.
///
/// Registers and connects an [INostrSignaling] through
/// [NostrSignalingInjection] before wrapping it in an [ErmesSignalingServer].
Future<ErmesSignalingServer> ermesSignalingServerFromKeys({
  required String pubkey,
  required String privkey,
  List<String> relayUrls = defaultRelayUrls,
  bool useCompression = false,
  int maxDedupRecords = defaultMaxDedupRecords,
}) async {
  final keyPair = NostrKeys.fromHex(
    privateKeyHex: privkey,
    publicKeyHex: pubkey,
  );
  final nostrSignaling = await _registerAndConnect(
    NostrSignalingInjection(
      keyPair: keyPair,
      relayUrls: relayUrls,
      useCompression: useCompression,
    ),
  );
  return ErmesSignalingServer(
    nostrSignaling: nostrSignaling,
    keyPair: keyPair,
    maxDedupRecords: maxDedupRecords,
  );
}

/// Creates a signaling server from a [NostrConfig] JSON file on disk. The
/// IdSignaling is the public key of the configured key pair.
Future<ErmesSignalingServer> ermesSignalingServerFromConfig({
  String configPath = NostrConfig.defaultConfigPath,
  bool useCompression = false,
  int maxDedupRecords = defaultMaxDedupRecords,
}) async {
  final injection = NostrSignalingInjection(
    configPath: configPath,
    useCompression: useCompression,
  );
  final nostrSignaling = await _registerAndConnect(injection);
  final keyPair = injection.keyPair;
  if (keyPair == null) {
    throw SignalingException('No Nostr key pair in $configPath');
  }
  return ErmesSignalingServer(
    nostrSignaling: nostrSignaling,
    keyPair: keyPair,
    maxDedupRecords: maxDedupRecords,
  );
}

/// Runs [injection] under a fresh key, then opens the relay WebSockets so the
/// returned client can actually publish and subscribe.
Future<INostrSignaling> _registerAndConnect(
  NostrSignalingInjection injection,
) async {
  _factoryCallCount++;
  final key = '$ermesSignalingFactoryKeyPrefix$_factoryCallCount';
  await injection.registerAllSingletonsNostrSignalingAsync(key: key);
  final nostrSignaling = RegistryManager.instance.getInstance<INostrSignaling>(
    key: key,
  );
  await nostrSignaling.connect();
  return nostrSignaling;
}
