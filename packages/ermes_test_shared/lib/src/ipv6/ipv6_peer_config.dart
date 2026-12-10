import 'dart:io';

import 'package:nostr_signaling/nostr_signaling.dart';

/// Environment-driven settings of one side of the Docker IPv6 test.
class Ipv6PeerConfig {
  /// Creates a config.
  const Ipv6PeerConfig({
    required this.role,
    required this.selfAddress,
    required this.port,
    required this.sharedDir,
  });

  /// Reads `IPV6_ROLE` (a|b), `IPV6_SELF` (container IPv6 address),
  /// `IPV6_PORT` (default 40000) and `IPV6_SHARED_DIR` (rendezvous dir).
  factory Ipv6PeerConfig.fromEnv() {
    final env = Platform.environment;
    String need(String k) {
      final v = env[k];
      if (v == null || v.isEmpty) {
        throw StateError('Missing environment variable $k');
      }
      return v;
    }

    final role = need('IPV6_ROLE');
    if (role != 'a' && role != 'b') {
      throw StateError('IPV6_ROLE must be a or b, got $role');
    }
    return Ipv6PeerConfig(
      role: role,
      selfAddress: need('IPV6_SELF'),
      port: int.parse(env['IPV6_PORT'] ?? '40000'),
      sharedDir: need('IPV6_SHARED_DIR'),
    );
  }

  /// `a` or `b`.
  final String role;

  /// This container's IPv6 address.
  final String selfAddress;

  /// UDP port bound on [selfAddress].
  final int port;

  /// Directory shared by both containers for the signal rendezvous.
  final String sharedDir;

  /// This side's Nostr key pair (public test keys: the IPv6 test never
  /// reaches a relay). Its public key is the IdSignaling.
  NostrKeyPair get selfKeyPair => role == 'a'
      ? NostrKeyPair(
          privateKey: NostrTestKeys.testPrivateKey1,
          publicKey: NostrTestKeys.testPublicKey1,
        )
      : NostrKeyPair(
          privateKey: NostrTestKeys.testPrivateKey2,
          publicKey: NostrTestKeys.testPublicKey2,
        );

  /// This side's IdSignaling.
  String get selfId => selfKeyPair.publicKey;

  /// The other side's IdSignaling.
  String get peerId => role == 'a'
      ? NostrTestKeys.testPublicKey2
      : NostrTestKeys.testPublicKey1;
}
