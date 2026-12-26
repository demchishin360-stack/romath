import 'dart:async';
import 'dart:convert';

import 'package:onexray/core/db/database/constants.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/core/network/client.dart';
import 'package:onexray/service/advanced/platform_policy.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/connect/repair.dart';
import 'package:onexray/service/connect/runtime.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:onexray/service/connect/startup_probe.dart';
import 'package:onexray/service/servers/catalog.dart';
import 'package:onexray/service/servers/subscription/service.dart';
import 'package:onexray/service/servers/subscription/user_info.dart';
import 'package:onexray/service/shared/ping/batch.dart';
import 'package:onexray/service/shared/ping/service.dart';
import 'package:onexray/service/shared/ping/state.dart';

/// The real device behind [RepairService].
class AppRepairHost implements RepairHost {
  AppRepairHost({AppDatabase? database, ConnectionCoordinator? coordinator})
    : _db = database ?? AppDatabase(),
      _coordinator = coordinator ?? ConnectionCoordinator.instance;

  final AppDatabase _db;
  final ConnectionCoordinator _coordinator;

  static const _direct =
      '{"outbounds":[{"tag":"direct","protocol":"freedom"}]}';

  /// Unrelated operators, so that one blocked page does not mean "offline".
  static const _checkPages = [
    'https://ya.ru/',
    'https://cp.cloudflare.com/',
    'http://www.msftconnecttest.com/connecttest.txt',
  ];
  static const _foreignPages = [
    'https://www.google.com/generate_204',
    'https://cp.cloudflare.com/',
  ];

  @override
  bool get connected =>
      _coordinator.state.value.phase == ConnectionPhase.connected;

  @override
  Future<bool> online() async {
    for (final page in _checkPages) {
      final state = PingState()
        ..url = PingUrl.custom
        ..customUrl = page
        ..timeout = PingTimeout.min;
      final result = await PingBatchRunner.run([
        const PingBatchSource(_direct, outboundTag: 'direct'),
      ], state);
      if (result.single.success) return true;
    }
    return false;
  }

  Future<ServerCatalog> _catalog() => ServerCatalog.read(_db);

  RepairServer _server(ServerCatalog catalog, CoreConfigData row) =>
      RepairServer(
        id: row.id,
        name: catalog.display(row).name,
        sourceId: row.subId,
      );

  static bool _covers(ServerSelection selection, CoreConfigData row) =>
      switch (selection.kind) {
        SelectionKind.automatic => true,
        SelectionKind.source => row.subId == selection.id,
        SelectionKind.server => row.id == selection.id,
      };

  @override
  Future<List<RepairServer>> current() async {
    final catalog = await _catalog();
    final usable = catalog.servers.where(catalog.outboundEligible).toList();
    final entries = connected
        ? _coordinator.state.value.runtime?.entries ?? const <RuntimeNode>[]
        : const <RuntimeNode>[];
    final running = [
      for (final entry in entries) ...usable.where((row) => row.id == entry.id),
    ];
    if (running.isNotEmpty) {
      return [for (final row in running) _server(catalog, row)];
    }
    final settings = (await _coordinator.configuration).connection;
    final chosen =
        usable.where((row) => _covers(settings.selection, row)).toList()
          ..sort(_faster);
    return [
      for (final row in (chosen.isEmpty ? usable : chosen).take(3))
        _server(catalog, row),
    ];
  }

  static int _faster(CoreConfigData a, CoreConfigData b) {
    int rank(CoreConfigData row) =>
        PingDelayConstants.isSuccessful(row.delay) ? row.delay : 1 << 30;
    return rank(a).compareTo(rank(b));
  }

  @override
  Future<List<RepairServer>> alternatives(Set<int> excluded) async {
    final catalog = await _catalog();
    final settings = (await _coordinator.configuration).connection;
    final rows =
        catalog.servers
            .where(catalog.outboundEligible)
            .where((row) => !excluded.contains(row.id))
            .where((row) => row.id != settings.configuredFinalExitId)
            .toList()
          ..sort((a, b) {
            // Stay within the user's choice while it has working servers.
            final inside =
                (_covers(settings.selection, b) ? 1 : 0) -
                (_covers(settings.selection, a) ? 1 : 0);
            return inside != 0 ? inside : _faster(a, b);
          });
    return [for (final row in rows) _server(catalog, row)];
  }

