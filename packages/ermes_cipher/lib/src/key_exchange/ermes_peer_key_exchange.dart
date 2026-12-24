import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptdart/cryptdart.dart';
import 'package:iermes/iermes.dart';
import 'package:singleton_manager/singleton_manager.dart';

import '../exceptions.dart';
import '../factories/ermes_cipher_factories.dart';
import 'algorithm_codec.dart';

/// Implementation of peer key exchange with asymmetric encryption
///
/// Manages the preparation of encrypted symmetric key material for secure
/// peer-to-peer communication using IErmesPeerCipher for encryption.
///
/// Does NOT handle actual data transmission - only preparation and
/// serialization.
@dependencyInjectable
class ErmesPeerKeyExchange implements IErmesPeerKeyExchange {
  /// Creates a new key exchange handler
  ///
  /// Parameters:
  /// - [peerCipher]: Cipher instance for encrypting/decrypting with peer
  ErmesPeerKeyExchange(this.peerCipher);

  // ignore: avoid_unused_constructor_parameters, // GENERATED CODE - DO NOT MODIFY BY HAND
  factory ErmesPeerKeyExchange.dependencyInjectionFactory({
    String key = 'default',
    // ignore: avoid_unused_constructor_parameters
    String subkey = 'default',
  }) { // GENERATED CODE - DO NOT MODIFY BY HAND
    // GENERATED CODE - DO NOT MODIFY BY HAND
    final peerCipher = RegistryManager.instance
        .getInstance<IErmesPeerCipher>(key: key);

    return ErmesPeerKeyExchange( // GENERATED CODE - DO NOT MODIFY BY HAND
      peerCipher, // GENERATED CODE - DO NOT MODIFY BY HAND
    ); // GENERATED CODE - DO NOT MODIFY BY HAND
  } // GENERATED CODE - DO NOT MODIFY BY HAND

  /// Cipher used to encrypt and decrypt key material exchanged with the peer.
  final IErmesPeerCipher peerCipher;

  /// Serializes and encrypts the [symmetric] key material (algorithm byte
  /// plus key) using the peer cipher, ready for transmission.
  @override
  DataEncrypted prepareEncryptedSymmetricKey(ISymmetricCipher symmetric) {
    final payload = Uint8List.fromList([
      algorithmToByte(symmetric.algorithm),
      ...utf8.encode(symmetric.key),
    ]);
    return peerCipher.encrypt(payload);
  }

  /// Restores a symmetric cipher from encrypted key material produced by
  /// [prepareEncryptedSymmetricKey].
  ///
  /// Throws [CipherException] when the decrypted payload is empty and
  /// [UnsupportedAlgorithmException] when its algorithm byte is unknown.
  @override
  ISymmetricCipher deserialize(DataEncrypted encryptedInfo) {
    final decrypted = peerCipher.decrypt(encryptedInfo);
    if (decrypted.isEmpty) {
      throw CipherException('Encrypted key payload is empty');
    }
    final algorithm = byteToAlgorithm(decrypted[0]);
    final keyString = utf8.decode(decrypted.sublist(1));
    return generateSymmetric(keyString, algorithm);
  }
}
