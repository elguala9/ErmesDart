import 'dart:typed_data';

import 'package:cryptdart/cryptdart.dart';
import 'package:crypto/crypto.dart';
import 'package:iermes/iermes.dart';

/// Whether [cipher] has passed its expiration date. Used only for the
/// sender's own outbound-key bookkeeping (RFC section 7.4).
bool isCipherExpired(ICipher cipher) {
  final expiration = cipher.expirationDate;
  return expiration != null && expiration.isBefore(DateTime.now());
}

/// Hex form of a key digest, used as a stable map key.
String digestHex(Digest id) => bytesToHex(id.bytes);

/// Canonical form of a raw public key string: trimmed and lower-cased.
/// Every comparison, sort or hash of public keys must go through this.
String normalizePublicKey(String publicKey) => publicKey.trim().toLowerCase();

/// Raw ECDH shared secret between [local] and [remotePublicKey], as bytes.
/// This is the HKDF input keying material (RFC section 8.1).
Uint8List sharedSecretBytes(IKeyExchange local, String remotePublicKey) =>
    hexToBytes(cleanHex(local.generateSharedSecret(remotePublicKey)));
