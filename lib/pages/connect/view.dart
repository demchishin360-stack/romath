import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:onexray/pages/shared/alert.dart';
import 'package:onexray/pages/shared/widgets/setting_row.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/core/tools/traffic_format.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/pages/shared/widgets/responsive_content.dart';
import 'package:onexray/pages/shared/widgets/page_empty_state.dart';
import 'package:onexray/pages/connect/decorations.dart';
import 'package:onexray/pages/connect/dot_cat.dart';
import 'package:onexray/pages/connect/dot_widgets.dart';
import 'package:onexray/service/shared/event_bus/look.dart';
import 'package:onexray/pages/connect/home_cards.dart';
import 'package:onexray/pages/connect/mode_card.dart';
import 'package:onexray/pages/connect/new_year.dart';
import 'package:onexray/pages/connect/runtime_observatory.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/connect/failure.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class ConnectView extends StatelessWidget {
  const ConnectView({
    super.key,
    required this.view,
    this.trafficBuilder,
    required this.hasServers,
    required this.expert,
    required this.raws,
    required this.activeRawId,
    this.pendingChange,
    required this.location,
    this.targetKind,
    this.runningPath,
    this.fallbackMessage,
    this.locationDetail,
    this.locationHealth,
    this.showFinalExit = false,
    this.finalExit,
    this.finalExitDetail,
    required this.method,
    this.methodDetail,
    this.methodEnabled = true,
    this.showCaptureMode = false,
    this.proxyMode = false,
    this.proxyPort = 10808,
    required this.onConnection,
    required this.onAddServers,
    required this.onServer,
    this.onFinalExit,
    this.providerConfigurationCount = 0,
    this.onProviderConfigurations,
    this.homeServers = const [],
    this.homeSubscriptions = const [],
    this.onSelectServer,
    this.measuringLatency = false,
    this.onMeasureLatency,
    required this.onMethod,
    this.mode,
    this.onMode,
    this.onChooseApps,
    this.onBlockAds,
    this.trouble = false,
    this.onRepair,
    this.tiles,
    this.decoration,
    this.pet = false,
    this.onPet,
  });

  /// Null for complete configurations, which carry their own rules.
  final HomeModeState? mode;
  final ValueChanged<HomeMode>? onMode;
  final VoidCallback? onChooseApps;
  final ValueChanged<bool>? onBlockAds;

  /// Connected, but sites do not open.
  final bool trouble;

  /// Null when the current choice cannot be repaired automatically.
  final VoidCallback? onRepair;

  /// Ways into the smaller features, below the servers.
  final Widget? tiles;

  /// Item on the button, lights or flags above it, sparks on success.
  final DecorationKind? decoration;

  /// Shows the dot cat above the next card.
  final bool pet;
  final VoidCallback? onPet;
  final ConnectionView view;
  final Widget Function(bool desktop)? trafficBuilder;
  final bool hasServers;
  final bool expert;
  final List<CoreConfigData> raws;
  final int? activeRawId;
  final String? pendingChange;
  final String location;
  final String? targetKind;
  final String? runningPath;
  final String? fallbackMessage;
  final String? locationDetail, locationHealth, methodDetail;
  final bool showFinalExit;
  final String? finalExit, finalExitDetail;
  final String method;
  final bool methodEnabled;
  final bool showCaptureMode;
  final bool proxyMode;
  final int proxyPort;
  final VoidCallback onConnection, onAddServers, onServer, onMethod;
  final VoidCallback? onFinalExit;
  final int providerConfigurationCount;
  final VoidCallback? onProviderConfigurations;

  /// Empty for complete configurations, which use the plan row instead.
  final List<HomeServer> homeServers;
  final List<HomeSubscription> homeSubscriptions;
  final ValueChanged<ServerSelection>? onSelectServer;
  final bool measuringLatency;
  final VoidCallback? onMeasureLatency;

  bool get _connectionPending => pendingChange == 'connection';
  bool get _busy => view.busy || _connectionPending;
  bool get _idle => !_busy && pendingChange == null;
  bool get _proxy => view.runtime?.isProxy ?? proxyMode;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final mobile =
        MediaQuery.sizeOf(context).width <= AppLayout.mobileBreakpoint;
    final raw = raws.where((row) => row.id == activeRawId).firstOrNull;
    final hasRuntime = view.canDisconnect && view.runtime != null;
    final runtimeName = hasRuntime
        ? view.runtime?.profile?.name ??
              view.runtime?.rawName ??
              runningPath ??
              l.prototypeCompleteXrayConfiguration
        : null;
    Widget choice(
      IconData icon,
      String label,
      String value,
      String? detail,
      VoidCallback? action, {
      Key? key,
      bool selected = false,
      bool includeLabel = true,
    }) => Semantics(
      key: key,
      selected: selected,
      button: action != null,
      child: InkWell(
        onTap: action,
        borderRadius: BorderRadius.circular(AppRadii.control),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? palette.selectedSurface : null,
            borderRadius: BorderRadius.circular(AppRadii.control),
            border: selected ? Border.all(color: palette.border) : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? palette.primaryText : palette.mutedStrong,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: AppTypography.rowTitle.copyWith(
                        color: selected
                            ? palette.primaryText
                            : palette.foreground,
                      ),
                    ),
                    if ((includeLabel && label != value) ||
                        (detail != null && detail.isNotEmpty)) ...[
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (includeLabel && label != value) label,
                          if (detail != null && detail.isNotEmpty) detail,
                        ].join(' · '),
                        style: AppTypography.supporting.copyWith(
                          color: palette.mutedForeground,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (action != null)
                Icon(
                  LucideIcons.chevronRightDir,
                  size: 18,
                  color: palette.mutedForeground,
                ),
            ],
          ),
        ),
      ),
    );
    if (!hasServers && raws.isEmpty && !view.canDisconnect && !_busy) {
      return ResponsiveContent(
        child: PageEmptyState(onAddServers: onAddServers),
      );
    }
    final session = Card(
      key: const ValueKey('connection-session'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.connectionSessionTitle, style: AppTypography.panelTitle),
            const SizedBox(height: 16),
            Row(
              key: const ValueKey('connection-session-runtime'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    LucideIcons.activity,
                    size: 18,
                    color: hasRuntime
                        ? palette.mutedStrong
                        : palette.mutedForeground,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SessionText(
                        value: runtimeName,
                        style: AppTypography.rowTitle.copyWith(
                          color: hasRuntime
                              ? palette.foreground
                              : palette.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _SessionText(
                        value: hasRuntime ? locationHealth : null,
                        style: AppTypography.supporting.copyWith(
                          color: palette.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            trafficBuilder?.call(false) ?? TrafficReadout(view: view),
          ],
        ),
      ),
    );
    final plan = Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.connectionPlan, style: AppTypography.panelTitle),
            const SizedBox(height: 16),
            if (showCaptureMode) ...[
              choice(
                _proxy ? LucideIcons.network : LucideIcons.shield,
                l.desktopCaptureMode,
                _proxy ? l.desktopLocalProxy : l.desktopVpnTunnel,
                null,
                null,
                includeLabel: false,
              ),
              const SizedBox(height: 8),
            ],
            if (homeServers.isEmpty)
              choice(
                expert || !methodEnabled
                    ? LucideIcons.fileJson
                    : LucideIcons.server,
                targetKind ??
                    (expert || !methodEnabled
                        ? l.serverCompleteConfigurationsTab
                        : l.prototypeServers),
                expert ? (raw?.name ?? l.prototypeNotSelected) : location,
                locationDetail,
                _busy || pendingChange != null ? null : onServer,
                selected: true,
              ),
            if (providerConfigurationCount > 0) ...[
              if (homeServers.isEmpty) const SizedBox(height: 8),
              choice(
                LucideIcons.fileJson,
                l.providerConfigurationsTitle,
                l.providerConfigurationsTitle,
                l.providerConfigurationCount(providerConfigurationCount),
                _busy || pendingChange != null
                    ? null
                    : onProviderConfigurations,
              ),
            ],
            if (showFinalExit) ...[
              const SizedBox(height: 8),
              choice(
                LucideIcons.gitBranch,
                l.prototypeVpnFinalExit,
                finalExit ?? l.prototypeVpnFinalExit,
                finalExit == null ? l.prototypeNotSet : finalExitDetail,
                _busy || pendingChange != null ? null : onFinalExit,
                key: const ValueKey('connection-plan-final-exit'),
              ),
            ],
            if (mode == null) ...[
              const SizedBox(height: 8),
              choice(
                LucideIcons.route,
                l.navigationRouting,
                method,
                methodDetail,
                methodEnabled && !expert && !_busy ? onMethod : null,
                includeLabel: false,
              ),
            ],
          ],
        ),
      ),
    );
    final gutter = mobile ? 16.0 : 28.0;
    return SingleChildScrollView(
      key: const ValueKey('connection-single-column'),
      padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 28),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ResponsiveContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _status(context),
                if (fallbackMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Semantics(
                      liveRegion: true,
                      child: ShadAlert(
                        icon: const Icon(LucideIcons.info, size: 18),
                        description: Text(fallbackMessage!),
                      ),
                    ),
                  ),
                if (pet)
                  Align(
                    alignment: AlignmentDirectional.bottomEnd,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: 12,
                        end: 22,
                      ),
                      child: DotCat(
                        awake: view.phase != ConnectionPhase.disconnected,
                        onPet: onPet,
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 16),
                if (mode != null) ...[
                  HomeModeCard(
                    state: mode!,
                    changing: pendingChange == 'method',
                    onSelect: _idle ? onMode : null,
                    onChooseApps: _idle ? onChooseApps : null,
                    onBlockAds: _idle ? onBlockAds : null,
                    onMore: _idle ? onMethod : null,
                  ),
                  const SizedBox(height: 16),
                ],
                // Without a server list the plan itself holds the target choice.
                if (homeServers.isEmpty) ...[
                  plan,
                  const SizedBox(height: 16),
                  _details(context, session),
                ] else ...[
                  _details(context, session),
                  // The mode row covers an ordinary plan; anything set on top
                  // of it stays visible.
                  if (mode == null ||
                      finalExit != null ||
                      providerConfigurationCount > 0) ...[
                    const SizedBox(height: 16),
                    plan,
                  ],
                ],
              ],
            ),
          ),
          // Hangs over the page padding and the edge of the first card.
          if (decoration == DecorationKind.party)
            Positioned(
              top: -16,
              left: -gutter,
              right: -gutter,
              child: const PartyFlags(),
            ),
          if (decoration == DecorationKind.newYear)
            Positioned(
              top: -16,
              left: -gutter,
              right: -gutter,
              child: Garland(
                state: _busy
                    ? GarlandState.running
                    : view.phase == ConnectionPhase.connected
                    ? GarlandState.on
                    : GarlandState.off,
              ),
            ),
        ],
      ),
    );
  }

  Widget _proxyEndpoints(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final port =
        int.tryParse(view.runtime?.request.socksPort ?? '') ?? proxyPort;
    final automatic = view.systemProxyActive;
    final requested =
        view.runtime?.configuration.policy.autoSetSystemProxy == true;
    Widget endpoint(String label, String address) => SettingRow(
      title: label,
      value: address,
      valueTextDirection: TextDirection.ltr,
      trailing: IconButton(
        tooltip: l.desktopCopyProxyAddress,
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: address));
          if (context.mounted) {
            ContextAlert.showToast(context, l.automationCopied);
          }
        },
        icon: const Icon(LucideIcons.copy, size: 18),
      ),
    );
    return SettingSection(
      key: const ValueKey('connection-proxy-endpoints'),
      title: l.desktopLocalProxy,
      padding: EdgeInsets.zero,
      children: [
        endpoint(l.desktopProxyHttp, 'http://127.0.0.1:$port'),
        endpoint(l.desktopProxySocks, 'socks5://127.0.0.1:$port'),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            automatic
                ? l.desktopSystemProxyActive
                : requested
                ? l.desktopSystemProxyInactive
                : l.desktopProxyManualHint,
            style: AppTypography.supporting.copyWith(
              color: ColorManager.secondaryText(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _status(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final connected = view.phase == ConnectionPhase.connected;
    final canDisconnect = view.canDisconnect;
    final failed = view.failed && !connected;
    final presentationPhase = failed ? ConnectionPhase.failed : view.phase;
    final title = switch (presentationPhase) {
      ConnectionPhase.disconnected =>
        _proxy ? l.desktopProxyStopped : l.prototypeDisconnected,
      ConnectionPhase.preparing => l.connectionPreparing,
      ConnectionPhase.connecting => l.prototypeConnecting,
      ConnectionPhase.connected =>
        _proxy ? l.desktopProxyRunning : l.prototypeConnected,
      ConnectionPhase.disconnecting => l.prototypeDisconnecting,
      ConnectionPhase.failed => l.prototypeConnectionFailed,
    };
    final blocked = trouble && connected && !_busy;
    final detail = switch (presentationPhase) {
      ConnectionPhase.disconnected => l.prototypeReadyToProtectConnection,
      ConnectionPhase.preparing ||
      ConnectionPhase.connecting => l.prototypePreparingSecureConnection,
      ConnectionPhase.connected when _proxy =>
        view.systemProxyActive
            ? l.desktopSystemProxyActive
            : l.desktopProxyRunning,
      // The clock already says how long the session has been protected.
      ConnectionPhase.connected => null,
      ConnectionPhase.disconnecting => l.prototypeFinishingConnection,
      ConnectionPhase.failed => connectionFailureMessage(
        l,
        issue: view.issue,
        error: view.error,
        permission: view.permission,
      ),
    };
    final palette = ColorManager.palette(context);
    final waitingForPhase = _connectionPending && !view.busy;
    final action = waitingForPhase
        ? l.prototypePleaseWait
        : canDisconnect
        ? l.prototypeDisconnect
        : view.phase == ConnectionPhase.disconnecting
        ? l.prototypePleaseWait
        : view.busy
        ? l.prototypeCancel
        : failed
        ? l.prototypeTryAgain
        : l.homeConnect;
    final muted = AppTypography.connectStatusDetail.copyWith(
      color: palette.mutedForeground,
    );
    final messages = <Widget>[
      Semantics(
        liveRegion: true,
        child: Text(
          blocked ? l.homeSitesTrouble : title,
          style: AppTypography.connectStatusTitle.copyWith(
            color: failed ? palette.destructive : palette.foreground,
          ),
        ),
      ),
      if (blocked)
        Text(l.homeSitesTroubleHint, style: muted)
      else if (detail != null && (connected || _busy || failed))
        Text(
          detail,
          style: failed ? muted.copyWith(color: palette.destructive) : muted,
        ),
      if (view.issue == 'selectionReset')
        Semantics(
          liveRegion: true,
          child: Text(
            l.prototypeNameActive(l.prototypeAutomaticSelection),
            style: AppTypography.metadata,
          ),
        ),
      if (view.failed && !failed)
        Text(
          l.prototypeCheckNetwork,
          style: AppTypography.supporting.copyWith(color: palette.destructive),
        ),
      if (onRepair != null && !_busy)
        if (blocked || failed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton.icon(
              key: const ValueKey('home-repair'),
              style: FilledButton.styleFrom(minimumSize: const Size(200, 48)),
              onPressed: onRepair,
              icon: const Icon(LucideIcons.wrench, size: 18),
              label: Text(l.repairTitle),
            ),
          )
        else if (connected)
          TextButton(
            key: const ValueKey('home-repair-question'),
            onPressed: onRepair,
            child: Text(l.homeSiteQuestion),
          ),
    ];
    final mode = Text(
      _proxy ? l.desktopLocalProxy : l.prototypeSystemVpn,
      style: AppTypography.badge.copyWith(color: palette.mutedForeground),
    );
    HomeConnectButton button(Color surface) => HomeConnectButton(
      decoration: decoration,
      surface: surface,
      label: action,
      connected: connected,
      failed: failed,
      busy: _busy,
      trouble: blocked,
      startedAt: connected ? view.runtime?.startedAt : null,
      onPressed:
          view.phase == ConnectionPhase.disconnecting ||
              (pendingChange != null && !view.busy)
          ? null
          : onConnection,
    );
    Widget clock(double fontSize) => SessionClock(
      key: const ValueKey('connection-clock'),
      startedAt: connected ? view.runtime?.startedAt : null,
      semanticsLabel: l.connectionSessionDuration,
      fontSize: fontSize,
    );
    return Card(
      key: const ValueKey('connection-status'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (!_wide(context, constraints)) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: DefaultTextStyle.merge(
                textAlign: TextAlign.center,
                child: Column(
                  children: [
                    mode,
                    const SizedBox(height: 18),
                    button(palette.card),
                    const SizedBox(height: 22),
                    clock(56),
                    const SizedBox(height: 16),
                    Column(spacing: 8, children: messages),
                  ],
                ),
              ),
            );
          }
          return ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _wideStatusHeight),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        spacing: 24,
                        children: [
                          mode,
                          clock(96),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 8,
                            children: messages,
                          ),
                        ],
                      ),
                    ),
                  ),
                  ColoredBox(
                    color: palette.popover,
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Center(
                        widthFactor: 1,
                        child: button(palette.popover),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Servers beside the session and subscriptions when space allows.
  Widget _details(BuildContext context, Widget sessionCard) {
    final servers = homeServers.isEmpty
        ? null
        : HomeServersCard(
            servers: homeServers,
            changing: pendingChange == 'selection',
            measuring: measuringLatency,
            onMeasure: onMeasureLatency,
            onSelect: _idle ? onSelectServer : null,
            onAll: _idle ? onServer : null,
          );
    final subscriptions = [
      for (final subscription in homeSubscriptions)
        HomeSubscriptionCard(subscription: subscription),
    ];
    Widget column(List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: children,
    );
    final session = column([
      if (view.runtime?.isProxy == true && view.canDisconnect)
        _proxyEndpoints(context),
      sessionCard,
    ]);
    if (servers == null) return column([session, ?tiles, ...subscriptions]);
    return LayoutBuilder(
      builder: (context, constraints) => column([
        if (_wide(context, constraints))
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              Expanded(child: servers),
              Expanded(child: session),
            ],
          )
        else ...[
          servers,
          session,
        ],
        ?tiles,
        ...subscriptions,
      ]),
    );
  }

  static const _wideContent = 640.0;
  static const _wideStatusHeight = 280.0;

  static bool _wide(BuildContext context, BoxConstraints constraints) =>
      constraints.maxWidth >= _wideContent &&
      MediaQuery.textScalerOf(context).scale(14) <= 18;
}

