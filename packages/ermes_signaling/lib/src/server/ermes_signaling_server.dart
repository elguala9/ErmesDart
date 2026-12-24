import 'dart:async';
import 'dart:convert';

import 'package:iermes/iermes.dart';
import 'package:nostr_signaling/nostr_signaling.dart';
import 'package:singleton_manager/singleton_manager.dart';

import '../support/ermes_signal_type.dart';
import 'ermes_signaling_server_defaults.dart';
import 'ermes_signaling_server_factories.dart';
import 'ermes_signaling_server_listeners.dart';
import 'ermes_signaling_server_relay_reader.dart';
import 'ermes_signaling_server_subscriptions.dart';

export 'ermes_signaling_server_defaults.dart';

/// Implementation of IErmesSignalingServer using INostrSignaling.
///
/// Provides peer discovery and connection establishment using Nostr-based
/// signaling for P2P communication.
@dependencyInjectable
class ErmesSignalingServer implements IErmesSignalingServer {
  /// Creates a server backed by a Nostr signaling client signing with
  /// [keyPair]. The local IdSignaling is always the key pair's public key
  /// (RFC signaling-nostr 2.1): peers drop any signal whose IdSignaling is
  /// not the author of the Nostr event carrying it.
  ///
  /// [maxDedupRecords] is nullable so dependency injection can leave it
  /// unregistered and still fall back to [defaultMaxDedupRecords].
  ErmesSignalingServer({
    required this.nostrSignaling,
    required NostrKeyPair keyPair,
    int? maxDedupRecords,
  }) : accountId = keyPair.publicKey,
       maxDedupRecords = maxDedupRecords ?? defaultMaxDedupRecords,
       _relayReader = ErmesSignalingRelayReader(nostrSignaling: nostrSignaling);

  factory ErmesSignalingServer.dependencyInjectionFactory({
    String key = 'default',
    // ignore: avoid_unused_constructor_parameters
    String subkey = 'default',
  }) {
    // GENERATED CODE - DO NOT MODIFY BY HAND
    final nostrSignaling = RegistryManager.instance
        .getInstance<INostrSignaling>(
          key: key,
        ); // GENERATED CODE - DO NOT MODIFY BY HAND
    final keyPair = RegistryManager.instance.getInstance<NostrKeyPair>(
      key: key,
    ); // GENERATED CODE - DO NOT MODIFY BY HAND
    final maxDedupRecords = RegistryManager.instance.tryGetInstance<int>(
      key: key,
    ); // GENERATED CODE - DO NOT MODIFY BY HAND

    return ErmesSignalingServer(
      // GENERATED CODE - DO NOT MODIFY BY HAND
      nostrSignaling: nostrSignaling, // GENERATED CODE - DO NOT MODIFY BY HAND
      keyPair: keyPair, // GENERATED CODE - DO NOT MODIFY BY HAND
      maxDedupRecords:
          maxDedupRecords, // GENERATED CODE - DO NOT MODIFY BY HAND
    ); // GENERATED CODE - DO NOT MODIFY BY HAND
  } // GENERATED CODE - DO NOT MODIFY BY HAND

  /// Builds a server from explicit Nostr key pair and relay configuration.
  static Future<ErmesSignalingServer> fromKeys({
    required String pubkey,
    required String privkey,
    List<String> relayUrls = defaultRelayUrls,
    bool useCompression = false,
    int maxDedupRecords = defaultMaxDedupRecords,
  }) => ermesSignalingServerFromKeys(
    pubkey: pubkey,
    privkey: privkey,
    relayUrls: relayUrls,
    useCompression: useCompression,
    maxDedupRecords: maxDedupRecords,
  );

  /// Builds a server by loading Nostr configuration from a JSON file.
  static Future<ErmesSignalingServer> fromConfig({
    String configPath = 'nostr_config.json',
    bool useCompression = false,
    int maxDedupRecords = defaultMaxDedupRecords,
  }) => ermesSignalingServerFromConfig(
    configPath: configPath,
    useCompression: useCompression,
    maxDedupRecords: maxDedupRecords,
  );

