import 'package:ermes_signaling/ermes_signaling.dart';
import 'package:iermes/iermes.dart';

/// Advertises a fixed, directly reachable IPv6 endpoint and no IPv4 one.
///
/// Public STUN is not reachable over IPv6 inside a Docker network, so the
/// container's own ULA address is published instead of a STUN mapping.
class Ipv6SignalHandler extends ErmesSignalingHandler {
  /// Creates a handler advertising [address]:[port].
  Ipv6SignalHandler(
    super.handler,
    super.shspSocket,
    super.bookService, {
    required this.address,
    required this.port,
  }) : super.create();

  /// Advertised IPv6 address.
  final String address;

  /// Advertised UDP port.
  final int port;

  @override
  Future<ISignalErmes> createSignal([
    IdAccountType? remotePeerId,
    String? localPublicKey,
    String? localIdSignaling,
  ]) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    return SignalErmes(
      idSignaling: localIdSignaling ?? 'ipv6',
      ipv4: '',
      ipv4Port: '',
      ipv6: address,
      ipv6Port: port.toString(),
      publicKey: localPublicKey ?? '',
      epochTimestampStartConversation: now,
      epochTimestampExpireConversation: now + 600,
    );
  }
}
