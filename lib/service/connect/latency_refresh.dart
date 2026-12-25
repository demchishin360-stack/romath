import 'package:onexray/core/db/database/constants.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/shared/ping/service.dart';

/// Replaces a missing or failed latency once a connection proves the server
/// works. A successful value is kept: where a probe cannot leave the tunnel it
/// travels the VPN twice and would look slower than the server is.
class ConnectionLatencyRefresh {
  ConnectionLatencyRefresh({
    ConnectionCoordinator? coordinator,
    AppDatabase? database,
    Future<void> Function(List<int> ids)? measure,
  }) : _coordinator = coordinator ?? ConnectionCoordinator.instance,
       _databaseOverride = database,
       _measure =
           measure ?? ((ids) => PingService().pingConfigIds(ids, force: true));

  final ConnectionCoordinator _coordinator;
  final AppDatabase? _databaseOverride;
  final Future<void> Function(List<int> ids) _measure;
  DateTime? _measuredSession;

  void start() {
    _coordinator.state.addListener(_changed);
    _changed();
  }

  void stop() => _coordinator.state.removeListener(_changed);

  void _changed() {
    final view = _coordinator.state.value;
    final runtime = view.runtime;
    if (view.phase != ConnectionPhase.connected || runtime == null) return;
    if (_measuredSession == runtime.startedAt) return;
    _measuredSession = runtime.startedAt;
    refresh(runtime.entries.map((entry) => entry.id)).ignore();
  }

  Future<void> refresh(Iterable<int> entryIds) async {
    final db = _databaseOverride ?? AppDatabase();
    final ids = <int>[];
    for (final id in entryIds.toSet()) {
      final row = await db.coreConfigDao.searchActiveOutboundRow(id);
      if (row != null && !PingDelayConstants.isSuccessful(row.delay)) {
        ids.add(id);
      }
    }
    if (ids.isNotEmpty) await _measure(ids);
  }
}
