import '../common/type_aliases.dart';
import 'socket_dto.dart';

/// Callback type for connection close events
typedef CloseCallback = void Function();

/// Callback type for requesting missing message IDs
typedef CallbackIdsToRequest = Future<void> Function(List<IdType> ids);

/// Callback type for generic signal reception
typedef OnSignalCallback<TSignal> = void Function(TSignal input);

/// Callback type for when a socket is ready
typedef SocketReadyCallback<SocketType> =
    void Function(SocketDto<SocketType> socket);

/// Callback invoked when the ECDH key exchange is completed
typedef CallbackOnKeyExchangeCompleted = void Function(IdAccountType peerId);
