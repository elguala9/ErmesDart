import 'dart:typed_data';

import '../exceptions/ermes_exception.dart';

final RegExp _nonHexPattern = RegExp('[^0-9a-fA-F]');

/// Lowercase, zero-padded hex encoding of [bytes], optionally joined by
/// [separator] (e.g. `' '` for a spaced debug form).
String bytesToHex(List<int> bytes, {String separator = ''}) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(separator);

/// Decodes an even-length hex string (either case) into bytes.
///
/// Throws [ErmesValidationException] on odd length or non-hex characters.
Uint8List hexToBytes(String hex) {
  if (hex.length.isOdd) {
    throw ErmesValidationException(
      'Hex string has odd length: ${hex.length}',
    );
  }
  if (_nonHexPattern.hasMatch(hex)) {
    throw ErmesValidationException('Hex string contains non-hex characters');
  }
  final bytes = Uint8List(hex.length ~/ 2);
  for (var i = 0; i < bytes.length; i++) {
    bytes[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return bytes;
}

/// Normalizes a hex string: trims, strips whitespace and a `0x` prefix,
/// lower-cases it and left-pads to even length so [hexToBytes] accepts it.
String cleanHex(String hex) {
  var cleaned = hex
      .trim()
      .replaceFirst(RegExp('^0x', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s+'), '')
      .toLowerCase();
  if (cleaned.length.isOdd) {
    cleaned = '0$cleaned';
  }
  return cleaned;
}
