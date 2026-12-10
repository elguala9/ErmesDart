import 'dart:convert';

import 'package:ermes_signaling/ermes_signaling.dart';
import 'package:nostr_signaling/nostr_signaling.dart';
import 'package:test/test.dart';

import '../../../../helpers/in_memory_signaling.dart';
import '../../../../helpers/test_key_pairs.dart';

final NostrKeyPair _local = testKeyPair(0xa070);
final String _peer = testIdSignaling(0xa071);
final String _mallory = testIdSignaling(0xa072);

/// A valid 10-field signal whose IdSignaling is [idSignaling].
String _signalOf(String idSignaling) =>
    'pk|||1.2.3.4|5000|9999999999|60|9999999999|10|$idSignaling';

typedef _Subs = Map<String, List<InMemorySubscription>>;

ErmesSignalingServer _server(Map<String, List<int>> store, _Subs subs) =>
    ErmesSignalingServer(
      nostrSignaling: InMemoryNostrSignaling(_local.publicKey, store, subs),
      keyPair: _local,
    );

void testErmesSignalingServerAuthor() {
  group('ErmesSignalingServer IdSignaling must match the event author', () {
    test('getIdAccount is the Nostr public key', () async {
      final server = _server({}, {});
      expect(await server.getIdAccount(), _local.publicKey);
    });

    test('relay read: a signal carrying another IdSignaling is discarded',
        () async {
      final store = {_peer: utf8.encode(_signalOf(_mallory))};
      final server = _server(store, {});
      await expectLater(
        server.getSignal(_peer, forceRefresh: true),
        throwsA(isA<SignalingException>()),
      );
      await expectLater(
        server.getSignal(_peer),
        throwsA(isA<SignalingException>()),
      );
    });

    test('relay read: a signal whose IdSignaling is the author is accepted',
        () async {
      final store = {_peer: utf8.encode(_signalOf(_peer))};
      final signal = await _server(store, {}).getSignal(_peer);
      expect(signal.idSignaling, _peer);
    });

    test('subscription: a foreign IdSignaling is reported, never delivered',
        () async {
      final store = <String, List<int>>{};
      final subs = <String, List<InMemorySubscription>>{};
      final server = _server(store, subs);
      final received = <Object>[];
      final errors = <Object>[];
      server
        ..onError(errors.add)
        ..onSignal(received.add, _peer);
      final peer = InMemoryNostrSignaling(_peer, store, subs);
      await peer.publish(utf8.encode(_signalOf(_mallory)));
      expect(received, isEmpty);
      expect(errors.single, isA<SignalingException>());

      await peer.publish(utf8.encode(_signalOf(_peer)));
      expect(received, hasLength(1));
    });
  });
}

void main() => testErmesSignalingServerAuthor();
