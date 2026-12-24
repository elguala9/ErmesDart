import 'package:cryptdart/cryptdart.dart';
import 'package:iermes/iermes.dart';

import '../ermes_peer_cipher.dart';
import '../exceptions.dart';

/// Default symmetric algorithm used when deriving ciphers from key material.
final CryptoAlgorithm defaultSymmetricAlgorithm =
    SymmetricCipherAlgorithmEnum.aes;


/// Creates an ErmesPeerCipher instance for managing peer-to-peer encryption.
///
/// The returned cipher manages separate encrypt and decrypt cipher lists.
/// Use [addEncryptCipher] and [addDecryptCipher] to add ciphers as needed.

ErmesPeerCipher createErmesPeerCipher() => ErmesPeerCipher();

/// Creates a symmetric cipher based on KeyInfo.
///
/// Takes a KeyInfo containing the key material, algorithm type, and validity
/// dates, and returns an ISymmetricCipher instance configured accordingly.
///
/// Supported algorithms via CryptoAlgorithm enum:
/// - AES (with configurable modes)
/// - DES
///
/// Throws [Exception] if the algorithm is not supported.

ISymmetricCipher createCipher(KeyInfo keyInfo) =>
    generateSymmetric(keyInfo.key, keyInfo.alg, keyInfo.expiration);

/// Creates a signer based on KeyInfo.
///
/// Takes a KeyInfo containing the key material and algorithm type,
/// and returns a signer instance configured accordingly.
///
/// Supported algorithms via CryptoAlgorithm enum:
/// - HMAC (general purpose with symmetric key)
/// - EdDSA / Ed25519 (modern asymmetric signature)
/// - ECDSA (Elliptic Curve DSA with P-256/384/521 curves)
/// - RSA (RSA-PSS or RSA-PKCS1v15)
///
/// Throws [Exception] if the algorithm is not supported or if key format
/// is invalid.

ISign createSigner(KeyInfo keyInfo) {

  // HMAC-based signing (symmetric key)
  if (keyInfo.alg == SymmetricAlgorithm.hmac) {
    final input = InputHMACSign(
      parent: InputSymmetricSign(
        parent: InputSign(
          parent: InputExpirationBase(expirationDate: keyInfo.expiration),
        ),
        key: keyInfo.key,
      ),
    );
    return HMACSign(input);
  }

  throw CipherException('Signer algorithm not supported: ${keyInfo.alg}');
}

/// Generates a symmetric cipher from a key given as hex text or raw bytes.
///
/// Dispatches to [generateSymmetricFromHex] for a String key and to
/// [generateSymmetricFromBytes] for a byte list key.
///
/// Throws [CipherException] if the key type is unsupported, the algorithm is
/// not supported, or the AES key length is invalid.
ISymmetricCipher generateSymmetric(
  Object key,
  CryptoAlgorithm alg, [
  DateTime? expirationDate,
  int? expirationTimes,
]) =>
    switch (key) {
      String() =>
        generateSymmetricFromHex(key, alg, expirationDate, expirationTimes),
      List<int>() =>
        generateSymmetricFromBytes(key, alg, expirationDate, expirationTimes),
      _ => throw CipherException('Invalid key type'),
    };

/// Generates a symmetric cipher from a hex-encoded key.
///
/// AES keys must be 128, 192 or 256 bits long.
ISymmetricCipher generateSymmetricFromHex(
  String keyHex,
  CryptoAlgorithm alg, [
  DateTime? expirationDate,
  int? expirationTimes,
]) {
  if (alg == SymmetricAlgorithm.aes) {
    _validateAesKeyLength(hexToBytes(keyHex).length);
  }
  return _buildSymmetricCipher(keyHex, alg, expirationDate, expirationTimes);
}

/// Generates a symmetric cipher from raw key bytes, such as HKDF output.
///
/// AES keys must be 128, 192 or 256 bits long.
ISymmetricCipher generateSymmetricFromBytes(
  List<int> keyBytes,
  CryptoAlgorithm alg, [
  DateTime? expirationDate,
  int? expirationTimes,
]) {
  if (alg == SymmetricAlgorithm.aes) {
    _validateAesKeyLength(keyBytes.length);
  }
  return _buildSymmetricCipher(
    bytesToHex(keyBytes),
    alg,
    expirationDate,
    expirationTimes,
  );
}

/// AES key sizes accepted by the cipher, in bits.
const List<int> _aesKeyBitLengths = [128, 192, 256];

/// Throws [CipherException] when [byteLength] is not a valid AES key size.
void _validateAesKeyLength(int byteLength) {
  final bitLength = byteLength * 8;
  if (!_aesKeyBitLengths.contains(bitLength)) {
    throw CipherException(
      'AES key must be 128, 192, or 256 bits. Got: $bitLength bits '
      '($byteLength bytes)',
    );
  }
}

/// Builds the algorithm-specific cipher from an already validated hex key.
ISymmetricCipher _buildSymmetricCipher(
  String keyHex,
  CryptoAlgorithm alg,
  DateTime? expirationDate,
  int? expirationTimes,
) {
  final inputCipher = InputCipher(
    parent: InputExpirationBase(
      expirationDate: expirationDate,
      expirationTimes: expirationTimes,
    ),
  );
  final inputSymmetricCipher =
      InputSymmetricCipher(parent: inputCipher, key: keyHex);
  if (alg == SymmetricAlgorithm.aes) {
    return AESCipher.createFull(InputAESCipher(parent: inputSymmetricCipher));
  }
  if (alg == SymmetricAlgorithm.des) {
    return DESCipher(InputDESCipher(parent: inputSymmetricCipher));
  }
  throw CipherException('Algorithm not supported: $alg');
}
