import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/journal/frame.dart';
import 'package:onexray/pages/shared/alert.dart';
import 'package:onexray/pages/shared/connection_action.dart';
import 'package:onexray/pages/shared/widgets/button_progress.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/oklch.dart';
import 'package:onexray/service/connect/app_scope.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/connect/repair.dart';
import 'package:onexray/service/connect/repair_host.dart';
import 'package:onexray/service/journal/services_check.dart';
import 'package:onexray/service/journal/usage.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// Opens popular services through the VPN and says which ones answer.
class ServicesPage extends StatefulWidget {
  const ServicesPage({
    super.key,
    this.coordinator,
    this.host,
    this.open,
    this.usesVpn,
  });

  final ConnectionCoordinator? coordinator;
  final RepairHost? host;
  final Future<int?> Function(CheckedService)? open;
  final Future<bool> Function()? usesVpn;

  @override
  State<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends State<ServicesPage> {
  late final _coordinator =
      widget.coordinator ?? ConnectionCoordinator.instance;
  final _results = <CheckedService, int?>{};
  final _tried = <int>{};
  int _turn = 0;
  bool _outside = false, _busy = false;
  String? _session;

  bool get _connected =>
      _coordinator.state.value.phase == ConnectionPhase.connected;

  @override
  void initState() {
    super.initState();
    _coordinator.state.addListener(_changed);
    _changed();
  }

  @override
  void dispose() {
    _turn++;
    _coordinator.state.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final session = _connected
        ? _coordinator.state.value.runtime?.identity ?? ''
        : null;
    if (session == _session) return;
    _session = session;
    if (session == null) {
      _turn++;
      setState(_results.clear);
    } else {
      unawaited(_check());
    }
  }

  Future<void> _check() async {
    final turn = ++_turn;
    setState(_results.clear);
    final inside =
        await (widget.usesVpn?.call() ??
            _coordinator.configuration.then(appUsesVpn));
    if (!mounted || turn != _turn) return;
    setState(() => _outside = !inside);
    if (!inside) return;
    await Future.wait([
      for (final service in CheckedService.values)
        () async {
          final result = await (widget.open ?? ServicesCheck.open)(service);
          if (!mounted || turn != _turn) return;
          setState(() => _results[service] = result);
        }(),
    ]);
  }

  Future<void> _connect() async {
    setState(() => _busy = true);
    await runConnectionAction(context, _coordinator, _coordinator.connect);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _another() async {
    final l = AppLocalizations.of(context)!;
    final host = widget.host ?? AppRepairHost(coordinator: _coordinator);
    setState(() => _busy = true);
    try {
      _tried.addAll([for (final server in await host.current()) server.id]);
      final others = (await host.alternatives(_tried)).take(10).toList();
      final delays = await host.measure([for (final s in others) s.id]);
      if (!mounted) return;
      if (delays.isEmpty) {
        ContextAlert.showToast(context, l.servicesNoOther);
        return;
      }
      final best = delays.entries
          .reduce((a, b) => a.value <= b.value ? a : b)
          .key;
      _tried.add(best);
      await runConnectionAction(
        context,
        _coordinator,
        () => host.connect(server: others.firstWhere((s) => s.id == best)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final total = CheckedService.values.length;
    final done = _results.length == total;
    final open = _results.values.nonNulls.length;
    return JournalFrame(
      title: l.tileServices,
      children: !_connected
          ? [
              JournalHeading(title: l.servicesOff, detail: l.servicesOffHint),
              FilledButton.icon(
                key: const ValueKey('services-connect'),
                style: FilledButton.styleFrom(minimumSize: journalButtonSize),
                onPressed: _busy ? null : _connect,
                icon: _busy
                    ? const ButtonProgressIndicator()
                    : const Icon(LucideIcons.power, size: 20),
                label: Text(l.servicesTurnOn),
              ),
            ]
          : _outside
          ? [JournalHeading(title: l.tileServices, detail: l.servicesOutside)]
          : [
              JournalHeading(
                title: !done
                    ? l.servicesChecking
                    : open == total
                    ? l.servicesAll
                    : l.servicesSome(open, total),
                detail: l.servicesServer(
                  usageServerName(_coordinator.state.value),
                ),
              ),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  child: Column(
                    children: [
                      for (final service in CheckedService.values)
                        _row(context, service),
                    ],
                  ),
                ),
              ),
              if (done && open < total)
                FilledButton.icon(
                  key: const ValueKey('services-other'),
                  style: FilledButton.styleFrom(minimumSize: journalButtonSize),
                  onPressed: _busy ? null : _another,
                  icon: _busy
                      ? const ButtonProgressIndicator()
                      : const Icon(LucideIcons.zap, size: 20),
                  label: Text(l.servicesOther),
                ),
              if (done)
                OutlinedButton.icon(
                  key: const ValueKey('services-again'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: journalButtonSize,
                  ),
                  onPressed: _busy ? null : () => unawaited(_check()),
                  icon: const Icon(LucideIcons.refreshCw, size: 18),
                  label: Text(l.repairAgain),
                ),
              JournalNote(l.servicesNote),
            ],
    );
  }

  Widget _row(BuildContext context, CheckedService service) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final checked = _results.containsKey(service);
    final delay = _results[service];
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Row(
          spacing: 12,
          children: [
            ExcludeSemantics(
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: oklch(.55, .14, service.hue),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  service.label[0],
                  style: AppTypography.panelTitle.copyWith(color: Colors.white),
                ),
              ),
            ),
            Expanded(child: Text(service.label, style: AppTypography.rowTitle)),
            if (!checked)
              const ButtonProgressIndicator(size: 18)
            else ...[
              Text(
                delay == null ? l.servicesClosed : l.homeLatency(delay),
                style: AppTypography.supporting.copyWith(
                  color: delay == null
                      ? palette.destructive
                      : palette.mutedForeground,
                ),
              ),
              Icon(
                delay == null ? LucideIcons.x : LucideIcons.circleCheck,
                size: 20,
                color: delay == null
                    ? palette.destructive
                    : palette.runningText,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
