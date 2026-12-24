import 'package:cryptdart/cryptdart.dart' show IKeyExchange;
import 'package:ermes_cipher/ermes_cipher.dart';
import 'package:iermes/iermes.dart';
import 'package:stun_shsp/stun_shsp.dart';

/// Points the STUN handler under [key] at [host]:[port]. The `ipv4` handler is
/// required and its absence throws; the `ipv6` handler is optional: a host
/// without IPv6 simply has none registered.
void configureStunServers({
  required String key,
  required String host,
  required int port,
}) {
  final registry = RegistryManager.instance;
  final ipv4 = registry.getInstanceNullable<IStunShspHandler>(
    key: key,
    subkey: 'ipv4',
  );
  if (ipv4 == null) {
    throw ErmesNetworkException(
      'No ipv4 STUN handler registered under key "$key": '
      'configure STUN requires the signaling stack to be initialised first',
    );
  }
  ipv4.setStunServer(host, port);
  registry
      .getInstanceNullable<IStunShspHandler>(key: key, subkey: 'ipv6')
      ?.setStunServer(host, port);
}

/// Registers the cipher graph unless a key pair is already present under
/// [key], preserving the previous "only initialise if absent" behaviour so a
/// caller that supplied its own identity keeps it.
Future<void> registerCipherIfAbsent({
  required String key,
  IKeyExchange? keyExchange,
}) async {
  final existing = RegistryManager.instance.getInstanceNullable<IKeyExchange>(
    key: key,
  );
  if (existing != null) {
    return;
  }
  await ErmesCipherInjector(
    keyExchange: keyExchange,
  ).registerAllSingletonsErmesCipherAsync(key: key);
}

/// Tells `OrcErmes` whether to encrypt, based on whether a key pair actually
/// made it into the registry. Without this the orchestrator defaults to
/// encryption-on and then has no key to derive shared secrets from.
void registerEncryptionFlag({required String key}) {
  final registry = RegistryManager.instance;
  final hasKeyExchange =
      registry.getInstanceNullable<IKeyExchange>(key: key) != null;
  registry.setInstance<bool>(hasKeyExchange, key: key);
}
