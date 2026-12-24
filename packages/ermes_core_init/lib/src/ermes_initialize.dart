import 'package:ermes_signaling/ermes_signaling.dart' show BookData;
import 'package:iermes/iermes.dart';
import 'package:singleton_manager/singleton_manager.dart';

import 'ermes_injector.dart';

/// Registers the whole Ermes stack under [key] and returns the orchestrator.
///
/// All options live on [injector], the single input of the composition root.
/// Pass a distinct [key] per peer to run several stacks side by side.
Future<IOrcErmes<BookData>> initializeErmes({
  String key = 'default',
  ErmesInjector injector = const ErmesInjector(),
}) async {
  await injector.register(key: key);
  return getIOrcErmes(key: key);
}

/// Resolves the orchestrator registered under [key].
IOrcErmes<BookData> getIOrcErmes({String key = 'default'}) =>
    RegistryManager.instance.getInstance<IOrcErmes<BookData>>(key: key);
