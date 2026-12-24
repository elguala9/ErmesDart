import 'dart:io';

import '../bootstrap/ermes_setup.dart';
import 'nat_config_exception.dart';
import 'nat_config_parse.dart';

export 'nat_config_exception.dart';

/// Which side of the NAT test this process plays.
enum NatRole {
  /// The initiator side of the NAT test.
  a,

  /// The responder side of the NAT test.
  b,
}

/// Strictly-validated configuration for the two NAT-test binaries.
///
/// Unlike [DockerErmesConfig.fromEnv], this never substitutes silent
/// defaults for identity material: any missing or malformed variable
/// makes [fromEnvStrict] throw, so a misconfigured CI job fails loudly
/// instead of running with placeholder keys.
class NatConfig {
  /// Creates a fully-validated NAT-test configuration.
  NatConfig({
    required this.role,
    required this.selfPubkey,
    required this.selfPrivkey,
    required this.peerPubkey,
    required this.stunHost,
    required this.stunPort,
    required this.relayUrls,
    required this.shspPort,
  });

  /// Reads every NAT-test variable from the environment and validates it.
  ///
  /// Throws [NatConfigException] listing *all* problems found.
  factory NatConfig.fromEnvStrict(NatRole role) {
    final env = Platform.environment;
    final problems = <String>[];

    final privkey = parseHex64(env['NOSTR_PRIVKEY'], 'NOSTR_PRIVKEY', problems);
    final pubkey = parseHex64(env['NOSTR_PUBKEY'], 'NOSTR_PUBKEY', problems);
    final alice = parseHex64(env['ALICE_PUBKEY'], 'ALICE_PUBKEY', problems);
    final bob = parseHex64(env['BOB_PUBKEY'], 'BOB_PUBKEY', problems);
    final stunHost = requiredValue(env['STUN_HOST'], 'STUN_HOST', problems);
    final stunPort = parsePort(env['STUN_PORT'], 'STUN_PORT', problems);
    final relays = parseRelays(env['NOSTR_RELAYS'], problems);
    final shspPort = parseOptionalPort(env['SHSP_PORT'], 'SHSP_PORT', problems);

    final expectedSelf = role == NatRole.a ? alice : bob;
    final peer = role == NatRole.a ? bob : alice;
    final selfMismatch =
        pubkey.isNotEmpty && expectedSelf.isNotEmpty && pubkey != expectedSelf;
    if (selfMismatch) {
      problems.add(
        'NOSTR_PUBKEY ($pubkey) does not match the '
        '${role == NatRole.a ? 'ALICE' : 'BOB'}_PUBKEY for role '
        '${role.name.toUpperCase()} ($expectedSelf)',
      );
    }
    if (pubkey.isNotEmpty && peer.isNotEmpty && pubkey == peer) {
      problems.add(
        'NOSTR_PUBKEY equals the peer pubkey; the two sides '
        'must use distinct identities',
      );
    }

    if (problems.isNotEmpty) {
      throw NatConfigException(problems);
    }

    return NatConfig(
      role: role,
      selfPubkey: pubkey,
      selfPrivkey: privkey,
      peerPubkey: peer,
      stunHost: stunHost,
      stunPort: stunPort,
      relayUrls: relays,
      shspPort: shspPort,
    );
  }

  /// Which side of the test this process plays.
  final NatRole role;

  /// This peer's own Nostr public key.
  final String selfPubkey;

  /// This peer's own Nostr private key.
  final String selfPrivkey;

  /// The remote peer's Nostr public key.
  final String peerPubkey;

  /// Hostname of the STUN server.
  final String stunHost;

  /// UDP port of the STUN server.
  final int stunPort;

  /// Nostr relay WebSocket URLs.
  final List<String> relayUrls;

  /// Optional fixed SHSP port; null lets the handler pick one.
  final int? shspPort;

  /// Bridges to the existing OrcErmes setup used by the Docker harness.
  DockerErmesConfig toDockerConfig() => DockerErmesConfig(
    pubkey: selfPubkey,
    privkey: selfPrivkey,
    stunHost: stunHost,
    stunPort: stunPort,
    shspPort: shspPort,
    // Role A talks to B and vice-versa; charlie is unused here but the
    // shared config requires a value, so reuse the peer pubkey.
    alicePubkey: role == NatRole.a ? selfPubkey : peerPubkey,
    bobPubkey: role == NatRole.a ? peerPubkey : selfPubkey,
    charliePubkey: peerPubkey,
    relayUrls: relayUrls,
  );
}
