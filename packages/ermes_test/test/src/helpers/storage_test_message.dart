import 'package:iermes/iermes.dart';
import 'typed_as.dart';

/// A minimal [StorageType] with an integer [id] and a text [content].
///
/// Shared by the storage tests whose message shape is exactly `{id, content}`.
/// Tests that need extra fields keep their own message class.
class StorageTestMessage implements StorageType {
  const StorageTestMessage({required this.id, required this.content});

  factory StorageTestMessage.fromJson(Map<String, dynamic> json) =>
      StorageTestMessage(
        id: typedAs<int>(json['id']),
        content: typedAs<String>(json['content']),
      );

  @override
  final int id;
  final String content;

  @override
  Map<String, dynamic> get json => {'id': id, 'content': content};

  @override
  Map<String, dynamic> toJson({bool includePrivate = false}) => json;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StorageTestMessage && id == other.id && content == other.content;

  @override
  int get hashCode => Object.hash(id, content);
}
