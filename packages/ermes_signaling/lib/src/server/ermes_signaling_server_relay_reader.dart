import 'dart:convert';

import 'package:iermes/iermes.dart';
import 'package:nostr_signaling/nostr_signaling.dart';

import '../support/ermes_signal_type.dart';
import '../support/exceptions.dart';
import '../support/signal_author.dart';

/// Reads a peer's last published signal from the Nostr relays.
class ErmesSignalingRelayReader {
  /// Creates a reader that queries [nostrSignaling].
  ErmesSignalingRelayReader({required INostrSignaling nostrSignaling})
    : _nostrSignaling = nostrSignaling;

  final INostrSignaling _nostrSignaling;

  /// Reads [from]'s last signal from the relay. An empty answer (the relay
  /// holds no event yet) surfaces as a [SignalingException], so polling
  /// callers catch it with `on ErmesException` and retry.
  Future<SignalErmes> read(IdAccountType from) async {
    final event = await _nostrSignaling.retrieveLast(from);
    if (event == null || event.data.isEmpty) {
      throw SignalingException('No signal published yet for $from');
    }
    return parse(event.data, event.author);
  }

  /// Parses a relay payload. A payload that does not respect the wire format
  /// makes `SignalErmes.fromString` throw a [SignalingException]. A signal
  /// whose IdSignaling is not the event [author] is discarded the same way.
  SignalErmes parse(List<int> bytes, NostrUserId author) {
    final raw = utf8.decode(bytes, allowMalformed: true);
    return requireSignalAuthor(SignalErmes.fromString(raw), author);
  }
}
