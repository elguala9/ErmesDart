import 'package:ermes_test_shared/ermes_test_shared.dart';

import 'docker_test_exception.dart';
import 'docker_test_runner.dart';

/// A remote peer this container must open a connection to.
typedef PeerLink = ({String name, String pubkey});

/// Opens a connection to [link] and records it as `connect_to_<name>`,
/// failing if the peer does not show up in the connection list.
Future<void> connectTo(
  IOrcErmes<BookData> orc,
  DockerTestRunner runner,
  PeerLink link,
) => runner.run('connect_to_${link.name.toLowerCase()}', () async {
  await orc.openConnection(link.pubkey);
  final conns = await orc.getConnections();
  if (!conns.contains(link.pubkey)) {
    throw DockerTestException('${link.name} not in connections');
  }
});
