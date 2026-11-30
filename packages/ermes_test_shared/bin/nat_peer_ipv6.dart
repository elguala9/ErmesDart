// Docker IPv6 end-to-end test (one side). Two containers on an IPv6-enabled
// Docker network bind their ULA address, rendezvous through a shared
// directory (no public relay / STUN over IPv6 in Docker) and exchange data
// frames over an IPv6-only Ermes Connection. Exits 0 only on full success.
// ignore_for_file: avoid_print

import 'dart:io';

import 'package:ermes_core_init/ermes_core_init.dart';
import 'package:ermes_test_shared/ermes_test_shared.dart';

/// Entry point: prints PASS/FAIL and exits with the matching status code.
Future<void> main() async {
  try {
    final c = Ipv6PeerConfig.fromEnv();
    print('[IPV6-${c.role}] self=[${c.selfAddress}]:${c.port}');
    registerErmesStorageHandlers();
    final orc = await createIpv6Orc(c);
    await ipv6Connect(orc, c.peerId, const Duration(seconds: 90));
    ipv6ExpectFamily(orc, c.peerId);
    print('[IPV6-${c.role}] IPv6 Connection open');
    await ipv6Exchange(orc, c.peerId, const Duration(seconds: 90));
    ipv6ExpectFamily(orc, c.peerId);
    await orc.destroy(force: true);
    print('[IPV6-${c.role}] RESULT: PASS');
    exit(0);
  } on Object catch (e, st) {
    stderr
      ..writeln('[IPV6] RESULT: FAIL -> $e')
      ..writeln(st);
    exit(1);
  }
}
