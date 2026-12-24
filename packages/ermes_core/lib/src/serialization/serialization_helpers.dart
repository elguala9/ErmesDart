import 'dart:convert';
import 'dart:typed_data';

import 'package:iermes/iermes.dart';

import 'serialization_registry.dart';

/// Deserializes UTF-8 encoded JSON bytes into the registered Ermes type [T].
///
/// Dispatches through [SerializationRegistry] so the same call site works
/// for any registered message type. Throws [ErmesValidationException] when
/// [T] is not registered, and [ErmesSerializationException] when the payload
/// is not a JSON object or the registered factory does not produce a [T].
T uint8ArrayToObject<T>(Uint8List data) {
  final decoded = _decodeJsonObject(data);
  final factory = SerializationRegistry.getFactory<T>();
  return switch (factory(decoded)) {
    final T value => value,
    _ => throw ErmesSerializationException(
        'Registered factory did not produce an instance of $T',
      ),
  };
}

/// Decodes [data] as UTF-8 JSON and checks that the root is an object.
Map<String, dynamic> _decodeJsonObject(Uint8List data) {
  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(data));
  } on FormatException catch (e) {
    throw ErmesSerializationException('Malformed JSON payload', e);
  }
  if (decoded is! Map<String, dynamic>) {
    throw ErmesSerializationException('JSON payload is not an object');
  }
  return decoded;
}

/// Identity helper kept for API compatibility with older call sites that
/// expected an explicit `Uint8List -> Uint8List` conversion step.
Uint8List uint8ArrayToArrayBuffer(Uint8List data) => data;
