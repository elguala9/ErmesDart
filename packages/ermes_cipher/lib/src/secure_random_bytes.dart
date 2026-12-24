import 'dart:math';
import 'dart:typed_data';

import 'package:iermes/iermes.dart';

/// Length in bytes of an AES-256 key.
const int aes256KeyLength = 32;

/// Returns [length] bytes from the OS CSPRNG ([Random.secure]).
///
/// Throws [ErmesValidationException] when [length] is negative.
Uint8List secureRandomBytes(int length) {
  if (length < 0) {
    throw ErmesValidationException('Random length must be >= 0: $length');
  }
  final random = Random.secure();
  return Uint8List.fromList(
    List<int>.generate(length, (_) => random.nextInt(256)),
  );
}

/// Generates a random 256-bit AES key encoded as a lowercase hex string.
String generateAesKeyHex() =>
    bytesToHex(secureRandomBytes(aes256KeyLength));