  @override
  Future<RepairPlan?> plan(int sourceId, {bool refresh = false}) async {
    var row = await _db.subscriptionDao.searchRow(sourceId);
    if (row == null) return null;
    if (refresh) {
      try {
        await SubscriptionService()
            .refreshSubscriptionResult(row)
            .timeout(const Duration(seconds: 15));
      } catch (_) {
        // Keep the saved numbers when the provider cannot be reached.
      }
      row = await _db.subscriptionDao.searchRow(sourceId) ?? row;
    }
    final info = SubscriptionUserInfo.fromSubscription(row);
    return info == null
        ? null
        : RepairPlan(expiresAt: info.expiresAt, exhausted: info.exhausted);
  }

  @override
  Future<Map<int, int>> measure(List<int> ids) async {
    if (ids.isEmpty) return const {};
    await PingService().pingConfigIds(ids, force: true);
    final result = <int, int>{};
    for (final id in ids) {
      final row = await _db.coreConfigDao.searchActiveOutboundRow(id);
      if (row != null && PingDelayConstants.isSuccessful(row.delay)) {
        result[id] = row.delay;
      }
    }
    return result;
  }

  @override
  Future<String?> connect({RepairServer? server}) async {
    var next = await _coordinator.configuration;
    if (server != null) {
      final row = await _db.coreConfigDao.searchActiveOutboundRow(server.id);
      // Automatic selection already prefers the freshly measured server.
      if (row != null && !_covers(next.connection.selection, row)) {
        next = ConnectionConfiguration(
          connection: ConnectionSettings.fromJson({
            ...next.connection.toJson(),
            'expert': false,
            'selection': ServerSelection.server(server.id).toJson(),
          }),
          policy: next.policy,
        );
      }
    }
    await _coordinator.apply(next, connect: true);
    final view = _coordinator.state.value;
    if (view.phase != ConnectionPhase.connected) {
      throw view.error ?? StateError(view.issue ?? 'not connected');
    }
    return view.runtime?.entries.firstOrNull?.name;
  }

  /// Romath's own requests use the VPN unless the app filter leaves it out.
  Future<bool> _usesVpn() async {
    if (connectionPlatform != ConnectionPlatform.android) return true;
    final policy = (await _coordinator.configuration).policy.toJson();
    final android = policy['android'] as Map<String, dynamic>;
    const self = 'app.romath.client';
    return switch (android['appScope']) {
      'included' => (android['includedAppPackageNames'] as List).contains(self),
      'excluded' => !(android['excludedAppPackageNames'] as List).contains(
        self,
      ),
      _ => true,
    };
  }

  @override
  Future<bool?> sitesOpen() async {
    final open = await _checkSites();
    if (open != null) _coordinator.reportSites(open: open);
    return open;
  }

  Future<bool?> _checkSites() async {
    final runtime = _coordinator.state.value.runtime;
    if (!await _usesVpn()) {
      return runtime == null ? null : ConnectionStartupProbe().run(runtime);
    }
    // A new tunnel needs a moment before the first request gets through.
    for (var attempt = 0; attempt < 2; attempt++) {
      for (final page in _foreignPages) {
        if (await _answers(page)) return true;
      }
    }
    return false;
  }

  static Future<bool> _answers(String page) async {
    const limit = Duration(seconds: 6);
    final client = NetClient().createHttpClient(connectionTimeout: limit);
    try {
      final request = await client.getUrl(Uri.parse(page)).timeout(limit);
      request.followRedirects = false;
      final response = await request.close().timeout(limit);
      await response.drain<void>().timeout(limit);
      return true;
    } on Exception {
      return false;
    } finally {
      client.close(force: true);
    }
  }
}

/// Text for the person who gave the key: no keys, addresses or site names.
String repairReport(
  RepairProgress progress, {
  required String version,
  required String platform,
}) => const JsonEncoder.withIndent('  ').convert({
  'romath': version,
  'platform': platform,
  'result': progress.outcome?.name ?? 'running',
  for (final check in RepairCheck.values)
    check.name: progress.status(check).name,
  if (progress.latency != null) 'latencyMs': progress.latency,
  if (progress.plan?.expiresAt != null)
    'planEnds': progress.plan!.expiresAt!.toIso8601String(),
  if (progress.plan?.exhausted == true) 'trafficUsedUp': true,
});
