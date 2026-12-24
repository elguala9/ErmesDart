import 'dart:math';
import 'dart:typed_data';

/// Reflexive (public) IP/port pair carried by a XOR-MAPPED-ADDRESS attribute.
typedef StunBindingAddress = ({String ip, int port});

/// STUN magic cookie (RFC 5389 section 6).
const int stunMagicCookie = 0x2112A442;

/// Upper 16 bits of [stunMagicCookie], used to XOR the mapped port.
const int stunMagicCookieHigh = 0x2112;

/// STUN header length in bytes.
const int stunHeaderLength = 20;

/// STUN Binding Request message type.
const int stunBindingRequestType = 0x0001;

/// STUN Binding Success Response message type.
const int stunBindingSuccessType = 0x0101;

/// XOR-MAPPED-ADDRESS attribute type.
const int stunAttrXorMappedAddress = 0x0020;

/// Length of a XOR-MAPPED-ADDRESS IPv4 value (reserved, family, port, IP).
const int _xorMappedIpv4Length = 8;

/// Length of the random transaction id, the tail of the STUN header.
const int stunTransactionIdLength = 12;

/// Maximum time to wait for a Binding response before giving up.
const Duration stunQueryTimeout = Duration(seconds: 3);

/// Builds a STUN Binding Request with a random 96-bit transaction id.
Uint8List buildStunBindingRequest() {
  final rng = Random();
  final txId = Uint8List.fromList(
    List<int>.generate(stunTransactionIdLength, (_) => rng.nextInt(256)),
  );
  return Uint8List(stunHeaderLength)
    ..[0] = stunBindingRequestType >> 8
    ..[1] = stunBindingRequestType & 0xFF
    ..[4] = stunMagicCookie >> 24
    ..[5] = (stunMagicCookie >> 16) & 0xFF
    ..[6] = (stunMagicCookie >> 8) & 0xFF
    ..[7] = stunMagicCookie & 0xFF
    ..setRange(
      stunHeaderLength - stunTransactionIdLength,
      stunHeaderLength,
      txId,
    );
}

/// Extracts the reflexive IPv4 address from a Binding Success Response.
///
/// Returns null when [data] is not a Binding Success Response or carries no
/// well-formed XOR-MAPPED-ADDRESS (IPv4) attribute.
StunBindingAddress? parseXorMappedAddress(Uint8List data) {
  if (data.length < stunHeaderLength) {
    return null;
  }
  final type = (data[0] << 8) | data[1];
  if (type != stunBindingSuccessType) {
    return null;
  }
  var off = stunHeaderLength;
  while (off + 4 <= data.length) {
    final attrType = (data[off] << 8) | data[off + 1];
    final attrLen = (data[off + 2] << 8) | data[off + 3];
    final valueStart = off + 4;
    if (attrType == stunAttrXorMappedAddress &&
        attrLen >= _xorMappedIpv4Length &&
        valueStart + _xorMappedIpv4Length <= data.length) {
      return _decodeXorMapped(data, valueStart);
    }
    off = valueStart + attrLen + (4 - attrLen % 4) % 4;
  }
  return null;
}

StunBindingAddress _decodeXorMapped(Uint8List data, int valueStart) {
  final port =
      ((data[valueStart + 2] << 8) | data[valueStart + 3]) ^
      stunMagicCookieHigh;
  final addr =
      ((data[valueStart + 4] << 24) |
          (data[valueStart + 5] << 16) |
          (data[valueStart + 6] << 8) |
          data[valueStart + 7]) ^
      stunMagicCookie;
  final ip =
      '${(addr >> 24) & 0xFF}.${(addr >> 16) & 0xFF}'
      '.${(addr >> 8) & 0xFF}.${addr & 0xFF}';
  return (ip: ip, port: port);
}
