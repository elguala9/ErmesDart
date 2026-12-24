part of 'messages.dart';

/// Base data message
@JsonSerializable()
class MessageData implements MessageWithId, IErmesSerializable {
  /// Creates a data message with its id and raw payload.
  const MessageData({
    required this.id,
    required this.data,
  });

  /// Builds a [MessageData] from its JSON representation.
  factory MessageData.fromJson(
    Map<String, dynamic> json,
  ) =>
      _$MessageDataFromJson(json);

  /// Unique message identifier.
  @override
  final int id;

  /// Raw payload bytes carried by the message.
  @JsonKey(
    fromJson: _uint8ListFromJson,
    toJson: _uint8ListToJson,
  )
  final Uint8List data;

  /// Returns a copy of this message with the given fields replaced.
  MessageData copyWith({
    int? id,
    Uint8List? data,
  }) =>
      MessageData(
        id: id ?? this.id,
        data: data ?? this.data,
      );

  /// Serializes this message to its JSON representation.
  @override
  Map<String, dynamic> toJson() => _$MessageDataToJson(this);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MessageData &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          data == other.data;

  @override
  int get hashCode => Object.hash(id, data);

  @override
  String toString() =>
      'MessageData(id: $id, data: $data)';
}
