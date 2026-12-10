import 'dart:io';

import 'package:nostr_signaling/nostr_signaling.dart';

/// Rendezvous store backed by a directory shared between two containers.
///
/// `publish` writes this account's signal to `<dir>/<account>` (atomic
/// rename) and `retrieveLast` reads the peer's file. It replaces the public
/// Nostr relays in the Docker IPv6 test, where no relay is reachable.
class Ipv6FileNostr extends INostrSignaling {
  /// Creates a store for [_account] rooted at [_dir].
  Ipv6FileNostr(this._account, this._dir);

  final String _account;
  final String _dir;

  @override
  bool isConnected() => true;
  @override
  Future<void> connect() async {}
  @override
  Future<void> disconnect() async {}
  @override
  Future<void> destroy() async {}

  @override
  Future<String> publish(List<int> data, {NostrUserId? recipient}) async {
    final tmp = File('$_dir/.$_account.tmp');
    await tmp.writeAsBytes(data, flush: true);
    await tmp.rename('$_dir/$_account');
    return _account;
  }

  @override
  Future<NostrEventPayload?> retrieveLast(NostrUserId id) async {
    final file = File('$_dir/$id');
    if (!file.existsSync()) {
      return null;
    }
    return NostrEventPayload(id: id, data: await file.readAsBytes());
  }

  @override
  Future<String> subscribe(
    NostrUserId id,
    covariant IEventCallback onEvent, {
    int? since,
  }) async => 'file';

  @override
  Future<void> unsubscribe(NostrUserId id) async {}
}
