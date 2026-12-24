import 'package:iermes/iermes.dart';

import '../repository/ermes_read_repo_gone.dart';
import 'ermes_sequence_epoch.dart';

/// Input of [ErmesSequenceSyncFactory].
class ErmesSequenceSyncInput {
  /// Creates the input for one transport of a Connection.
  const ErmesSequenceSyncInput({
    required this.epoch,
    required this.idHandler,
    this.messageControl,
  });

  /// Epochs of the Connection, kept across reconnects.
  final ErmesSequenceEpoch epoch;

  /// Outbound id sequence.
  final IIdHandlerService idHandler;

  /// Inbound gap tracking, when enabled.
  final IErmesMessageControlService? messageControl;
}

/// Aligns the inbound state with the counterpart's id sequence (RFC section
/// 5): an advert carrying an epoch not seen before means the counterpart
/// started a new sequence, so the inbound state restarts from its `firstId`.
/// Our outbound sequence is never reset.
class ErmesSequenceSync {
  ErmesSequenceSync._(this._input) : _firstId = _input.idHandler.getCurrent();

  final ErmesSequenceSyncInput _input;
  IdType _firstId;

  /// Whether an epoch was already applied on this transport.
  bool _applied = false;

  /// Epoch of our outbound sequence, advertised to the counterpart.
  String get localEpoch => _input.epoch.local;

  /// First id a counterpart that does not know [localEpoch] must expect.
  IdType get firstId => _firstId;

  /// Applies [message] when it is an advert; must run before its id is
  /// recorded. Returns false when the frame must be dropped (late advert of
  /// a replaced sequence). An advert without epoch changes nothing.
  bool admit(
    MessageType message,
    ErmesChunkGroups chunkGroups,
    Set<String> processedHashes,
  ) {
    final advert = message.asService();
    if (advert is! ServiceMessageVersion) {
      return true;
    }
    final epoch = advert.epoch;
    final first = advert.firstId;
    if (epoch == null || first == null) {
      return true;
    }
    final change = _input.epoch.observe(epoch);
    if (change == ErmesEpochChange.started) {
      _input.messageControl?.startFrom(first);
      chunkGroups.clear();
      if (_applied) {
        // Restart under a live transport. Before the first advert the hashes
        // belong to frames held for negotiation and must be kept.
        processedHashes.clear();
        _firstId = _input.idHandler.getCurrent();
      }
    }
    _applied = true;
    return change != ErmesEpochChange.superseded;
  }
}

/// Factory of [ErmesSequenceSync].
class ErmesSequenceSyncFactory {
  ErmesSequenceSyncFactory._();

  /// Creates the sync of a transport that is about to start advertising.
  static ErmesSequenceSync create(ErmesSequenceSyncInput input) =>
      ErmesSequenceSync._(input);
}
