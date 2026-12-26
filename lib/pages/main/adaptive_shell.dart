import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/core/app_update/android_updater.dart';
import 'package:onexray/core/tools/logger.dart';
import 'package:onexray/core/tools/platform.dart';
import 'package:onexray/pages/journal/awards.dart';
import 'package:onexray/pages/main/navigation.dart';
import 'package:onexray/pages/main/desktop_window.dart';
import 'package:onexray/pages/main/menu_actions.dart';
import 'package:onexray/pages/shared/alert.dart';
import 'package:onexray/pages/shared/connection_probe_notice.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/dot_background.dart';
import 'package:onexray/pages/theme/dot_logo.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/icons.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/pages/theme/motion.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/settings/app_update/service.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:onexray/service/shared/event_bus/state.dart';
import 'package:onexray/service/manager.dart';
import 'package:onexray/service/shared/failure.dart';
import 'package:onexray/service/shared/menu/short_cut/service.dart';
import 'package:onexray/service/shared/menu/settings/service.dart';
import 'package:onexray/service/shared/menu/tray/service.dart';
import 'package:onexray/service/shared/share/service.dart';

class AdaptiveMainShell extends StatefulWidget {
  const AdaptiveMainShell({
    super.key,
    required this.navigationShell,
    required this.hasActiveModal,
    this.initializeServices,
    this.settingsMenuService,
    this.shareService,
    this.modalChanges,
  });

  final StatefulNavigationShell navigationShell;
  final bool Function(AppPrimaryDestination) hasActiveModal;
  final Future<void> Function(BuildContext context)? initializeServices;
  final MacOSSettingsMenuService? settingsMenuService;
  final ShareService? shareService;
  final Listenable? modalChanges;

  @override
  State<AdaptiveMainShell> createState() => _AdaptiveMainShellState();
}

class _AdaptiveMainShellState extends State<AdaptiveMainShell> {
  static const _mobileBarRadius = 28.0;
  static const _mobileTabRadius = 22.0;

  Future<void>? _servicesReady;
  bool _menusAttached = false;
  late final _settingsMenu =
      widget.settingsMenuService ?? MacOSSettingsMenuService();
  late final _shareService = widget.shareService ?? ShareService();
  StreamSubscription<void>? _appLinkSubscription;
  StreamSubscription<void>? _updateSubscription;
  bool _updateRequested = false;
  GoRouter? _router;
  IncomingAppLink? _activeAppLink;
  bool _appLinkDrainScheduled = false;
  bool _settingsNavigationScheduled = false;

