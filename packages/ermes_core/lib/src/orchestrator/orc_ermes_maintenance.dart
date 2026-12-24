import 'package:ermes_signaling/ermes_signaling.dart';
import 'package:iermes/iermes.dart';
import 'package:meta/meta.dart';
import 'package:stun_shsp/stun_shsp.dart';

import '../peer_connection/ermes_connections_handler.dart';
import '../support/ermes_log.dart';
import '../support/exceptions.dart';
import 'orc_core_guard.dart';
import 'orc_ermes_callbacks.dart';
import 'orc_ermes_connections.dart';
import 'orc_ermes_passthrough.dart';

final _log = ermesLoggerFor('OrcErmesMaintenance');

/// Orchestrator-wide operations: save, destroy, signal publishing and socket
/// refresh.
mixin OrcErmesMaintenance
    on OrcErmesCallbacks, OrcErmesPassthrough, OrcErmesConnections
    implements IOrcErmes<BookData> {
  /// Persistence of the connections state.
  @protected
  ErmesConnectionsHandler get connectionsHandler;

  /// DI key this orchestrator was built under.
  @protected
  String get registryKey;

  /// Tears the orchestrator down step by step. Without [force] the first
  /// failing step aborts with a [CoreException]; with [force] a failing step
  /// is logged and the remaining steps still run.
  @override
  Future<void> destroy({bool force = false}) async {
    await _destroyStep(force, 'dispose connections', () async {
      await _disposeConnections(force);
    });
    clearMessageCallbacks();
    await _destroyStep(force, 'signaling handler', () async {
      await signalingHandler.destroy();
    });
    await _destroyStep(force, 'signaling server', () async {
      await signalingServer.destroy();
    });
    await _destroyStep(force, 'book service', () async {
      bookService.destroy();
    });
    await _destroyStep(force, 'connections handler', () async {
      connectionsHandler.clearAllConnections();
    });
  }

  Future<void> _disposeConnections(bool force) async {
    for (final held in connections.values) {
      await held.dispose(flushBeforeClose: !force);
    }
    connections.clear();
  }

  Future<void> _destroyStep(
    bool force,
    String name,
    Future<void> Function() step,
  ) async {
    try {
      await step();
    } on Object catch (e, stackTrace) {
      if (!force) {
        Error.throwWithStackTrace(
          CoreException('Failed to destroy OrcErmes ($name)', e),
          stackTrace,
        );
      }
      _log.warning(
        'Ignored failure during forced destroy ($name)',
        e,
        stackTrace,
      );
    }
  }

  @override
  Future<void> save() async => guardCoreOp(
    'Failed to save connections state',
    connectionsHandler.saveState,
  );

  @override
  Future<void> publishSignal() =>
      guardCoreOp('Failed to publish signal', () async {
        await newConnectionOpener().publishOwnSignal(null);
      });

  @override
  Future<void> refreshSocket() =>
      guardCoreOp('Failed to refresh socket', () async {
        // Best-effort per family: a host without IPv6 must not block the
        // IPv4 refresh (and vice versa). A no-op when this OrcErmes was built
        // outside the registry (nothing to migrate there).
        await Future.wait([
          _tryMigrate(() => migrateStunShspSocketIpv4(key: registryKey)),
          _tryMigrate(() => migrateStunShspSocketIpv6(key: registryKey)),
        ]);

        // Rediscover our public addresses via STUN (inside `createSignal`) and
        // republish: once as a broadcast, then targeted at every peer.
        await republishOwnSignals();
      });

  /// Republishes our signal as a broadcast, then toward every connected peer.
  @protected
  Future<void> republishOwnSignals() async {
    final opener = newConnectionOpener();
    await refreshOwnSignal(opener, null);
    for (final peer in List.of(connections.keys)) {
      await refreshOwnSignal(opener, peer);
    }
  }

  Future<void> _tryMigrate(Future<IStunShspHandler> Function() migrate) async {
    try {
      await migrate();
    } on Object {
      // Best-effort: this family's migration is retried on the next call.
    }
  }
}
