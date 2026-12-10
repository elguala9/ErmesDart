import 'package:iermes/iermes.dart';

/// RFC ermes-protocol section 6.1 validation shared by every consumer of a
/// peer signal (relay waiter, static opener, republish watcher).
class ErmesSignalValidator implements IErmesSignalValidator {
  /// Creates a validator tracking regressions in [lastSeen].
  ErmesSignalValidator(this.lastSeen);

  /// Newest accepted signal start per counterpart.
  final IErmesSignalLastSeenStore lastSeen;

  /// Seconds a signal start may lie in the future before it is rejected as
  /// not yet valid: absorbs clock skew between peers.
  static const int clockSkewToleranceSeconds = 30;

  /// Declared republish periods a peer signal may be old before it is stale.
  static const int maxSignalAgeFactor = 2;

  @override
  bool isUsable(
    ISignalErmes signal, {
    required String ownIdSignaling,
    IdPeer? peer,
  }) {
    final now = _now();
    return signal.secondsIntervalOpening > 0 &&
        signal.epochTimestampExpireConversation > now &&
        !_isStale(signal, now) &&
        signal.epochTimestampStartConversation <=
            now + clockSkewToleranceSeconds &&
        signal.idSignaling != ownIdSignaling &&
        (peer == null || !lastSeen.isRegression(peer, signal));
  }

  @override
  ISignalErmes accept(IdPeer peer, ISignalErmes signal) {
    lastSeen.record(peer, signal);
    return signal;
  }

  /// True when [s] is older than [maxSignalAgeFactor] declared periods: a
  /// leftover of a process that stopped advertising, even if not expired.
  bool _isStale(ISignalErmes s, int now) =>
      now - s.epochTimestampStartConversation >
      maxSignalAgeFactor * s.secondsIntervalOpening;

  static int _now() => DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
}

/// Input for [ErmesSignalValidatorFactory.create].
class ErmesSignalValidatorInput {
  /// Creates the input; [lastSeen] is shared with the other validators of
  /// the same peer stack.
  const ErmesSignalValidatorInput({required this.lastSeen});

  /// Store of the newest accepted signal per counterpart.
  final IErmesSignalLastSeenStore lastSeen;
}

/// Factory for [IErmesSignalValidator] instances.
class ErmesSignalValidatorFactory {
  ErmesSignalValidatorFactory._();

  /// Creates a validator over [ErmesSignalValidatorInput.lastSeen].
  static IErmesSignalValidator create(ErmesSignalValidatorInput input) =>
      ErmesSignalValidator(input.lastSeen);
}
