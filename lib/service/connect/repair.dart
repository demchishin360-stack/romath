import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// What a check looks at, in the order the user sees.
enum RepairCheck { internet, key, server, sites }

enum RepairStatus { waiting, running, ok, fixing, failed, skipped }

enum RepairOutcome {
  /// Nothing was broken.
  healthy,

  /// The VPN was off and works now.
  connected,
  switchedServer,
  reconnected,
  offline,
  noServers,
  expired,
  exhausted,
  serversDown,
  sitesBlocked,

  /// The system or another app refused the connection.
  connectionFailed;

  bool get fixed => switch (this) {
    healthy || connected || switchedServer || reconnected => true,
    _ => false,
  };
}

@immutable
class RepairServer {
  const RepairServer({required this.id, required this.name, this.sourceId = 0});

  final int id;
  final String name;

  /// Zero for servers added by hand.
  final int sourceId;
}

/// The plan behind a key, as far as the provider reports it.
@immutable
class RepairPlan {
  const RepairPlan({this.expiresAt, this.exhausted = false});

  final DateTime? expiresAt;
  final bool exhausted;

  bool expired(DateTime now) => expiresAt?.isAfter(now) == false;
  bool ended(DateTime now) => expired(now) || exhausted;
}

@immutable
class RepairProgress {
  const RepairProgress({
    this.statuses = const {},
    this.outcome,
    this.server,
    this.previousServer,
    this.latency,
    this.plan,
    this.error,
  });

  final Map<RepairCheck, RepairStatus> statuses;

  /// Null while the repair is running.
  final RepairOutcome? outcome;
  final String? server, previousServer;
  final int? latency;
  final RepairPlan? plan;
  final Object? error;

  RepairStatus status(RepairCheck check) =>
      statuses[check] ?? RepairStatus.waiting;

  RepairProgress copyWith({
    Map<RepairCheck, RepairStatus>? statuses,
    RepairOutcome? outcome,
    String? server,
    String? previousServer,
    int? latency,
    RepairPlan? plan,
    Object? error,
  }) => RepairProgress(
    statuses: statuses ?? this.statuses,
    outcome: outcome ?? this.outcome,
    server: server ?? this.server,
    previousServer: previousServer ?? this.previousServer,
    latency: latency ?? this.latency,
    plan: plan ?? this.plan,
    error: error ?? this.error,
  );
}

/// Everything a repair reads or changes.
abstract interface class RepairHost {
  /// Whether the device reaches the internet without the VPN.
  Future<bool> online();

  /// The servers in use, or the ones the next connection would use.
  Future<List<RepairServer>> current();

  /// Other usable servers, the most promising first.
  Future<List<RepairServer>> alternatives(Set<int> excluded);

  /// Null when the provider reports nothing about [sourceId].
  Future<RepairPlan?> plan(int sourceId, {bool refresh = false});

  /// Milliseconds per answering server, measured outside the tunnel.
  Future<Map<int, int>> measure(List<int> ids);

  bool get connected;

  /// Starts or restarts the VPN. [server] replaces the current choice unless
  /// that choice already covers it. Returns the server actually in use.
  Future<String?> connect({RepairServer? server});

  /// Whether sites open through the VPN; null when that cannot be told.
  Future<bool?> sitesOpen();
}

