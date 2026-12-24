import 'dart:async';

import 'package:stun_shsp/stun_shsp.dart'
    show IStunShspHandler, RegistryManager;

import '../bootstrap/nat_test_protocol.dart';

/// Keeps THIS peer's shared SHSP NAT mapping alive for [duration] by firing a
/// STUN binding request on the shared socket every
/// [NatTestProtocol.rendezvousKeepWarmInterval].
///
/// Used across the raw outage sleep in `ReconnectBreaks.longOutage`, where the
/// connection is torn down and NO [ErmesPeer] is registered — so the
/// per-attempt liveness keep-warm cannot run and its peer ping would throw
/// anyway. Without this refresh the socket sits 100% idle for the whole outage
/// (up to ~660s), the NAT evicts its mapping, and the post-outage re-punch
/// starts cold against a dead pinhole — which a port-restricted NAT never
/// traverses. A STUN keepalive holds the same external port so the peer dials
/// a live mapping when it returns. Best-effort: never throws.
Future<void> keepNatMappingWarm(Duration duration) async {
  final sw = Stopwatch()..start();
  while (sw.elapsed < duration) {
    await refreshOwnNatMapping();
    await Future<void>.delayed(NatTestProtocol.rendezvousKeepWarmInterval);
  }
}

/// Fires a single STUN binding request on the shared SHSP socket to refresh the
/// local NAT mapping the owner signal advertises. Best-effort: a failed probe
/// (STUN server unreachable, socket settling) just skips this tick's refresh.
///
/// Uses [IStunShspHandler.pingStunServer] and NOT `performStunRequest`: the
/// latter caches its first response and returns it instantly on every later
/// call WITHOUT sending anything, so it emits no packet on the SHSP socket and
/// is useless as a keepalive. `pingStunServer` bypasses the cache and always
/// emits a fresh STUN binding request on the SHSP data socket.
///
/// Warms BOTH IP families: discovery is IPv6-first (falling back to IPv4), so
/// the owner signal can advertise either family depending on the host.
/// stun_shsp 0.4.0 registers one handler per family under its own subkey; a
/// family that never bound a socket simply has no entry, hence the nullable
/// lookup.
Future<void> refreshOwnNatMapping() async {
  for (final subkey in const ['ipv6', 'ipv4']) {
    try {
      await RegistryManager.instance
          .getInstanceNullable<IStunShspHandler>(subkey: subkey)
          ?.pingStunServer();
    } on Object {
      // Best-effort keepalive: the mapping stays as warm as the last
      // successful probe left it; the next tick retries.
    }
  }
}