  StatefulNavigationShell get navigationShell => widget.navigationShell;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _servicesReady ??= _initializeServices();
    if (_menusAttached) _refreshQuickActions();
  }

  Future<void> _initializeServices() {
    return (widget.initializeServices ?? ServiceManager.serviceInit)(context);
  }

  void _scheduleAppLinkDrain() {
    if (!mounted || _appLinkDrainScheduled) return;
    _appLinkDrainScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _appLinkDrainScheduled = false;
      if (!mounted) return;
      unawaited(_drainAppLink());
      unawaited(_drainUpdateRequest());
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _requestUpdate() {
    _updateRequested = true;
    _scheduleAppLinkDrain();
  }

  /// Opens the release notes after a tap on the update notification.
  Future<void> _drainUpdateRequest() async {
    if (!_updateRequested || !_canOpenAppLink()) return;
    _updateRequested = false;
    final service = AppUpdateService();
    final result = await service.checkForUpdate();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    switch (result.status) {
      case AppUpdateCheckStatus.available:
        final update = result.updateInfo!;
        unawaited(service.prepareUpdateInBackground(update));
        await context.pushAppUpdateDialog(update);
      case AppUpdateCheckStatus.upToDate:
        ContextAlert.showToast(context, l10n.appUpdateAlreadyLatest);
      case AppUpdateCheckStatus.failed:
        ContextAlert.showToast(context, l10n.appUpdateCheckFailed);
    }
  }

  Future<void> _drainAppLink() async {
    if (_activeAppLink != null || !_canOpenAppLink()) return;
    final event = _shareService.claimNextAppLink();
    if (event == null) return;
    _activeAppLink = event;
    try {
      await context.pushScoped(
        AppPageDestination.serversImport,
        extra: event.uri.toString(),
      );
    } catch (_) {
      ygLogger('open incoming share failed');
    } finally {
      _shareService.finishAppLink(event);
      if (identical(_activeAppLink, event)) _activeAppLink = null;
      if (mounted) _scheduleAppLinkDrain();
    }
  }

  void _refreshQuickActions() {
    unawaited(ShortCutService().refresh(AppLocalizations.of(context)!));
  }

  void _attachMenus() {
    if (_menusAttached) return;
    _menusAttached = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _router = GoRouter.of(context);
      _router!.routerDelegate.addListener(_scheduleAppLinkDrain);
      widget.modalChanges?.addListener(_scheduleAppLinkDrain);
      _appLinkSubscription = _shareService.pendingAppLinksChanged.listen(
        (_) => _scheduleAppLinkDrain(),
      );
      if (AppPlatform.isAndroid) {
        _updateSubscription = AndroidAppUpdaterApi.openRequests.listen(
          (_) => unawaited(_takeUpdateRequest()),
        );
        unawaited(_takeUpdateRequest());
      }
      // Links received during Setup or service initialization precede this
      // subscription. Read once after the main navigation has rendered.
      _scheduleAppLinkDrain();
      TrayService().onConfigurationChange = (values, label, validate) =>
          applyTrayConfiguration(context, values, label, validate);
      TrayService().onSubscriptionFormatConfirmation = (name) =>
          confirmTraySubscriptionFormat(context, name);
      ShortCutService().attach(
        (action) => handleMobileQuickAction(context, action),
      );
      _settingsMenu.attach(
        owner: this,
        canNavigate: _canOpenSettings,
        openSettings: _openSettings,
      );
      _refreshQuickActions();
    });
  }

  Future<void> _takeUpdateRequest() async {
    try {
      if (await AndroidAppUpdaterApi.takeOpenRequest() && mounted) {
        _requestUpdate();
      }
    } catch (error) {
      ygLogger('read update request failed: $error');
    }
  }

  @override
  void dispose() {
    unawaited(_updateSubscription?.cancel());
    _router?.routerDelegate.removeListener(_scheduleAppLinkDrain);
    widget.modalChanges?.removeListener(_scheduleAppLinkDrain);
    unawaited(_appLinkSubscription?.cancel());
    final activeAppLink = _activeAppLink;
    if (activeAppLink != null) _shareService.finishAppLink(activeAppLink);
    _settingsMenu.detach(this);
    ShortCutService().detach();
    TrayService().onConfigurationChange = null;
    TrayService().onSubscriptionFormatConfirmation = null;
    super.dispose();
  }

  bool _canOpenAppLink() {
    if (!_canOpenSettings()) return false;
    final location = GoRouter.of(context)
        .routerDelegate
        .currentConfiguration
        .last
        .matchedLocation;
    // These workflows used to be routed dialogs. Their full-page presentation
    // permits Settings branch changes, but an incoming import must still wait
    // rather than push another form over the active manual draft.
    return !{
      AppPageDestination.serversImport,
      AppPageDestination.serverEditor,
      AppPageDestination.subscriptionEdit,
    }.any((page) => location.endsWith('/${page.segment}'));
  }

  bool _canOpenSettings() {
    if (!mounted || !_menusAttached) return false;
    final location = GoRouter.of(context)
        .routerDelegate
        .currentConfiguration
        .last
        .matchedLocation;
    if ({
      ...AppPageDestination.adaptiveDialogs,
      AppPageDestination.appUpdate,
    }.any((page) => location.endsWith('/${page.segment}'))) {
      return false;
    }
    for (final primary in AppPrimaryDestination.values) {
      if (location == primary.rootPath ||
          location.startsWith('${primary.rootPath}/')) {
        return !widget.hasActiveModal(primary);
      }
    }
    return false;
  }

  void _openSettings() {
    if (_settingsNavigationScheduled || !_canOpenSettings()) return;
    _settingsNavigationScheduled = true;
    // go_router saves a branch's latest match list when its Shell widget is
    // updated. Switching before a pending push builds would save the old stack
    // and discard that page. Let it commit, then recheck popup admission.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _settingsNavigationScheduled = false;
      if (!_canOpenSettings()) return;
      navigationShell.goBranch(
        AppPrimaryDestination.settings.index,
        initialLocation: false,
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _retry() {
    final servicesReady = _initializeServices();
    setState(() {
      _servicesReady = servicesReady;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _servicesReady,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SelectableText(
                      appFailureMessage(
                        AppLocalizations.of(context)!,
                        snapshot.error,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      key: const ValueKey('service-initialization-retry'),
                      onPressed: _retry,
                      child: Text(AppLocalizations.of(context)!.buttonRetry),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        _attachMenus();
        return ConnectionProbeNotice(
          failures: ConnectionCoordinator.instance.startupProbeFailure,
          consume: ConnectionCoordinator.instance.consumeStartupProbeFailure,
          child:
              BlocSelector<
                AppEventBus,
                AppEventBusState,
                AppUpdateSessionState?
              >(
                selector: (state) => state.appUpdateSession,
                builder: (context, appUpdateSession) => LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth > AppLayout.mobileBreakpoint) {
                      return _railScaffold(
                        context,
                        constraints.maxWidth,
                        appUpdateSession,
                      );
                    }
                    return _bottomNavigationScaffold(context);
                  },
                ),
              ),
        );
      },
    );
  }

  Widget _bottomNavigationScaffold(BuildContext context) {
    final palette = ColorManager.palette(context);
    return DotBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: AwardNotice(child: navigationShell),
        bottomNavigationBar:
            navigationShell
                    .shellRouteContext
                    .match
                    .matches
                    .last
                    .matchedLocation !=
                AppPrimaryDestination
                    .values[navigationShell.currentIndex]
                    .rootPath
            ? null
            : AppStyle.current.material
            ? _materialNavigation(context)
            : SafeArea(
                top: false,
                child: Container(
                  key: const ValueKey('primary-mobile-navigation'),
                  margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: palette.popover,
                    border: Border.all(color: palette.border),
                    borderRadius: BorderRadius.circular(_mobileBarRadius),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final primary in AppPrimaryDestination.values)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                              ),
                              child: _mobileDestination(context, primary),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  /// The edge-to-edge Material 3 bar: only the icon sits on the indicator.
  Widget _materialNavigation(BuildContext context) {
    final palette = ColorManager.palette(context);
    return Material(
      key: const ValueKey('primary-mobile-navigation'),
      color: palette.card,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final primary in AppPrimaryDestination.values)
                  Expanded(child: _materialDestination(context, primary)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _materialDestination(
    BuildContext context,
    AppPrimaryDestination primary,
  ) {
    final palette = ColorManager.palette(context);
    final selected = primary.index == navigationShell.currentIndex;
    return Semantics(
      key: ValueKey('primary-navigation-${primary.name}'),
      label: _label(context, primary),
      selected: selected,
      button: true,
      child: InkWell(
        onTap: () => context.goPrimary(navigationShell, primary),
        borderRadius: BorderRadius.circular(_mobileTabRadius),
        child: ExcludeSemantics(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 4,
              children: [
                AnimatedContainer(
                  duration: AppMotion.durationOf(
                    context,
                    const Duration(milliseconds: 200),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  decoration: ShapeDecoration(
                    color: selected
                        ? palette.selectedFill
                        : palette.selectedFill.withValues(alpha: 0),
                    shape: const StadiumBorder(),
                  ),
                  child: Icon(
                    _icon(primary),
                    size: 20,
                    color: selected
                        ? palette.onSelectedFill
                        : palette.mutedForeground,
                  ),
                ),
                Text(
                  _label(context, primary),
                  textAlign: TextAlign.center,
                  style:
                      (selected
                              ? AppTypography.selectedMobileNavigationLabel
                              : AppTypography.mobileNavigationLabel)
                          .copyWith(
                            color: selected
                                ? palette.foreground
                                : palette.mutedForeground,
                          ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _mobileDestination(
    BuildContext context,
    AppPrimaryDestination primary,
  ) {
    final palette = ColorManager.palette(context);
    final selected = primary.index == navigationShell.currentIndex;
    final color = selected
        ? palette.primaryForeground
        : palette.mutedForeground;
    return Semantics(
      key: ValueKey('primary-navigation-${primary.name}'),
      label: _label(context, primary),
      selected: selected,
      button: true,
      child: Material(
        color: selected ? palette.primarySolid : Colors.transparent,
        borderRadius: BorderRadius.circular(_mobileTabRadius),
        child: InkWell(
          onTap: () => context.goPrimary(navigationShell, primary),
          borderRadius: BorderRadius.circular(_mobileTabRadius),
          hoverColor: selected ? palette.primarySolid : palette.secondary,
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: AppLayout.touchExtent(
                  62,
                  platform: Theme.of(context).platform,
                ),
                minWidth: AppLayout.touchExtent(
                  0,
                  platform: Theme.of(context).platform,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(_icon(primary), size: 20, color: color),
                    const SizedBox(height: 6),
                    Text(
                      _label(context, primary),
                      textAlign: TextAlign.center,
                      style:
                          (selected
                                  ? AppTypography.selectedMobileNavigationLabel
                                  : AppTypography.mobileNavigationLabel)
                              .copyWith(color: color),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _railScaffold(
    BuildContext context,
    double width,
    AppUpdateSessionState? appUpdateSession,
  ) {
    final compact = width <= AppLayout.compactDesktopBreakpoint;
    final sidebarWidth = !compact
        ? AppLayout.desktopSidebarWidth
        : AppLayout.compactSidebarWidth;
    final palette = ColorManager.palette(context);
    final nativeSidebar = DesktopWindowFrame.hasNativeSidebar(context);
    return Scaffold(
      // Keep landscape cutouts outside the sidebar's usable content width.
      body: DotBackground(
        child: SafeArea(
          top: false,
          bottom: false,
          child: Row(
            children: [
              SizedBox(
                key: const ValueKey('primary-desktop-navigation'),
                width: sidebarWidth,
                child: ColoredBox(
                  // Material You tints the drawer; the dot grid stays visible
                  // in the matrix design.
                  color: AppStyle.current.material
                      ? palette.sidebar
                      : Colors.transparent,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.sidebarHorizontal,
                        AppSpacing.sidebarVertical,
                        AppSpacing.sidebarHorizontal,
                        AppSpacing.sidebarBottom,
                      ),
                      child: _sidebarContent(
                        context,
                        appUpdateSession: appUpdateSession,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ColoredBox(
                  key: const ValueKey('primary-content'),
                  color: palette.background,
                  child:
                      nativeSidebar &&
                          Directionality.of(context) == TextDirection.ltr
                      ? MediaQuery.removePadding(
                          context: context,
                          removeTop: true,
                          child: AwardNotice(child: navigationShell),
                        )
                      // In RTL the content, not the sidebar, is below the native
                      // controls on the physical left. Keep its local top inset.
                      : AwardNotice(child: navigationShell),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sidebarContent(
    BuildContext context, {
    required AppUpdateSessionState? appUpdateSession,
  }) {
    final palette = ColorManager.palette(context);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        primary: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.sidebarBrandStart,
                      0,
                      0,
                      AppSpacing.sidebarBrandBottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const DotLogo(),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                'Romath',
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.desktopBrand.copyWith(
                                  color: palette.foreground,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  for (final primary in AppPrimaryDestination.values)
                    _desktopDestination(context, primary),
                ],
              ),
              Column(
                children: [
                  if (_shouldShowSidebarUpdate(appUpdateSession))
                    Padding(
                      padding: const EdgeInsets.only(
                        top: AppSpacing.sidebarRowGap,
                      ),
                      child: _DesktopUpdateReminder(
                        readyToRestart:
                            appUpdateSession!.stage ==
                                AppUpdateStage.readyToRestart ||
                            appUpdateSession.stage == AppUpdateStage.installing,
                        onTap: () =>
                            _showDesktopUpdate(context, appUpdateSession.info),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _desktopDestination(
    BuildContext context,
    AppPrimaryDestination primary,
  ) {
    final palette = ColorManager.palette(context);
    final selected = primary.index == navigationShell.currentIndex;
    final label = _label(context, primary);
    final color = selected ? palette.onSelectedFill : palette.mutedForeground;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sidebarRowGap),
      child: Semantics(
        key: ValueKey('primary-navigation-${primary.name}'),
        label: label,
        selected: selected,
        button: true,
        child: Material(
          color: selected ? palette.selectedFill : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.cta),
          child: InkWell(
            onTap: () => context.goPrimary(navigationShell, primary),
            borderRadius: BorderRadius.circular(AppRadii.cta),
            hoverColor: selected ? palette.selectedFill : palette.surfaceHover,
            child: ExcludeSemantics(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: AppLayout.touchExtent(
                    AppSpacing.sidebarRowHeight,
                    platform: Theme.of(context).platform,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Icon(_icon(primary), size: 18, color: color),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          label,
                          style:
                              (selected
                                      ? AppTypography.selectedNavigationLabel
                                      : AppTypography.navigationLabel)
                                  .copyWith(color: color),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  bool _shouldShowSidebarUpdate(AppUpdateSessionState? session) {
    if (session == null) return false;
    if (!session.supportsInAppUpdate) return true;
    // Stay silent while downloading/extracting in the background.
    return session.stage != AppUpdateStage.downloading &&
        session.stage != AppUpdateStage.extracting;
  }

  void _showDesktopUpdate(BuildContext context, AppUpdateInfo updateInfo) {
    context.pushAppUpdateDialog(updateInfo);
  }

  IconData _icon(AppPrimaryDestination primary) {
    if (AppStyle.current.material) {
      return switch (primary) {
        AppPrimaryDestination.connect => LucideIcons.house,
        AppPrimaryDestination.servers => LucideIcons.server,
        AppPrimaryDestination.settings => LucideIcons.settings,
      };
    }
    return switch (primary) {
      AppPrimaryDestination.connect => DotIcons.home,
      AppPrimaryDestination.servers => DotIcons.servers,
      AppPrimaryDestination.settings => DotIcons.settings,
    };
  }

  String _label(BuildContext context, AppPrimaryDestination primary) {
    final localizations = AppLocalizations.of(context)!;
    return switch (primary) {
      AppPrimaryDestination.connect => localizations.navigationHome,
      AppPrimaryDestination.servers => localizations.prototypeServers,
      AppPrimaryDestination.settings => localizations.prototypeSettings,
    };
  }
}

class _DesktopUpdateReminder extends StatelessWidget {
  const _DesktopUpdateReminder({
    required this.onTap,
    this.readyToRestart = false,
  });

  final VoidCallback onTap;
  final bool readyToRestart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final label = readyToRestart
        ? l10n.appUpdateRestartToUpdate
        : l10n.appUpdateAvailable;
    final palette = ColorManager.palette(context);
    return Tooltip(
      message: label,
      child: Material(
        color: palette.sidebarAccent,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: AppLayout.touchExtent(
                44,
                platform: Theme.of(context).platform,
              ),
            ),
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.controlHorizontal,
                ),
                child: Row(
                  children: [
                    _UpdateBadge(
                      child: Icon(
                        readyToRestart
                            ? LucideIcons.refreshCw
                            : LucideIcons.download,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.actionGap),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.desktopUpdateLabel.copyWith(
                          color: palette.sidebarAccentForeground,
                        ),
                      ),
                    ),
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

class _UpdateBadge extends StatelessWidget {
  const _UpdateBadge({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Badge(
      smallSize: 8,
      backgroundColor: Theme.of(context).colorScheme.primary,
      child: child,
    );
  }
}
