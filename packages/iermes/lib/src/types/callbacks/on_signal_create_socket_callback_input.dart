import '../../../iermes.dart';

/// Input passed to [OnSignalCreateSocketCallback] when a signal arrives
class OnSignalCreateSocketCallbackInput {
  /// Creates callback input
  const OnSignalCreateSocketCallbackInput({
    required this.peer,
    required this.ermesService,
  });

  /// The peer identifier
  final IdAccountType peer;

  /// The Ermes service instance, typed as [IErmesService]
  final IErmesService ermesService;
}
