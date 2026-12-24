import 'dart:async';

import 'package:callback_handler/callback_handler.dart';
import 'package:iermes/iermes.dart';
import 'package:meta/meta.dart';
import 'package:singleton_manager/singleton_manager.dart';

/// Service coordinating message-control tracking on top of a repository.
@dependencyInjectable
class ErmesMessageControlService implements IErmesMessageControlService {
  /// Creates a service wired to [repository], registering the internal
  /// missing-IDs callback.
  ErmesMessageControlService(this.repository) {
    repository.setCallbackIdsToRequest(_handleIdsToRequest);
  }

  // ignore: avoid_unused_constructor_parameters, // GENERATED CODE - DO NOT MODIFY BY HAND
  factory ErmesMessageControlService.dependencyInjectionFactory({String key = 'default', String subkey = 'default'}) { // GENERATED CODE - DO NOT MODIFY BY HAND
    final repository = RegistryManager.instance.getInstance<IErmesMessageControlRepository>(key: key); // GENERATED CODE - DO NOT MODIFY BY HAND

    return ErmesMessageControlService( // GENERATED CODE - DO NOT MODIFY BY HAND
      repository, // GENERATED CODE - DO NOT MODIFY BY HAND
    ); // GENERATED CODE - DO NOT MODIFY BY HAND
  } // GENERATED CODE - DO NOT MODIFY BY HAND

  /// Repository backing this service's message-control state.
  @protected
  final IErmesMessageControlRepository repository;

  /// Callback handler for external ID request listeners
  late final CallbackHandler<List<IdType>, Future<void>> _idsToRequestHandler =
      CallbackHandler<List<IdType>, Future<void>>();

  /// Forwards an incoming [id] to the repository for tracking.
  @override
  void idArrived(IdType id) {
    repository.idArrived(id);
  }

  /// Forwards a gone [id] so it is no longer requested (RFC 10.2).
  @override
  void idGone(IdType id) => repository.idGone(id);

  /// Forwards the counterpart's current id (RFC section 9.2).
  @override
  void counterpartCurrentId(IdType id) => repository.counterpartCurrentId(id);

  /// Forwards the start of a new counterpart id sequence (RFC section 5).
  @override
  void startFrom(IdType firstId) => repository.startFrom(firstId);

  /// Returns the list of IDs that still need to be requested.
  @override
  Future<List<IdType>> idsToRequest() => repository.idsToRequest();

  /// Returns the count of currently missing IDs.
  @override
  int numberOfMissingIds() => repository.numberOfMissingIds();

  /// Legacy API: clears existing listeners and registers a single [callback].
  @override
  void setCallbackIdsToRequest(CallbackIdsToRequest callback) {
    _idsToRequestHandler
      ..clear()
      ..register(callback);
  }

  /// Register a listener for IDs to request
  void addIdsToRequestListener(CallbackIdsToRequest callback) {
    _idsToRequestHandler.register(callback);
  }

  /// Remove a listener for IDs to request
  void removeIdsToRequestListener(CallbackIdsToRequest callback) {
    _idsToRequestHandler.unregister(callback);
  }

  /// Clear all IDs to request listeners
  void clearIdsToRequestListeners() {
    _idsToRequestHandler.clear();
  }

  /// Invokes all registered external listeners and waits for their futures.
  Future<void> _handleIdsToRequest(List<IdType> ids) async {
    final results = _idsToRequestHandler.call(ids);
    if (results.isNotEmpty) {
      await Future.wait(results.values);
    }
  }

  /// Clears the tracked set of missing IDs.
  @override
  Future<void> clear() => repository.clear();

  /// Resets all message-control state in the repository.
  @override
  Future<void> destroy() => repository.destroy();

  /// Returns the highest sequential ID received so far.
  @override
  IdType? getLastReceivedId() => repository.getLastReceivedId();
}
