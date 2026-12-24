import 'dart:convert';

/// Decodes [bytes] as UTF-8 JSON and returns the top-level object.
///
/// Throws a [FormatException] when the document is not a JSON object.
Map<String, dynamic> decodeJsonObject(List<int> bytes) {
  final decoded = jsonDecode(utf8.decode(bytes));
  if (decoded is! Map<String, dynamic>) {
    throw FormatException('expected a JSON object', decoded);
  }
  return decoded;
}
