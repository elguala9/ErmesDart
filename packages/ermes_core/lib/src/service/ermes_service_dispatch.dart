part of 'ermes_service.dart';

/// Private construction and dispatch helpers of [ErmesService].
extension _ErmesServiceDispatch on ErmesService {
  /// Builds the sync of this transport over [epoch], or a new one.
  ErmesSequenceSync _createSequenceSync(ErmesSequenceEpoch? epoch) =>
      ErmesSequenceSyncFactory.create(
        ErmesSequenceSyncInput(
          epoch: epoch ??
              ErmesSequenceEpochFactory.create(const ErmesSequenceEpochInput()),
          idHandler: _idHandler,
          messageControl: ermesMessageControlService,
        ),
      );

  /// Builds the controller driving missing-message retransmission.
  MissingMessagesController _createMissingController() =>
      MissingMessagesController(
        controlService: ermesMessageControlService,
        sendRepo: ermesSendRepo,
        idHandler: _idHandler,
        threshold: ErmesProtocolParameters.current.missingMessagesThreshold,
        isOpen: () => !isConnectionClosed && isOpen(),
      );

  /// Builds the scheduler of the periodic acknowledge (RFC section 9.2).
  AcknowledgeScheduler _createAckScheduler() => AcknowledgeScheduler(
        sendAcknowledge: sendAcknowledge,
        currentId: _idHandler.getCurrent,
        threshold: ErmesProtocolParameters.current.missingMessagesThreshold,
        isOpen: () => !isConnectionClosed && isOpen(),
      );

  /// Starts the periodic work: the retransmission sweep (RFC 10.2), and
  /// the missing-id check and acknowledge on [intervalMs], both of which
  /// need message control to be meaningful.
  void _startPeriodicChecks(int? intervalMs) {
    if (intervalMs == null) {
      return;
    }
    ermesSendRepo.retention.startSweep();
    if (ermesMessageControlService == null) {
      return;
    }
    _missing.start(intervalMs);
    _ack.start(intervalMs);
  }

  /// Stops everything [_startPeriodicChecks] started.
  void _stopPeriodicChecks() {
    _missing.stop();
    _ack.stop();
    ermesSendRepo.retention.stopSweep();
  }

  /// After each processed data message: counts it towards the threshold
  /// acknowledge and runs the threshold missing-id check (fire-and-forget:
  /// never stall inbound on an outbound request).
  void _onDataProcessed() {
    if (ermesMessageControlService != null) {
      _ack.onDataReceived();
    }
    unawaited(checkAndRequestMissingMessages());
  }

  /// Dispatches an incoming service message to the appropriate handler.
  void _handleServiceMessage(ServiceMessage mess) {
    switch (mess) {
      case ServiceMessageConnectionClose():
        _repository.destroy(force: true);
        notifyRemoteClose();
      case ServiceMessageControl():
        unawaited(_missing.handleMissingMessages());
      case ServiceMessageAcknowledge():
        _missing.handleAcknowledge(mess);
      case ServiceMessageArrayRequest(:final arrayId):
        unawaited(_missing.sendMissingMessages(arrayId));
      case ServiceMessageGone(:final arrayId):
        ermesReadRepo.handleGone(arrayId); // never answered (RFC 10.2)
      case ServiceMessageVersion():
        versionNegotiation?.onAdvert(mess);
      case ServiceMessageNewKey():
        handleNewKeyMessage(mess, _repository.cipherKey);
        notifyNewKey(mess);
      case ServiceMessageNewPubKey():
        notifyNewPubKey(mess); // re-derived by the listener (RFC 8.6)
    }
  }
}