  /// Underlying Nostr signaling client used to publish and retrieve events.
  final INostrSignaling nostrSignaling;

  /// Local IdSignaling: the public key of the Nostr key pair.
  final IdAccountType accountId;

  /// Maximum number of records kept for de-duplicating received signals.
  final int maxDedupRecords;

  /// Reads peers' last signals from the relays.
  final ErmesSignalingRelayReader _relayReader;

  /// Registry of signal, error and close listeners.
  final ErmesSignalingServerListeners _listeners =
      ErmesSignalingServerListeners();

  /// Lazily created subscription manager, or null before first use.
  ErmesSignalingServerSubscriptions? _subsOrNull;

  /// Lazily instantiates and returns the subscription manager.
  ErmesSignalingServerSubscriptions get _subs =>
      _subsOrNull ??= ErmesSignalingServerSubscriptions(
        nostrSignaling: nostrSignaling,
        listeners: _listeners,
        maxDedupRecords: maxDedupRecords,
      );

  /// Unsubscribes from all peers, tears down the client and notifies close.
  @override
  Future<void> destroy() async {
    final subs = _subsOrNull;
    if (subs != null) {
      await subs.unsubscribeAll();
    }
    await nostrSignaling.destroy();
    _listeners
      ..notifyClose()
      ..clear();
    subs?.clear();
  }

  /// Returns the local account identifier.
  @override
  Future<IdAccountType> getIdAccount() async => accountId;

  /// Retrieves the latest signal published by [from].
  ///
  /// Default: reads the relay and returns the newest of the relay answer and
  /// the unexpired cached signal. When the relay has nothing (empty answer,
  /// malformed event, network error) the unexpired cached signal is returned;
  /// it throws only when neither the relay nor the cache has one.
  ///
  /// [forceRefresh]: relay only. Returns exactly what the relay holds, or
  /// throws; the cache is never served (it is still updated, never regressed).
  @override
  Future<SignalErmes> getSignal(
    IdAccountType from, {
    bool forceRefresh = false,
  }) async {
    final cached = _subs.cachedSignals[from];
    final usableCache = cached != null && !cached.isExpired() ? cached : null;
    try {
      final signal = await _relayReader.read(from);
      final newest =
          usableCache != null &&
              usableCache.epochTimestampStartConversation >
                  signal.epochTimestampStartConversation
          ? usableCache
          : signal;
      _subs.cachedSignals[from] = newest;
      return forceRefresh ? signal : newest;
    } on Exception catch (e) {
      if (!forceRefresh && usableCache != null) {
        return usableCache;
      }
      _listeners.notifyError(e);
      rethrow;
    }
  }

  /// Publishes the given signal, optionally targeting a specific recipient.
  @override
  Future<void> setSignal(ISignalErmes signal, [IdAccountType? to]) async {
    try {
      await nostrSignaling.publish(
        utf8.encode(signal.toString()),
        recipient: to,
      );
      _listeners.notifySignal(signal, to);
    } on Exception catch (e) {
      _listeners.notifyError(e);
      rethrow;
    }
  }

  /// Registers a signal callback and subscribes to [from] when provided.
  @override
  void onSignal(
    void Function(ISignalErmes data) callback, [
    IdAccountType? from,
  ]) {
    _listeners.onSignal(callback, from);
    if (from != null) {
      _subs.subscribeToPeer(from);
    }
  }

  /// Registers a callback invoked when an error occurs.
  @override
  void onError(void Function(Object err) callback) =>
      _listeners.onError(callback);

  /// Registers a callback invoked when the connection closes.
  @override
  void onClose(void Function() callback) => _listeners.onClose(callback);

  /// Removes all registered listeners.
  @override
  Future<void> removeAllListeners() async => _listeners.clear();

  /// Reports whether the underlying Nostr client is connected.
  @override
  Future<bool> isConnected() async => nostrSignaling.isConnected();
}
