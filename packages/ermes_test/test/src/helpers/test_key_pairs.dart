import 'package:nostr_signaling/nostr_signaling.dart';

final Map<int, NostrKeyPair> _keyPairs = {};

/// Deterministic Nostr key pair number [n] (n >= 1): its private key is [n]
/// as 64 hex digits. The IdSignaling of a peer is always its Nostr public
/// key, so tests that need stable peer ids derive them from these pairs.
NostrKeyPair testKeyPair(int n) => _keyPairs.putIfAbsent(
      n,
      () => NostrKeys.fromPrivateKeyHex(n.toRadixString(16).padLeft(64, '0')),
    );

/// The IdSignaling (public key) of [testKeyPair] number [n].
String testIdSignaling(int n) => testKeyPair(n).publicKey;

/// The [testKeyPair] whose public key is [publicKey]. Throws a [StateError]
/// for an id not produced by [testIdSignaling] / [testKeyPair].
NostrKeyPair testKeyPairOf(String publicKey) => _keyPairs.values.firstWhere(
      (k) => k.publicKey == publicKey,
      orElse: () => throw StateError('No test key pair for $publicKey'),
    );
