import 'dart:async';
import 'dart:io';

import 'package:stun_shsp/stun_shsp.dart';

import 'fresh_socket_stun.dart';

/// Number of STUN attempts for the primary (IPv4) family and the legacy path.
const int primaryStunAttempts = 5;

/// Base back-off in milliseconds: the wait after attempt `n` is
/// `base * (n + 1)`.
const int stunBackoffBaseMs = 500;

/// Runs a STUN request up to [attempts] times until [pick] yields an address.
///
/// Failed requests and responses that [pick] rejects (returns `null`) are
/// retried after a linear back-off. No wait follows the last attempt.
Future<PublicAddress?> retryStunRequest(
  IStunShspHandler handler,
  PublicAddress? Function(StunResponse response) pick, {
  int attempts = primaryStunAttempts,
}) async {
  for (var attempt = 0; attempt < attempts; attempt++) {
    try {
      final address = pick(await handler.performStunRequest());
      if (address != null) {
        return address;
      }
    } on Exception {
      // Request failed; retry below.
    }
    if (attempt < attempts - 1) {
      await Future<void>.delayed(
        Duration(milliseconds: stunBackoffBaseMs * (attempt + 1)),
      );
    }
  }
  return null;
}

/// Returns the endpoint mapped for [family] in [response], or `null` when that
/// family is not mapped.
PublicAddress? addressFor(StunResponse response, InternetAddressType family) {
  final ip = response.publicIp(family);
  final port = response.publicPort(family);
  if (ip != null && ip.isNotEmpty && port != null) {
    return (publicIp: ip, publicPort: port);
  }
  return null;
}
