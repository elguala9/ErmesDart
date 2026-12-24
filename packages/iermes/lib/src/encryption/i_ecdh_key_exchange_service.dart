
import 'package:cryptdart/interfaces/i_simmetric.dart';

/// Interface for an ECDH key exchange participant
///
/// Represents a P-256 elliptic curve key pair with serialization
/// capabilities. Implementations should provide secure key material handling
/// and serialization/deserialization.
abstract class IECDHKeyExchangeService {
  /// Serialize to string format for storage/transmission
  ///
  /// Returns a string representation suitable for storage or transmission.
  /// The format is implementation-specific but must be consistent for
  /// deserialization.
  String serialize();

  /// Generate a new ISymmetric for encryption
  ///
  /// [peerSerialization] The remote peer's serialized key exchange data,
  /// as returned by its [serialize]
  ISymmetric generateISymmetric(String peerSerialization);
}
