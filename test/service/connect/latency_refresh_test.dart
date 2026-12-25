import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onexray/core/db/database/constants.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/core/pigeon/model.dart';
import 'package:onexray/service/connect/compiler.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/connect/latency_refresh.dart';
import 'package:onexray/service/connect/runtime.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:drift/drift.dart' show Value;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late ConnectionCoordinator coordinator;
  late List<List<int>> measured;
  late ConnectionLatencyRefresh refresh;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    coordinator = ConnectionCoordinator(database: db);
    measured = [];
    refresh = ConnectionLatencyRefresh(
      coordinator: coordinator,
      database: db,
      measure: (ids) async => measured.add(ids),
    );
    addTearDown(db.close);
    addTearDown(coordinator.dispose);
  });

  Future<int> node(int delay) => db.coreConfigDao.insertRow(
    CoreConfigCompanion.insert(
      name: 'Node',
      tags: '',
      type: 'outbound',
      delay: delay,
      subId: 0,
      data: const Value('e30='),
    ),
  );

  test('only missing and failed results are measured again', () async {
    final unknown = await node(PingDelayConstants.unknown);
    final failed = await node(PingDelayConstants.error);
    final timeout = await node(PingDelayConstants.timeout);
    final known = await node(45);
    await refresh.refresh([unknown, failed, timeout, known, failed, 999]);
    expect(measured, [
      [unknown, failed, timeout],
    ]);
    measured.clear();
    await refresh.refresh([known]);
    expect(measured, isEmpty);
  });

  test('each connected session is measured once', () async {
    final id = await node(PingDelayConstants.error);
    ConnectionView view(ConnectionPhase phase, ConnectionRuntime runtime) =>
        ConnectionView(phase: phase, runtime: runtime);
    final first = _runtime(id);
    refresh.start();
    addTearDown(refresh.stop);
    coordinator.state.value = view(ConnectionPhase.connecting, first);
    await pumpEventQueue();
    expect(measured, isEmpty);
    coordinator.state.value = view(ConnectionPhase.connected, first);
    coordinator.state.value = view(ConnectionPhase.connected, first);
    await pumpEventQueue();
    expect(measured, hasLength(1));
    await Future<void>.delayed(const Duration(milliseconds: 2));
    coordinator.state.value = view(ConnectionPhase.connected, _runtime(id));
    await pumpEventQueue();
    expect(measured, hasLength(2));
  });
}

ConnectionRuntime _runtime(int id) {
  final configuration = ConnectionConfiguration();
  return ConnectionRuntime.create(
    configuration: configuration,
    compiled: CompiledConnection(
      xrayJson: '{}',
      entries: [
        ResolvedServer(
          id: id,
          sourceId: 0,
          outbound: {'protocol': 'freedom', 'tag': 'Node'},
        ),
      ],
      finalExit: null,
      nodeTags: const {},
    ),
    platform: ConnectionPlatform.android,
    request: StartVpnRequest(
      configuration.policy.toTun(ConnectionPlatform.android),
      null,
      null,
      '{}',
    ),
  );
}