/// Keep reserved text rows stable while unknown session values are replaced.
class _SessionText extends StatelessWidget {
  const _SessionText({required this.value, required this.style});

  final String? value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      value ?? '—',
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    return SizedBox(
      height:
          MediaQuery.textScalerOf(context).scale(style.fontSize!) *
          style.height!,
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: value == null ? text : Tooltip(message: value!, child: text),
      ),
    );
  }
}

class TrafficReadout extends StatefulWidget {
  const TrafficReadout({super.key, required this.view, this.desktop = false});
  final ConnectionView view;
  final bool desktop;

  @override
  State<TrafficReadout> createState() => _TrafficReadoutState();
}

class _TrafficReadoutState extends State<TrafficReadout>
    with SecondTicker<TrafficReadout> {
  final _download = <int>[], _upload = <int>[];

  ConnectionView get view => widget.view;

  @override
  bool get ticking =>
      view.phase == ConnectionPhase.connected && view.metricsAvailable;

  @override
  void onSecond() => setState(() {
    for (final (samples, speed) in [
      (_download, view.downloadSpeed),
      (_upload, view.uploadSpeed),
    ]) {
      samples.add(speed);
      if (samples.length > DotChart.columns) samples.removeAt(0);
    }
  });

  @override
  void didUpdateWidget(TrafficReadout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (view.phase != ConnectionPhase.connected ||
        view.runtime?.startedAt != oldWidget.view.runtime?.startedAt) {
      _download.clear();
      _upload.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final live = ticking;
    final muted = AppTypography.supporting.copyWith(
      color: palette.mutedForeground,
    );
    Widget number(String value, TextStyle style) => SizedBox(
      height:
          MediaQuery.textScalerOf(context).scale(style.fontSize!) *
          style.height!,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            value,
            maxLines: 1,
            textDirection: TextDirection.ltr,
            style: style,
          ),
        ),
      ),
    );
    Widget metric(
      String arrow,
      String title,
      int speed,
      int? total,
      List<int> samples,
    ) => Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.popover,
        border: Border.all(color: palette.cardBorder),
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 6,
            children: [
              ExcludeSemantics(child: Text(arrow, style: muted)),
              Expanded(child: Text(title, style: muted)),
            ],
          ),
          const SizedBox(height: 8),
          number(
            live ? '${formatTraffic(speed, connection: true)}/s' : '—',
            AppTypography.metric,
          ),
          const SizedBox(height: 12),
          DotChart(samples: live ? List.of(samples) : const []),
          const SizedBox(height: 10),
          number(
            !live || total == null
                ? '—'
                : formatTraffic(total, connection: true),
            muted,
          ),
        ],
      ),
    );
    final items = [
      metric(
        '↓',
        l.prototypeDownload,
        view.downloadSpeed,
        view.traffic?.downlink,
        _download,
      ),
      metric(
        '↑',
        l.prototypeUpload,
        view.uploadSpeed,
        view.traffic?.uplink,
        _upload,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final gap = constraints.maxWidth < 520 ? 8.0 : 12.0;
            final large = MediaQuery.textScalerOf(context).scale(14) > 18;
            if (constraints.maxWidth < 300 || large) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: items,
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in items.indexed) ...[
                    if (item.$1 > 0) SizedBox(width: gap),
                    Expanded(child: item.$2),
                  ],
                ],
              ),
            );
          },
        ),
        RuntimeObservatoryReadout(view: view, desktop: widget.desktop),
      ],
    );
  }
}
