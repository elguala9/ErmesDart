import '../../iermes.dart';

/// Signaling server role of the orchestrator.
///
/// Exposes the signaling operations the orchestrator delegates to its
/// signaling server.
abstract class IOrcErmesSignaling {
  /// Get the unique identifier of the current user
  ///
  /// Returns the account ID
  Future<IdAccountType> getIdAccount();

  /// Check if connected to the signaling server
  ///
  /// Returns true if the connection is active
  Future<bool> isSignalingConnected();

  /// Publish the signal on the server
  Future<void> publishSignal();

  /// Register a callback for signaling errors
  ///
  /// [callback] Function to call when a signaling error occurs
  Future<void> onSignalingError(void Function(Object err) callback);

  /// Register a callback for when the signaling connection closes
  ///
  /// [callback] Function to call when the signaling connection closes
  Future<void> onSignalingClose(void Function() callback);
}
