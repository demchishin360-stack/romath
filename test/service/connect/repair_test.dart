import 'package:flutter_test/flutter_test.dart';
import 'package:onexray/service/connect/repair.dart';
import 'package:onexray/service/connect/repair_host.dart';

void main() {
  final now = DateTime(2026, 12, 26);
  const nl = RepairServer(id: 1, name: 'NL', sourceId: 5);
  const de = RepairServer(id: 2, name: 'DE', sourceId: 5);
  const fi = RepairServer(id: 3, name: 'FI', sourceId: 6);

  Future<RepairProgress> run(_Host host) async {
    final service = RepairService(host, now: () => now);
    await service.run();
    final result = service.progress.value;
    service.dispose();
    return result;
  }

  test('a working connection is left alone', () async {
    final host = _Host(servers: [nl, de], alive: {1: 40, 2: 50});
    final result = await run(host);
    expect(result.outcome, RepairOutcome.healthy);
    expect(result.server, 'NL');
    expect(result.latency, 40);
    expect(host.connects, isEmpty);
    expect(result.statuses.values, everyElement(RepairStatus.ok));
  });

  test('no internet stops at once and never blames the VPN', () async {
    final host = _Host(servers: [nl], isOnline: false);
    final result = await run(host);
    expect(result.outcome, RepairOutcome.offline);
    expect(result.status(RepairCheck.internet), RepairStatus.failed);
    expect(result.status(RepairCheck.server), RepairStatus.waiting);
    expect(host.connects, isEmpty);
  });

  test(
    'blocked check pages do not mean offline while a server answers',
    () async {
      final host = _Host(servers: [nl], alive: {1: 40}, isOnline: false);
      expect((await run(host)).outcome, RepairOutcome.healthy);
    },
  );

  test('a dead server is replaced by the fastest answering one', () async {
    final host = _Host(servers: [nl, de, fi], alive: {2: 90, 3: 60});
    final result = await run(host);
    expect(result.outcome, RepairOutcome.switchedServer);
    expect(result.previousServer, 'NL');
    expect(result.server, 'FI');
    expect(host.connects, [3]);
  });

  test('an ended plan is refreshed before it is blamed', () async {
    final past = RepairPlan(expiresAt: now.subtract(const Duration(days: 1)));
    final renewed = RepairPlan(expiresAt: now.add(const Duration(days: 30)));
    final stale = _Host(servers: [nl], alive: {1: 40}, plans: {5: past})
      ..refreshed = {5: renewed};
    expect((await run(stale)).outcome, RepairOutcome.healthy);

    final ended = _Host(servers: [nl, de], plans: {5: past});
    final result = await run(ended);
    expect(result.outcome, RepairOutcome.expired);
    expect(result.status(RepairCheck.key), RepairStatus.failed);
    // Servers of the ended key are not worth trying.
    expect(ended.measured, [
      [1],
    ]);

    final used = _Host(
      servers: [nl],
      plans: {5: const RepairPlan(exhausted: true)},
    );
    expect((await run(used)).outcome, RepairOutcome.exhausted);
  });

  test('a second key takes over from an ended one', () async {
    final host = _Host(
      servers: [nl, de, fi],
      alive: {3: 70},
      plans: {5: RepairPlan(expiresAt: now)},
    );
    final result = await run(host);
    expect(result.outcome, RepairOutcome.switchedServer);
    expect(result.server, 'FI');
  });

  test('a stale tunnel is restarted once', () async {
    final host = _Host(servers: [nl], alive: {1: 40}, sites: [false, true]);
    final result = await run(host);
    expect(result.outcome, RepairOutcome.reconnected);
    expect(host.connects, [null]);

    final blocked = _Host(servers: [nl], alive: {1: 40}, sites: [false, false]);
    expect((await run(blocked)).outcome, RepairOutcome.sitesBlocked);
    expect(blocked.connects, [null]);
  });

  test('a VPN that is off is turned on', () async {
    final host = _Host(servers: [nl], alive: {1: 40})..connected = false;
    expect((await run(host)).outcome, RepairOutcome.connected);
    expect(host.connects, [null]);
  });

  test('refusals, missing servers and unknown sites are reported', () async {
    final refused = _Host(servers: [nl], alive: {1: 40})
      ..connected = false
      ..connectError = StateError('denied');
    final result = await run(refused);
    expect(result.outcome, RepairOutcome.connectionFailed);
    expect(result.error, isA<StateError>());

    expect((await run(_Host(servers: []))).outcome, RepairOutcome.noServers);
    expect(
      (await run(_Host(servers: [nl, de]))).outcome,
      RepairOutcome.serversDown,
    );
    final unknown = await run(
      _Host(servers: [nl], alive: {1: 40}, sites: [null]),
    );
    expect(unknown.outcome, RepairOutcome.healthy);
    expect(unknown.status(RepairCheck.sites), RepairStatus.skipped);
  });

  test('a cancelled run changes nothing more', () async {
    final host = _Host(servers: [nl, de], alive: {2: 40});
    final service = RepairService(host, now: () => now);
    host.onMeasure = service.cancel;
    await service.run();
    expect(service.progress.value.outcome, isNull);
    expect(host.connects, isEmpty);
  });

  test('the report carries no names or addresses', () {
    final text = repairReport(
      const RepairProgress(
        outcome: RepairOutcome.switchedServer,
        server: 'Secret server',
        previousServer: 'Old server',
        latency: 44,
      ),
      version: '1.0.0',
      platform: 'android',
    );
    expect(text, contains('switchedServer'));
    expect(text, isNot(contains('Secret')));
    expect(text, isNot(contains('Old')));
  });
}

class _Host implements RepairHost {
  _Host({
    required this.servers,
    this.alive = const {},
    this.isOnline = true,
    this.plans = const {},
    this.sites = const [true],
  });

  final List<RepairServer> servers;
  final Map<int, int> alive;
  final bool isOnline;
  final Map<int, RepairPlan> plans;
  final List<bool?> sites;
  Map<int, RepairPlan> refreshed = const {};
  Object? connectError;
  void Function()? onMeasure;
  final connects = <int?>[];
  final measured = <List<int>>[];
  int _site = 0;

  @override
  bool connected = true;

  @override
  Future<bool> online() async => isOnline;

  @override
  Future<List<RepairServer>> current() async => servers.take(1).toList();

  @override
  Future<List<RepairServer>> alternatives(Set<int> excluded) async =>
      servers.where((server) => !excluded.contains(server.id)).toList();

  @override
  Future<RepairPlan?> plan(int sourceId, {bool refresh = false}) async =>
      refresh ? refreshed[sourceId] ?? plans[sourceId] : plans[sourceId];

  @override
  Future<Map<int, int>> measure(List<int> ids) async {
    measured.add(ids);
    onMeasure?.call();
    return {
      for (final id in ids)
        if (alive[id] != null) id: alive[id]!,
    };
  }

  @override
  Future<String?> connect({RepairServer? server}) async {
    if (connectError != null) throw connectError!;
    connects.add(server?.id);
    connected = true;
    return server?.name;
  }

  @override
  Future<bool?> sitesOpen() async => sites[_site++ % sites.length];
}
