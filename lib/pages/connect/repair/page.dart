import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/repair/step_ring.dart';
import 'package:onexray/pages/connect/repair/step_row.dart';
import 'package:onexray/pages/main/navigation.dart';
import 'package:onexray/pages/shared/alert.dart';
import 'package:onexray/pages/shared/widgets/page_app_bar.dart';
import 'package:onexray/pages/shared/widgets/responsive_content.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/service/connect/failure.dart';
import 'package:onexray/service/connect/repair.dart';
import 'package:onexray/service/connect/repair_host.dart';
import 'package:onexray/service/journal/achievements.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// Runs a repair as soon as it opens.
class RepairPage extends StatefulWidget {
  const RepairPage({super.key, this.service});

  final RepairService? service;

  @override
  State<RepairPage> createState() => _RepairPageState();
}

class _RepairPageState extends State<RepairPage> {
  late final _service = widget.service ?? RepairService(AppRepairHost());

  @override
  void initState() {
    super.initState();
    _service.progress.addListener(_changed);
    unawaited(_service.run());
  }

  void _changed() {
    final outcome = _service.progress.value.outcome;
    if (outcome != null && outcome.fixed && outcome != RepairOutcome.healthy) {
      unawaited(Achievements.instance.reach(Achievement.master, 1));
    }
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    final report = repairReport(
      _service.progress.value,
      version: (await PackageInfo.fromPlatform()).version,
      platform: Platform.operatingSystem,
    );
    await Clipboard.setData(ClipboardData(text: report));
    if (mounted) {
      ContextAlert.showToast(
        context,
        AppLocalizations.of(context)!.repairCopied,
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: PageAppBar(title: Text(AppLocalizations.of(context)!.repairTitle)),
    body: SafeArea(
      child: ValueListenableBuilder(
        valueListenable: _service.progress,
        builder: (context, progress, _) => RepairView(
          progress: progress,
          onAgain: () => unawaited(_service.run()),
          onDone: () => Navigator.of(context).pop(),
          onKey: () => context.pushScoped(AppPageDestination.addKey),
          onServers: () => context.pushScoped(AppPageDestination.servers),
          onCopy: _copy,
        ),
      ),
    ),
  );
}

class RepairView extends StatelessWidget {
  const RepairView({
    super.key,
    required this.progress,
    required this.onAgain,
    required this.onDone,
    required this.onKey,
    required this.onServers,
    required this.onCopy,
    this.now,
  });

  final RepairProgress progress;
  final VoidCallback onAgain, onDone, onKey, onServers, onCopy;
  final DateTime? now;

  static RingPart _part(RepairStatus status) => switch (status) {
    RepairStatus.waiting => RingPart.waiting,
    RepairStatus.running || RepairStatus.fixing => RingPart.running,
    RepairStatus.ok || RepairStatus.skipped => RingPart.done,
    RepairStatus.failed => RingPart.failed,
  };

  static String _title(AppLocalizations l, RepairCheck check) =>
      switch (check) {
        RepairCheck.internet => l.repairCheckInternet,
        RepairCheck.key => l.repairCheckKey,
        RepairCheck.server => l.repairCheckServer,
        RepairCheck.sites => l.repairCheckSites,
      };

  String? _detail(AppLocalizations l, RepairCheck check) {
    final status = progress.status(check);
    if (status == RepairStatus.waiting || status == RepairStatus.running) {
      return null;
    }
    final plan = progress.plan;
    final today = now ?? DateTime.now();
    return switch ((check, status)) {
      (RepairCheck.internet, RepairStatus.failed) => l.repairInternetFailed,
      (RepairCheck.internet, _) => l.repairWorks,
      (RepairCheck.key, RepairStatus.failed) =>
        plan == null
            ? l.repairKeyMissing
            : plan.expired(today)
            ? l.repairKeyExpired(
                DateFormat.MMMMd(l.localeName)
                    .format(plan.expiresAt!.toLocal()),
              )
            : l.repairKeyExhausted,
      (RepairCheck.key, _) =>
        plan?.expiresAt == null || plan!.expired(today)
            ? l.repairKeyOk
            : l.repairKeyDays(
                (plan.expiresAt!.difference(today).inMinutes /
                        Duration.minutesPerDay)
                    .ceil(),
              ),
      (RepairCheck.server, RepairStatus.fixing) => l.repairServerFixing,
      (RepairCheck.server, RepairStatus.failed) => l.repairServerFailed,
      (RepairCheck.server, _) =>
        progress.server == null
            ? l.repairWorks
            : progress.latency == null
            ? progress.server
            : l.repairServerOk(progress.server!, progress.latency!),
      (RepairCheck.sites, RepairStatus.fixing) => l.repairSitesFixing,
      (RepairCheck.sites, RepairStatus.failed) => l.repairSitesFailed,
      (RepairCheck.sites, RepairStatus.skipped) => l.repairSitesUnknown,
      (RepairCheck.sites, _) => l.repairSitesOk,
    };
  }

  (String, String) _result(AppLocalizations l) => switch (progress.outcome) {
    null => (l.repairSearching, l.repairSearchingHint),
    RepairOutcome.healthy => (l.repairHealthy, l.repairHealthyDetail),
    RepairOutcome.connected => (l.repairFixed, l.repairConnected),
    RepairOutcome.switchedServer => (
      l.repairFixed,
      l.repairSwitched(progress.previousServer ?? '', progress.server ?? ''),
    ),
    RepairOutcome.reconnected => (l.repairFixed, l.repairReconnected),
    RepairOutcome.offline => (l.repairOffline, l.repairOfflineDetail),
    RepairOutcome.noServers => (l.repairKeyMissing, l.repairNoServersDetail),
    RepairOutcome.expired => (l.repairExpired, l.repairRenewDetail),
    RepairOutcome.exhausted => (l.repairKeyExhausted, l.repairRenewDetail),
    RepairOutcome.serversDown => (
      l.repairServersDown,
      l.repairServersDownDetail,
    ),
    RepairOutcome.sitesBlocked => (l.homeSitesTrouble, l.repairSitesDetail),
    RepairOutcome.connectionFailed => (
      l.prototypeConnectionFailed,
      connectionFailureMessage(l, error: progress.error),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final outcome = progress.outcome;
    final (title, detail) = _result(l);
    final done = RepairCheck.values
        .where((check) => _part(progress.status(check)) == RingPart.done)
        .length;
    final total = RepairCheck.values.length;
    final offerKey = switch (outcome) {
      RepairOutcome.noServers ||
      RepairOutcome.expired ||
      RepairOutcome.exhausted ||
      RepairOutcome.serversDown => true,
      _ => false,
    };
    const height = Size.fromHeight(48);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: ResponsiveContent(
        desktopMaxWidth: 520,
        adaptiveBreakpoint: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: StepRing(
                parts: [
                  for (final check in RepairCheck.values)
                    _part(progress.status(check)),
                ],
                celebrate: outcome?.fixed ?? false,
                child: switch (outcome) {
                  null => Text(
                    '${(done + 1).clamp(1, total)}/$total',
                    textDirection: TextDirection.ltr,
                    style: AppTypography.pageTitle,
                  ),
                  final outcome => Icon(
                    outcome.fixed ? LucideIcons.check : LucideIcons.x,
                    size: 44,
                    color: outcome.fixed
                        ? palette.primaryText
                        : palette.destructive,
                  ),
                },
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              liveRegion: true,
              child: Column(
                spacing: 6,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppTypography.connectStatusTitle,
                  ),
                  Text(
                    detail,
                    textAlign: TextAlign.center,
                    style: AppTypography.supporting.copyWith(
                      color: palette.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (outcome != null) ...[
              if (outcome.fixed)
                FilledButton(
                  key: const ValueKey('repair-done'),
                  style: FilledButton.styleFrom(minimumSize: height),
                  onPressed: onDone,
                  child: Text(l.commonDone),
                )
              else ...[
                FilledButton.icon(
                  key: const ValueKey('repair-again'),
                  style: FilledButton.styleFrom(minimumSize: height),
                  onPressed: onAgain,
                  icon: const Icon(LucideIcons.refreshCw, size: 18),
                  label: Text(l.repairAgain),
                ),
                if (offerKey || outcome == RepairOutcome.sitesBlocked) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const ValueKey('repair-other'),
                    style: OutlinedButton.styleFrom(minimumSize: height),
                    onPressed: offerKey ? onKey : onServers,
                    icon: Icon(
                      offerKey
                          ? LucideIcons.clipboardPaste
                          : LucideIcons.server,
                      size: 18,
                    ),
                    label: Text(
                      offerKey ? l.repairOtherKey : l.repairOtherServer,
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 16),
            ],
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    for (final check in RepairCheck.values)
                      StepRow(
                        state: _part(progress.status(check)),
                        title: _title(l, check),
                        detail: _detail(l, check),
                      ),
                  ],
                ),
              ),
            ),
            if (outcome != null)
              Center(
                child: TextButton.icon(
                  key: const ValueKey('repair-copy'),
                  onPressed: onCopy,
                  icon: const Icon(LucideIcons.copy, size: 18),
                  label: Text(l.repairCopyReport),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
