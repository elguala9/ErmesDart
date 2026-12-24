part of 'service_messages.dart';

/// ERMES version advert (reason: 'v'), RFC ermes-protocol section 7.1.
///
/// The first service message each peer sends on a new connection carries
/// the single highest "X.Y" the sender supports. [ack] is true when the
/// sender has already received the counterpart's advert, so the receiver
/// does not need to answer it with its own advert.
///
/// [epoch] and [firstId] (RFC section 5) identify the sender's id sequence;
/// they are meaningful only together and are null when the peer sent
/// neither, or an unusable pair.
final class ServiceMessageVersion extends ServiceMessage {
  /// Creates a version advert for [version].
  const ServiceMessageVersion({
    required super.id,
    required this.version,
    this.ack = false,
    this.epoch,
    this.firstId,
  });

  /// Builds a [ServiceMessageVersion] from JSON; throws
  /// [ErmesSerializationException] when `version` is absent or malformed.
  factory ServiceMessageVersion.fromJson(Map<String, dynamic> json) {
    final raw = json['version'];
    if (raw == null) {
      throw ErmesSerializationException('Version advert without "version"');
    }
    final ack = json['ack'];
    final epoch = json['epoch'];
    final firstId = json['firstId'];
    final hasSequence =
        epoch is String && epoch.isNotEmpty && firstId is int && firstId >= 0;
    return ServiceMessageVersion(
      id: JsonReader.integer(json, 'id'),
      version: ProtocolVersion.parse(raw),
      ack: ack is bool && ack,
      epoch: hasSequence ? epoch : null,
      firstId: hasSequence ? firstId : null,
    );
  }

  /// Wire value of the `reason` field.
  static const String reason = 'v';

  /// Highest version the sender supports.
  final ProtocolVersion version;

  /// Whether the sender already holds the receiver's advert.
  final bool ack;

  /// Random identifier of the sender's id sequence.
  final String? epoch;

  /// First id to expect from the sender when [epoch] is not known yet.
  final int? firstId;

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'reason': reason,
        'version': version.toString(),
        'ack': ack,
        if (epoch != null) 'epoch': epoch,
        if (firstId != null) 'firstId': firstId,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServiceMessageVersion &&
          id == other.id &&
          version == other.version &&
          ack == other.ack &&
          epoch == other.epoch &&
          firstId == other.firstId;

  @override
  int get hashCode => Object.hash(id, version, ack, epoch, firstId);

  @override
  String toString() =>
      'ServiceMessageVersion(id: $id, version: $version, ack: $ack, '
      'epoch: $epoch, firstId: $firstId)';
}
