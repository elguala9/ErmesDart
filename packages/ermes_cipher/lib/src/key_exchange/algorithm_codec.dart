/// Wire-format mapping between a [CryptoAlgorithm] and the single algorithm
/// byte that prefixes exchanged symmetric key material.
library;

import 'package:cryptdart/cryptdart.dart';

import '../exceptions.dart';

const Map<CryptoAlgorithm, int> _algorithmToByte = {
  CryptoAlgorithm.aes: 0x01,
  CryptoAlgorithm.des: 0x02,
  CryptoAlgorithm.hmac: 0x03,
};

final Map<int, CryptoAlgorithm> _byteToAlgorithm = {
  for (final entry in _algorithmToByte.entries) entry.value: entry.key,
};

/// Returns the wire byte assigned to [algorithm].
///
/// Throws [UnsupportedAlgorithmException] when [algorithm] has no wire code.
int algorithmToByte(CryptoAlgorithm algorithm) {
  final byte = _algorithmToByte[algorithm];
  if (byte == null) {
    throw UnsupportedAlgorithmException('$algorithm');
  }
  return byte;
}

/// Returns the algorithm assigned to the wire [byte].
///
/// Throws [UnsupportedAlgorithmException] when [byte] is not a known code.
CryptoAlgorithm byteToAlgorithm(int byte) {
  final algorithm = _byteToAlgorithm[byte];
  if (algorithm == null) {
    throw UnsupportedAlgorithmException(
      'wire code 0x${byte.toRadixString(16)}',
    );
  }
  return algorithm;
}
