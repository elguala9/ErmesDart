import '../common/type_aliases.dart';

/// Data transfer object for socket information
class SocketDto<SocketType> {
  /// Creates a socket DTO
  const SocketDto({
    required this.socket,
    required this.connectionId,
    required this.remotePeerId,
  });

  /// The actual socket/peer instance
  final SocketType socket;

  /// Unique identifier for this connection
  final String connectionId;

  /// ID of the remote peer
  final IdAccountType remotePeerId;
}
