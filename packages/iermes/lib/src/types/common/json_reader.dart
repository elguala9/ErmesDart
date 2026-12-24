// ignore_for_file: avoid_classes_with_only_static_members
import '../../exceptions/ermes_exception.dart';

/// Typed readers for fields of a decoded JSON object.
///
/// Each reader checks the runtime type with `is` and throws
/// [ErmesSerializationException] when a required field is absent or has the
/// wrong type, so malformed remote data never surfaces as a raw `TypeError`.
/// Readers whose name starts with `optional` return null for an absent or
/// null field, and still throw when the field is present with a wrong type.
abstract final class JsonReader {
  /// Reads a required string field.
  static String string(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is String) {
      return value;
    }
    throw _mistyped(key, 'a string');
  }

  /// Reads an optional string field.
  static String? optionalString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) {
      return null;
    }
    if (value is String) {
      return value;
    }
    throw _mistyped(key, 'a string');
  }

  /// Reads a required integer field (any JSON number, truncated to int).
  static int integer(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is num) {
      return value.toInt();
    }
    throw _mistyped(key, 'a number');
  }

  /// Reads an optional integer field.
  static int? optionalInteger(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) {
      return null;
    }
    if (value is num) {
      return value.toInt();
    }
    throw _mistyped(key, 'a number');
  }

  /// Reads a required JSON object field.
  static Map<String, dynamic> map(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is Map<String, dynamic>) {
      return value;
    }
    throw _mistyped(key, 'an object');
  }

  /// Reads a required ISO-8601 date-time string field.
  static DateTime dateTime(Map<String, dynamic> json, String key) {
    final parsed = DateTime.tryParse(string(json, key));
    if (parsed != null) {
      return parsed;
    }
    throw _mistyped(key, 'an ISO-8601 date-time');
  }

  /// Reads an optional ISO-8601 date-time string field.
  static DateTime? optionalDateTime(Map<String, dynamic> json, String key) {
    final raw = optionalString(json, key);
    if (raw == null) {
      return null;
    }
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) {
      return parsed;
    }
    throw _mistyped(key, 'an ISO-8601 date-time');
  }

  static ErmesSerializationException _mistyped(String key, String expected) =>
      ErmesSerializationException('Field "$key" must be $expected');
}
