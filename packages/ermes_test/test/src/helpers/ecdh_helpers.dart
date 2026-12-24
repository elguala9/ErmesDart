import 'package:ermes_cipher/ermes_cipher.dart';
import 'package:iermes/iermes.dart';

/// Narrows an [IECDHKeyExchangeService] produced by a factory that returns
/// the interface to the concrete [ECDHKeyExchangeService].
///
/// Throws a [StateError] when the instance has any other runtime type.
ECDHKeyExchangeService asEcdhService(IECDHKeyExchangeService exchange) {
  if (exchange is! ECDHKeyExchangeService) {
    throw StateError(
      'expected ECDHKeyExchangeService, got ${exchange.runtimeType}',
    );
  }
  return exchange;
}