/// Looks for the reason sites do not open and fixes what it can: a dead
/// server, a stale tunnel or a VPN that is off.
class RepairService {
  RepairService(this.host, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const _batch = 10;
  static const _maximumAlternatives = 30;

  final RepairHost host;
  final DateTime Function() _now;
  final progress = ValueNotifier(const RepairProgress());
  int _run = 0;

  bool _active(int run) => run == _run;

  void cancel() => _run++;

  void _set(int run, RepairCheck check, RepairStatus status) {
    if (!_active(run)) throw const _RepairCancelled();
    progress.value = progress.value.copyWith(
      statuses: {...progress.value.statuses, check: status},
    );
  }

  void _finish(int run, RepairOutcome outcome, {Object? error}) {
    if (!_active(run)) return;
    progress.value = progress.value.copyWith(outcome: outcome, error: error);
  }

  Future<void> run() async {
    final run = ++_run;
    progress.value = const RepairProgress();
    try {
      await _repair(run);
    } on _RepairCancelled {
      // A newer run or a closed page owns the progress now.
    }
  }

  Future<void> _repair(int run) async {
    _set(run, RepairCheck.internet, RepairStatus.running);
    final current = await host.current();
    final ids = [for (final server in current) server.id];
    Map<int, int>? measured;
    if (!await host.online()) {
      // Check pages can be blocked while a server still answers.
      measured = await host.measure(ids);
      if (measured.isEmpty) {
        _set(run, RepairCheck.internet, RepairStatus.failed);
        _finish(run, RepairOutcome.offline);
        return;
      }
    }
    _set(run, RepairCheck.internet, RepairStatus.ok);

    _set(run, RepairCheck.key, RepairStatus.running);
    if (current.isEmpty) {
      _set(run, RepairCheck.key, RepairStatus.failed);
      _finish(run, RepairOutcome.noServers);
      return;
    }
    final plans = <int, RepairPlan?>{};
    Future<RepairPlan?> planOf(int sourceId) async {
      if (sourceId <= 0) return null;
      if (plans.containsKey(sourceId)) return plans[sourceId];
      var plan = await host.plan(sourceId);
      // The saved numbers may be older than a renewal.
      if (plan != null && plan.ended(_now())) {
        plan = await host.plan(sourceId, refresh: true);
      }
      return plans[sourceId] = plan;
    }

    final plan = await planOf(current.first.sourceId);
    final ended = plan != null && plan.ended(_now());
    if (!_active(run)) return;
    progress.value = progress.value.copyWith(plan: plan);
    _set(run, RepairCheck.key, ended ? RepairStatus.failed : RepairStatus.ok);

    _set(run, RepairCheck.server, RepairStatus.running);
    measured ??= await host.measure(ids);
    RepairServer? replacement;
    if (measured.isNotEmpty) {
      final best = measured.values.reduce(math.min);
      progress.value = progress.value.copyWith(
        server: current
            .firstWhere((server) => measured!.containsKey(server.id))
            .name,
        latency: best,
      );
      // An answering server proves the reported end wrong or not yet applied.
      if (ended) _set(run, RepairCheck.key, RepairStatus.ok);
      _set(run, RepairCheck.server, RepairStatus.ok);
    } else {
      _set(run, RepairCheck.server, RepairStatus.fixing);
      replacement = await _findReplacement(run, ids.toSet(), planOf);
      if (replacement == null) {
        _set(run, RepairCheck.server, RepairStatus.failed);
        _finish(
          run,
          !ended
              ? RepairOutcome.serversDown
              : plan.expired(_now())
              ? RepairOutcome.expired
              : RepairOutcome.exhausted,
        );
        return;
      }
      progress.value = progress.value.copyWith(
        previousServer: current.first.name,
      );
      if (!await _connect(run, replacement)) return;
      _set(run, RepairCheck.server, RepairStatus.ok);
    }

    _set(run, RepairCheck.sites, RepairStatus.running);
    final started = replacement == null && !host.connected;
    if (started && !await _connect(run, null)) return;
    var open = await host.sitesOpen();
    var reconnected = false;
    if (open == false && replacement == null && !started) {
      _set(run, RepairCheck.sites, RepairStatus.fixing);
      if (!await _connect(run, null)) return;
      reconnected = true;
      open = await host.sitesOpen();
    }
    if (open == false) {
      _set(run, RepairCheck.sites, RepairStatus.failed);
      _finish(run, RepairOutcome.sitesBlocked);
      return;
    }
    _set(
      run,
      RepairCheck.sites,
      open == null ? RepairStatus.skipped : RepairStatus.ok,
    );
    _finish(
      run,
      replacement != null
          ? RepairOutcome.switchedServer
          : reconnected
          ? RepairOutcome.reconnected
          : started
          ? RepairOutcome.connected
          : RepairOutcome.healthy,
    );
  }

  Future<RepairServer?> _findReplacement(
    int run,
    Set<int> excluded,
    Future<RepairPlan?> Function(int sourceId) planOf,
  ) async {
    final candidates = <RepairServer>[];
    for (final server in await host.alternatives(excluded)) {
      final plan = await planOf(server.sourceId);
      if (plan != null && plan.ended(_now())) continue;
      candidates.add(server);
      if (candidates.length == _maximumAlternatives) break;
    }
    for (var start = 0; start < candidates.length; start += _batch) {
      if (!_active(run)) throw const _RepairCancelled();
      final batch = candidates.skip(start).take(_batch).toList();
      final measured = await host.measure([for (final s in batch) s.id]);
      if (measured.isEmpty) continue;
      final best = measured.entries.reduce(
        (a, b) => a.value <= b.value ? a : b,
      );
      if (!_active(run)) throw const _RepairCancelled();
      progress.value = progress.value.copyWith(latency: best.value);
      return batch.firstWhere((server) => server.id == best.key);
    }
    return null;
  }

  Future<bool> _connect(int run, RepairServer? server) async {
    if (!_active(run)) throw const _RepairCancelled();
    try {
      final name = await host.connect(server: server);
      if (!_active(run)) throw const _RepairCancelled();
      progress.value = progress.value.copyWith(server: name ?? server?.name);
      return true;
    } on _RepairCancelled {
      rethrow;
    } catch (error) {
      _set(
        run,
        server == null ? RepairCheck.sites : RepairCheck.server,
        RepairStatus.failed,
      );
      _finish(run, RepairOutcome.connectionFailed, error: error);
      return false;
    }
  }

  void dispose() {
    cancel();
    progress.dispose();
  }
}

final class _RepairCancelled implements Exception {
  const _RepairCancelled();
}
