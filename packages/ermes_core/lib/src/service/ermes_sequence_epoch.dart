import 'package:uuid/uuid.dart';

/// Outcome of [ErmesSequenceEpoch.observe].
enum ErmesEpochChange {
  /// The counterpart continues the sequence already tracked.
  same,

  /// The counterpart started a sequence not seen before.
  started,

  /// A late advert of a sequence the counterpart already replaced.
  superseded,
}

/// Input of [ErmesSequenceEpochFactory].
class ErmesSequenceEpochInput {
  /// Creates the input; [local] defaults to a random value.
  const ErmesSequenceEpochInput({this.local});

  /// Identifier of our outbound id sequence.
  final String? local;
}

/// Identifies the two id sequences of a Connection (RFC section 5): our
/// outbound one and the counterpart's. It lives as long as the id sequence,
/// so a reconnect keeps it while a restart or an explicit close renews it.
class ErmesSequenceEpoch {
  ErmesSequenceEpoch._(this.local);

  /// Identifier of our outbound id sequence.
  final String local;

  final Set<String> _superseded = {};
  String? _remote;

  /// Identifier of the counterpart's sequence; null until advertised.
  String? get remote => _remote;

  /// Records the [epoch] advertised by the counterpart.
  ErmesEpochChange observe(String epoch) {
    final known = _remote;
    if (epoch == known) {
      return ErmesEpochChange.same;
    }
    if (_superseded.contains(epoch)) {
      return ErmesEpochChange.superseded;
    }
    if (known != null) {
      _superseded.add(known);
    }
    _remote = epoch;
    return ErmesEpochChange.started;
  }
}

/// Factory of [ErmesSequenceEpoch].
class ErmesSequenceEpochFactory {
  ErmesSequenceEpochFactory._();

  /// Creates the epoch of a new outbound id sequence.
  static ErmesSequenceEpoch create(ErmesSequenceEpochInput input) =>
      ErmesSequenceEpoch._(input.local ?? const Uuid().v4());
}
