import 'package:iermes/iermes.dart';

/// Raised when the rendezvous loop exhausts its wall-clock budget without
/// establishing a connection to the peer.
class NatRendezvousException extends ErmesException {
  /// Creates the exception with the target peer, attempt count and last error.
  NatRendezvousException(this.peer, this.attempts, this.lastError)
    : super('failed to connect to $peer after $attempts attempt(s)', lastError);

  /// Pubkey of the peer that could not be reached.
  final String peer;

  /// Number of rendezvous attempts made before giving up.
  final int attempts;

  /// The last error encountered, if any, before the budget elapsed.
  final Object? lastError;
}
