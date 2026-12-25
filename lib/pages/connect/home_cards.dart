import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/tools/traffic_format.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/shared/widgets/button_progress.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/pages/theme/motion.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:onexray/service/servers/subscription/user_info.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// One directly selectable target on the home screen.
class HomeServer {
  const HomeServer({
    required this.selection,
    required this.title,
    this.detail,
    this.health,
    this.latency,
    this.selected = false,
  });

  final ServerSelection selection;
  final String title;
  final String? detail;

  /// Shown only without a measured [latency]: not tested or failed.
  final String? health;

  /// Milliseconds of the last successful test.
  final int? latency;
  final bool selected;
}

/// [info] is null when the provider does not report traffic or expiry.
class HomeSubscription {
  const HomeSubscription({required this.name, this.info});

  final String name;
  final SubscriptionUserInfo? info;
}

/// The round primary action. It only presents state; the caller owns the phase.
class HomeConnectButton extends StatelessWidget {
  const HomeConnectButton({
    super.key,
    required this.label,
    required this.connected,
    required this.failed,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final bool connected, failed, busy;
  final VoidCallback? onPressed;

  static const _ring = 184.0;
  static const _button = 152.0;

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    final accent = failed
        ? palette.destructive
        : connected
        ? palette.running
        : palette.primarySolid;
    final fill = connected ? palette.running : palette.primarySolid;
    final foreground = connected
        ? palette.runningForeground
        : palette.primaryForeground;
    final still = AppMotion.reducedOf(context);
    return SizedBox.square(
      dimension: _ring,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: AnimatedContainer(
              duration: AppMotion.durationOf(
                context,
                const Duration(milliseconds: 220),
              ),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: .12),
                border: Border.all(
                  color: accent.withValues(alpha: busy ? .18 : .42),
                  width: 2,
                ),
              ),
            ),
          ),
          if (busy && !still)
            Positioned.fill(
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: palette.primary,
              ),
            ),
          SizedBox.square(
            dimension: _button,
            child: FilledButton(
              onPressed: onPressed,
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return Color.alphaBlend(
                      fill.withValues(alpha: .52),
                      palette.card,
                    );
                  }
                  return states.contains(WidgetState.hovered) ||
                          states.contains(WidgetState.pressed)
                      ? Color.alphaBlend(
                          palette.foreground.withValues(alpha: .1),
                          fill,
                        )
                      : fill;
                }),
                foregroundColor: WidgetStatePropertyAll(foreground),
                shape: WidgetStateProperty.resolveWith(
                  (states) => CircleBorder(
                    side: states.contains(WidgetState.focused)
                        ? BorderSide(color: palette.foreground, width: 3)
                        : BorderSide.none,
                  ),
                ),
                padding: const WidgetStatePropertyAll(EdgeInsets.all(14)),
                elevation: const WidgetStatePropertyAll(0),
                textStyle: WidgetStatePropertyAll(AppTypography.connectButton),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    busy
                        ? (still ? LucideIcons.loaderCircle : LucideIcons.x)
                        : LucideIcons.power,
                    size: 44,
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: const TextStyle(fontFamily: AppFontFamily.sans),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class HomeSubscriptionCard extends StatelessWidget {
  const HomeSubscriptionCard({super.key, required this.subscription});

  final HomeSubscription subscription;

  /// Highlight a plan while there is still time to renew it.
  static const _warningDays = 3;
  static const _warningUsage = .9;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final info = subscription.info;
    final muted = AppTypography.supporting.copyWith(
      color: palette.mutedForeground,
    );
    final header = Row(
      children: [
        Icon(LucideIcons.ticket, size: 18, color: palette.primaryText),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            subscription.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.panelTitle,
          ),
        ),
      ],
    );
    if (info == null) {
      return _card([
        header,
        const SizedBox(height: 10),
        Text(l.homeSubscriptionNoData, style: muted),
      ]);
    }

    final now = DateTime.now();
    final used = info.usedBytes;
    final total = info.totalBytes;
    final fraction = used == null || total == null || total == 0
        ? null
        : (used / total).clamp(0.0, 1.0);
    final expiry = info.expiresAt;
    final days = expiry == null
        ? null
        : (expiry.difference(now).inMilliseconds / Duration.millisecondsPerDay)
              .ceil();
    final trafficWarning = fraction != null && fraction >= _warningUsage;
    final expiryWarning = days != null && days <= _warningDays;

    final traffic = info.unlimited
        ? (l.prototypeTraffic, l.subscriptionPackageUnlimited)
        : info.exhausted
        ? (l.prototypeTraffic, l.subscriptionPackageExhausted)
        : info.remainingBytes != null
        ? (l.subscriptionPackageRemaining, _bytes(info.remainingBytes!))
        : used != null
        ? (l.subscriptionPackageUsed, _bytes(used))
        : total != null
        ? (l.subscriptionPackageTotal, _bytes(total))
        : (l.prototypeTraffic, l.subscriptionPackageNotProvided);
    final trafficDetail = used == null
        ? null
        : fraction != null
        ? '${_bytes(used)} / ${_bytes(total!)}'
        : info.unlimited
        ? l.subscriptionPackageUsedSummary(_bytes(used))
        : null;
    final expiryValue = info.expireTimestamp == 0
        ? l.subscriptionPackageNoExpiry
        : expiry == null
        ? l.subscriptionPackageNotProvided
        : DateFormat.yMMMd(l.localeName).format(expiry.toLocal());
    final expiryDetail = expiry == null
        ? null
        : info.isExpired(now)
        ? l.subscriptionPackageExpired
        : l.subscriptionPackageExpiresInDays(days!);

    Widget fact(String label, String value, String? detail, bool warning) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: muted),
            const SizedBox(height: 4),
            Text(
              value,
              style: AppTypography.panelTitle.copyWith(
                color: warning ? palette.restartingText : palette.foreground,
              ),
            ),
            if (detail != null) ...[
              const SizedBox(height: 2),
              Text(
                detail,
                style: warning
                    ? muted.copyWith(color: palette.restartingText)
                    : muted,
              ),
            ],
          ],
        );
    final facts = [
      fact(traffic.$1, traffic.$2, trafficDetail, trafficWarning),
      fact(
        l.subscriptionPackageExpiry,
        expiryValue,
        expiryDetail,
        expiryWarning,
      ),
    ];
    return _card([
      header,
      const SizedBox(height: 14),
      LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth < 260 ||
                MediaQuery.textScalerOf(context).scale(14) > 18
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: facts,
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 16,
                children: [for (final item in facts) Expanded(child: item)],
              ),
      ),
      if (fraction != null) ...[
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 8,
            color: trafficWarning ? palette.restarting : palette.primary,
            backgroundColor: palette.muted,
            semanticsLabel: l.subscriptionPackageUsed,
          ),
        ),
      ],
      const SizedBox(height: 10),
      Text(
        l.subscriptionPackageUpdatedAt(
          DateFormat.MMMd(l.localeName)
              .add_Hm()
              .format(info.updatedAt.toLocal()),
        ),
        style: muted,
      ),
    ]);
  }

  static Widget _card(List<Widget> children) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  static String _bytes(int value) =>
      '\u2066${formatTraffic(value, connection: true)}\u2069';
}

