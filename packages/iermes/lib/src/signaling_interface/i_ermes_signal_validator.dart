import '../../iermes.dart' show ISignalErmes;
import '../types/common/type_aliases.dart';

/// The RFC ermes-protocol section 6.1 rule set applied to every peer signal
/// before it is dialed or its key trusted, whatever its source: the relay
/// waiter, a static out-of-band signal (section 6.2) or the republish
/// watcher (section 8.6).
abstract class IErmesSignalValidator {
  /// True when [signal] declares a positive republish period, expires later
  /// than now, is not stale (older than twice its period), does not start in
  /// the future beyond the clock-skew tolerance, was not published under
  /// [ownIdSignaling] and, with [peer], does not regress below the last
  /// signal accepted for that counterpart.
  bool isUsable(
    ISignalErmes signal, {
    required String ownIdSignaling,
    IdPeer? peer,
  });

  /// Records [signal] as the newest accepted signal of [peer] and returns it.
  ISignalErmes accept(IdPeer peer, ISignalErmes signal);
}
