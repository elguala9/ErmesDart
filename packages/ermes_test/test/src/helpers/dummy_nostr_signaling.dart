import 'package:nostr_signaling/nostr_signaling.dart';

/// A [INostrSignaling] that never connects and accepts every publish.
///
/// Used where a signaling server must be built but no relay traffic is
/// exercised. `publish` reports the fixed event id `dummy-event-id`.
class DummyNostrSignaling extends INostrSignaling {
  @override
  Future<void> connect() async {}

  @override
  Future<void> disconnect() async {}

  @override
  bool isConnected() => false;

  @override
  Future<String> publish(List<int> data, {NostrUserId? recipient}) async =>
      'dummy-event-id';

  @override
  Future<String> subscribe(
    NostrUserId id,
    covariant IEventCallback onEvent, {
    int? since,
  }) async =>
      'dummy-sub-id';

  @override
  Future<NostrEventPayload?> retrieveLast(NostrUserId id) async =>
      NostrEventPayload(id: id, data: []);

  @override
  Future<void> unsubscribe(NostrUserId id) async {}

  @override
  Future<void> destroy() async {}
}