class HomeServersCard extends StatelessWidget {
  const HomeServersCard({
    super.key,
    required this.servers,
    this.changing = false,
    this.measuring = false,
    this.onMeasure,
    required this.onSelect,
    required this.onAll,
  });

  final List<HomeServer> servers;
  final bool changing, measuring;
  final VoidCallback? onMeasure;

  /// Null while a connection change is in progress.
  final ValueChanged<ServerSelection>? onSelect;
  final VoidCallback? onAll;

  static const _fastLatency = 300;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.prototypeServers,
                    style: AppTypography.panelTitle,
                  ),
                ),
                if (changing) const ButtonProgressIndicator(size: 18),
                if (onMeasure != null)
                  IconButton(
                    key: const ValueKey('home-measure-latency'),
                    tooltip: l.homeMeasureLatency,
                    onPressed: measuring ? null : onMeasure,
                    icon: measuring
                        ? const ButtonProgressIndicator(size: 18)
                        : const Icon(LucideIcons.gauge, size: 20),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                // Keep names readable when latency no longer fits beside them.
                final compact =
                    constraints.maxWidth < 380 ||
                    MediaQuery.textScalerOf(context).scale(14) > 18;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final server in servers)
                      _row(context, server, compact: compact),
                  ],
                );
              },
            ),
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const ValueKey('home-all-servers'),
                onPressed: onAll,
                icon: const Icon(LucideIcons.list, size: 18),
                label: Text(
                  l.homeAllServers,
                  style: const TextStyle(fontFamily: AppFontFamily.sans),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    HomeServer server, {
    required bool compact,
  }) {
    final palette = ColorManager.palette(context);
    final selected = server.selected;
    final radius = BorderRadius.circular(AppRadii.control);
    final muted = AppTypography.supporting.copyWith(
      color: palette.mutedForeground,
    );
    final latency = server.latency;
    final health = latency == null ? server.health : null;
    final detail = [
      if (compact) ?health,
      ?server.detail,
    ].where((value) => value.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? palette.selectedSurface : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: selected
                ? BorderSide(color: palette.primary.withValues(alpha: .35))
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: selected || onSelect == null
                ? null
                : () => onSelect!(server.selection),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(
                      server.selection.kind == SelectionKind.server
                          ? LucideIcons.server
                          : LucideIcons.zap,
                      size: 18,
                      color: selected
                          ? palette.primaryText
                          : palette.mutedForeground,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            server.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.rowTitle.copyWith(
                              color: selected
                                  ? palette.primaryText
                                  : palette.foreground,
                            ),
                          ),
                          if (detail.isNotEmpty)
                            Text(
                              detail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: muted,
                            ),
                        ],
                      ),
                    ),
                    if (!compact && health != null) ...[
                      const SizedBox(width: 10),
                      Text(health, style: muted),
                    ],
                    if (latency != null) ...[
                      const SizedBox(width: 10),
                      Text(
                        AppLocalizations.of(context)!.homeLatency(latency),
                        style: AppTypography.control.copyWith(
                          color: latency <= _fastLatency
                              ? palette.runningText
                              : palette.restartingText,
                        ),
                      ),
                    ],
                    if (selected) ...[
                      const SizedBox(width: 10),
                      Icon(
                        LucideIcons.circleCheck,
                        size: 18,
                        color: palette.primaryText,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
