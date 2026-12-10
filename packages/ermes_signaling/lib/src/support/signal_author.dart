import 'ermes_signal_type.dart';
import 'exceptions.dart';

/// Returns [signal] when its IdSignaling is [author], the public key of the
/// Nostr event that carried it (RFC signaling-nostr 2.1).
///
/// Throws a [SignalingException] otherwise: anyone holding a Nostr key could
/// publish a signal carrying another peer's IdSignaling.
SignalErmes requireSignalAuthor(SignalErmes signal, String author) {
  if (signal.idSignaling != author) {
    throw SignalingException(
      'Discarded signal: IdSignaling ${signal.idSignaling} '
      'is not the event author $author',
    );
  }
  return signal;
}
