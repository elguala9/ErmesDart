import 'package:cryptdart/types/crypto_algorithm.dart';
import 'package:iermes/iermes.dart';

import '../../ermes_signaling.dart';

/// Implementation of ISignalErmesRaw with String as EncryptionType

class SignalErmesRaw implements ISignalErmesRaw<CryptoAlgorithm> {
  /// Creates a SignalErmesRaw instance
  SignalErmesRaw({
    required this.signal,
    required this.isEncrypted,
    this.encryptionType,
  });

  @override
  String signal;

  @override
  bool isEncrypted;

  @override
  CryptoAlgorithm? encryptionType;

  /// Parse a raw signal string
  ///
  /// Format expected: "signal|isEncrypted|encryptionType"
  /// Input with fewer than two fields leaves the instance unchanged; an
  /// unknown encryption type name resolves to null.
  @override
  void fromString(String signalErmesRawString) {
    final parts = signalErmesRawString.split('|');
    if (parts.length < 2) {
      return;
    }
    signal = parts[0];
    isEncrypted = parts[1].toLowerCase() == 'true';
    encryptionType = _parseEncryptionType(parts.length > 2 ? parts[2] : '');
  }

  /// Convert to raw signal string
  ///
  /// Returns format: "signal|isEncrypted|encryptionType", where the
  /// encryption type is the enum name (or "null" when absent).
  @override
  String toString() =>
      '$signal|$isEncrypted|${encryptionType?.name ?? _nullEncryptionType}';

  static const String _nullEncryptionType = 'null';

  static CryptoAlgorithm? _parseEncryptionType(String raw) {
    final name = raw.trim().toLowerCase();
    if (name.isEmpty || name == _nullEncryptionType) {
      return null;
    }
    for (final algorithm in CryptoAlgorithm.values) {
      if (algorithm.name.toLowerCase() == name) {
        return algorithm;
      }
    }
    return null;
  }

  /// Extract the unencrypted signal
  ///
  /// Returns the ISignalErmes from the raw signal data
  @override
  ISignalErmes getSignal() => SignalErmes.empty();
}
