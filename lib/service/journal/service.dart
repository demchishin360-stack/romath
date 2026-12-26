import 'dart:async';

import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/service/connect/app_scope.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/journal/achievements.dart';
import 'package:onexray/service/journal/countries.dart';
import 'package:onexray/service/journal/reminders.dart';
import 'package:onexray/service/journal/usage.dart';

/// Follows connections for the map, the month, the awards and the reminders.
/// Everything stays on the device.
class JournalService {
  JournalService._();

  static final instance = JournalService._();

  UsageRecorder? _recorder;
  StreamSubscription<void>? _plans;
  String? _session;
  ConnectionCoordinator get _coordinator => ConnectionCoordinator.instance;

  Future<void> start() async {
    if (_plans != null) return;
    _plans = AppDatabase().subscriptionDao.allRowsStream.listen(
      (rows) => unawaited(Reminders.instance.updatePlans(rows)),
      onError: (Object _) {},
    );
    await Achievements.instance.load();
    await ServerCountries.instance.load();
    if (UsageRecorder.needed) _recorder = UsageRecorder()..start();
    _coordinator.state.addListener(_changed);
    _changed();
    await refreshAwards();
  }

  void stop() {
    // Never wake the database for a service that did not start.
    if (_plans == null) return;
    _coordinator.state.removeListener(_changed);
    _recorder?.stop();
    _recorder = null;
    unawaited(_plans?.cancel());
    _plans = null;
    _session = null;
  }

  void _changed() {
    final view = _coordinator.state.value;
    final runtime = view.runtime;
    if (view.phase != ConnectionPhase.connected || runtime == null) return;
    if (_session == runtime.identity) return;
    _session = runtime.identity;
    unawaited(_connected(view));
  }

  Future<void> _connected(ConnectionView view) async {
    await Achievements.instance.connected(view.runtime!.startedAt);
    final session = view.runtime!.identity;
    bool current() {
      final now = _coordinator.state.value;
      return now.phase == ConnectionPhase.connected &&
          now.runtime?.identity == session;
    }

    // A new tunnel needs a moment before the first request gets through.
    await Future<void>.delayed(const Duration(seconds: 6));
    if (!current() || !appUsesVpn(await _coordinator.configuration)) return;
    await ServerCountries.instance.learn(
      usageServerName(view),
      stillConnected: current,
    );
    await refreshAwards();
  }

  /// Awards that follow from the saved usage.
  Future<void> refreshAwards() async {
    final book = await UsageFile.read();
    await Achievements.instance.reach(
      Achievement.hours500,
      book.total.seconds ~/ 3600,
    );
    await Achievements.instance.reach(
      Achievement.world,
      {for (final name in book.servers) ?ServerCountries.instance.of(name)}
          .length,
    );
  }

  static Future<void> clear() async {
    await UsageFile.delete();
    await Achievements.instance.clear();
    await ServerCountries.instance.clear();
  }
}
