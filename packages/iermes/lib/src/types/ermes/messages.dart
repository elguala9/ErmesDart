import 'dart:typed_data';

import 'package:json_annotation/json_annotation.dart';

import '../converters/converters.dart';
import 'message_enums.dart';
import 'message_type.dart';

part 'chunk_info.dart';
part 'chunk_message.dart';
part 'internal_message.dart';
part 'message_data.dart';
part 'messages.g.dart';

// Helper functions for Uint8List JSON conversion
/// Decodes a base64 string into raw bytes for JSON deserialization.
Uint8List _uint8ListFromJson(String json) =>
    const Uint8ListConverter().fromJson(json);

/// Encodes raw bytes into a base64 string for JSON serialization.
String _uint8ListToJson(Uint8List data) =>
    const Uint8ListConverter().toJson(data);
