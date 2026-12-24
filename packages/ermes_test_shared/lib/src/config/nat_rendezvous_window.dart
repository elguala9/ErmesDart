import 'package:iermes/iermes.dart';
import 'package:stun_shsp/stun_shsp.dart' show RegistryManager;

import '../bootstrap/nat_test_protocol.dart';

/// The synchronized dial window carried in a signal's interval fields.
///
/// [periodSec] is how often a window opens; [openSec] is how long it stays
/// open. Both values come from the signal each peer publishes, so the two
/// sides agree on the same windows.
class RendezvousWindow {
  /// Creates a window with the given period and open duration, in seconds.
  const RendezvousWindow(this.periodSec, this.openSec);

  /// How often, in seconds, a dial window opens.
  final int periodSec;

  /// How long, in seconds, each window stays open for a dial.
  final int openSec;
}

/// Current UTC time as whole seconds since the Unix epoch.
int nowEpochSeconds() => DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;

/// Reads the interval window THIS peer publishes in its own signal, so the
/// rendezvous is governed by the exact values carried on the wire. Falls
/// back to the protocol defaults before the first signal is published (the
/// defaults match `createSignal`, so behaviour is identical either way).
Future<RendezvousWindow> resolveRendezvousWindow() async {
  try {
    final repo = RegistryManager.instance
        .getInstance<IErmesSignalingRepository<ISignalErmes>>();
    final own = await repo.getSignalOwner();
    if (own.secondsIntervalOpening > 0 && own.secondsIntervalWindow > 0) {
      return RendezvousWindow(
        own.secondsIntervalOpening,
        own.secondsIntervalWindow,
      );
    }
  } on Object {
    // Own signal not published yet — use the defaults both sides agree on.
  }
  return const RendezvousWindow(
    NatTestProtocol.windowPeriodSeconds,
    NatTestProtocol.windowOpenSeconds,
  );
}

/// Periods per rendezvous slot. Attempts start only on periods whose index
/// is a multiple of this, an absolute grid both peers derive from the epoch.
/// An attempt (signal wait + dial + confirm) can outlast one period; pacing
/// "to the next period" then let a late-booting peer drift onto the opposite
/// parity and the two sides alternated windows forever. Snapping to a shared
/// slot re-aligns them after every attempt, whatever its length.
const int rendezvousSlotPeriods = 2;

/// Seconds until the next slot's window opens, or 0 when the current moment
/// is already inside an open slot window.
int secondsUntilWindowOpen(RendezvousWindow w) {
  final slot = w.periodSec * rendezvousSlotPeriods;
  final pos = nowEpochSeconds() % slot;
  return pos < w.openSec ? 0 : slot - pos;
}

/// Seconds from now to the start of the next slot (always >= 1), used to
/// pace exactly one dial per slot.
int secondsToNextPeriod(RendezvousWindow w) {
  final slot = w.periodSec * rendezvousSlotPeriods;
  final to = slot - (nowEpochSeconds() % slot);
  return to <= 0 ? slot : to;
}
