import 'dart:convert';
import 'dart:typed_data';

import 'package:iermes/iermes.dart';

/// Wire message kinds exchanged between test peers over the punched link.
enum DockerMsgType {
  /// Signals the sender is ready to begin the exchange.
  ready,

  /// A payload-bearing test message identified by its sequence number.
  testData,

  /// Acknowledgement of a received [testData] frame by sequence number.
  ack,

  /// Requests the peer to tear down the connection immediately.
  disconnectNow,

  /// Marks the end of the test run so the peer can shut down.
  endOfTests,

  /// Carries a peer's ECDH public key (in [MessageEnvelope.testName]) during
  /// the encrypted-scenario handshake.
  keyExchange,

  /// Plaintext confirmation that the sender has registered its decryption
  /// cipher, so the peer may safely start encrypting toward it.
  decryptReady,

  /// Carries a freshly rotated AES key (hex, in [MessageEnvelope.testName])
  /// for the rekey scenario; the receiver registers it as a decrypt cipher.
  newKey,

  /// P2 gap-detection: the responder lists the sequence numbers it is still
  /// missing (comma-separated, in [MessageEnvelope.testName]); the initiator
  /// resends exactly those and no others.
  requestMissing,

  /// P4 keepalive: idle-window traffic that only refreshes the NAT mapping.
  /// Neither side acks it; scenario handlers that are not keepalive ignore it.
  keepalive,

  /// Liveness probe sent by [rendezvous] to confirm the punched channel
  /// actually carries data; the peer's liveness handler echoes a
  /// [rendezvousPong]. Scenario handlers ignore both.
  rendezvousPing,

  /// Reply to a [rendezvousPing], proving a full round trip (our ping reached
  /// the peer and its reply reached us) so the rendezvous is genuinely live.
  rendezvousPong,
}

/// JSON-serialisable frame carrying a [DockerMsgType] plus optional test
/// name, sequence number and binary payload, used as the test wire format.
class MessageEnvelope {
  /// Creates an envelope of the given [type] with optional metadata/payload.
  const MessageEnvelope({
    required this.type,
    this.testName,
    this.seq,
    this.payload,
  });

  /// Reconstructs an envelope from its [encode]d UTF-8/JSON byte form.
  factory MessageEnvelope.decode(Uint8List bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>)
      throw FormatException('envelope is not a JSON object', decoded);
    return switch (decoded) {
      {'type': final String name} => _fromFields(name, decoded),
      _ => throw FormatException(
        'envelope has no string "type" field',
        decoded,
      ),
    };
  }

  static MessageEnvelope _fromFields(String name, Map<String, dynamic> map) {
    final testName = switch (map['test']) {
      final String value => value,
      null => null,
      _ => throw FormatException('envelope "test" must be a string', map),
    };
    final seq = switch (map['seq']) {
      final int value => value,
      null => null,
      _ => throw FormatException('envelope "seq" must be an int', map),
    };
    final payload = switch (map['payload']) {
      final String value => base64.decode(value),
      null => null,
      _ => throw FormatException('envelope "payload" must be a string', map),
    };
    return MessageEnvelope(
      type: DockerMsgType.values.firstWhere((e) => e.name == name),
      testName: testName,
      seq: seq,
      payload: payload,
    );
  }

  /// The kind of message this envelope represents.
  final DockerMsgType type;

  /// Optional free-form field: test label or handshake key material.
  final String? testName;

  /// Optional sequence number for ordered/ack-able frames.
  final int? seq;

  /// Optional binary payload for the frame.
  final Uint8List? payload;

  /// Serialises the envelope to UTF-8 JSON bytes for transmission.
  Uint8List encode() {
    final map = <String, Object?>{
      'type': type.name,
      if (testName != null) 'test': testName,
      if (seq != null) 'seq': seq,
      if (payload != null) 'payload': base64.encode(payload!),
    };
    return Uint8List.fromList(utf8.encode(jsonEncode(map)));
  }

  /// Compact one-line summary for verbose test logs: type, sequence,
  /// test name and a hex preview of the payload.
  String describe() {
    final parts = <String>['type=${type.name}'];
    if (seq != null) {
      parts.add('seq=$seq');
    }
    if (testName != null) {
      parts.add('test=$testName');
    }
    if (payload != null) {
      parts.add('payload=${payload!.length}B[${_hexPreview(payload!)}]');
    }
    return parts.join(' ');
  }

  /// Renders up to the first 16 bytes as spaced hex, appending an ellipsis
  /// when the payload is longer.
  static String _hexPreview(Uint8List bytes) {
    const maxBytes = 16;
    final shown = bytes.length <= maxBytes ? bytes : bytes.sublist(0, maxBytes);
    final hex = bytesToHex(shown, separator: ' ');
    return bytes.length <= maxBytes ? hex : '$hex …';
  }
}
