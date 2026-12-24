import 'package:iermes/iermes.dart';

/// A single contact entry holding a peer's identity, display name and time.
class BookData {
  /// Creates a book entry for the given peer.
  BookData({required this.peerId, required this.name, required this.timestamp});

  /// Identifier of the peer this entry describes.
  final IdPeer peerId;

  /// Human-readable display name of the contact.
  final String name;

  /// Epoch milliseconds of the last update to this entry.
  final int timestamp;
}
