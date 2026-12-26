import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:onexray/service/shared/failure.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:onexray/pages/shared/widgets/app_activity.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/main/navigation.dart';
import 'package:onexray/pages/servers/controller.dart';
import 'package:onexray/pages/servers/simple_view.dart';
import 'package:onexray/pages/servers/view.dart';
import 'package:onexray/pages/servers/sort.dart';
import 'package:onexray/pages/shared/widgets/page_app_bar.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/pages/shared/widgets/responsive_content.dart';

class ServersPage extends StatefulWidget {
  const ServersPage({super.key, this.controller});

  /// An injected controller remains owned by the caller.
  final ServersController? controller;
  @override
  State<ServersPage> createState() => _ServersPageState();
}

enum _ServersMenu {
  search,
  favorites,
  update,
  subscriptions,
  groups,
  configurations,
}

class _ServersPageState extends State<ServersPage> {
  late final controller = widget.controller ?? ServersController();
  final scroll = ScrollController();
  bool _searching = false;
  bool _favoritesOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) controller.initialize();
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    if (widget.controller == null) unawaited(controller.close());
    super.dispose();
  }

  void _reset() {
    controller.search.clear();
    setState(() {
      _searching = false;
      _favoritesOnly = false;
    });
  }

  void _browse(ServerBrowserTab tab) => unawaited(
    context.pushScoped(
      AppPageDestination.serverBrowser,
      extra: ServerBrowserParams(controller, tab),
    ),
  );

  void _menu(_ServersMenu item) {
    switch (item) {
      case _ServersMenu.search:
        setState(() => _searching = true);
      case _ServersMenu.favorites:
        setState(() => _favoritesOnly = !_favoritesOnly);
      case _ServersMenu.update:
        unawaited(controller.refreshAllSources(context));
      case _ServersMenu.subscriptions:
        _browse(ServerBrowserTab.subscriptions);
      case _ServersMenu.groups:
        unawaited(
          context.pushScoped(
            AppPageDestination.serverManualGroups,
            extra: controller,
          ),
        );
      case _ServersMenu.configurations:
        _browse(ServerBrowserTab.configurations);
    }
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: controller,
    child: BlocBuilder<ServersController, ServersPageState>(
      builder: (context, state) {
        final l = AppLocalizations.of(context)!;
        PopupMenuItem<_ServersMenu> item(
          _ServersMenu value,
          IconData icon,
          String title, {
          bool enabled = true,
        }) => PopupMenuItem(
          key: ValueKey('servers-menu-${value.name}'),
          value: value,
          enabled: enabled,
          child: Row(
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 12),
              Flexible(child: Text(title)),
            ],
          ),
        );
        return Scaffold(
          appBar: PageAppBar(
            title: Text(l.prototypeServers),
            actions: [
              const AppActivityIndicator(),
              IconButton(
                key: const ValueKey('servers-add'),
                tooltip: l.keyAddTitle,
                onPressed: () => controller.addServers(context),
                icon: const Icon(LucideIcons.plus, size: 20),
              ),
              PopupMenuButton<_ServersMenu>(
                key: const ValueKey('servers-menu'),
                tooltip: l.prototypeMoreActions,
                icon: const Icon(LucideIcons.ellipsisVertical, size: 20),
                onSelected: _menu,
                itemBuilder: (_) => [
                  if (state.servers.isNotEmpty) ...[
                    if (state.servers.length <= SimpleServers.searchThreshold)
                      item(
                        _ServersMenu.search,
                        LucideIcons.search,
                        l.serverSearchShow,
                      ),
                    item(
                      _ServersMenu.favorites,
                      LucideIcons.star,
                      l.serverOnlyFavorites,
                    ),
                    if (state.sources.isNotEmpty)
                      item(
                        _ServersMenu.update,
                        LucideIcons.refreshCw,
                        l.prototypeUpdateAll,
                        enabled: !controller.updatingAnySource,
                      ),
                    const PopupMenuDivider(),
                  ],
                  item(
                    _ServersMenu.subscriptions,
                    LucideIcons.ticket,
                    l.prototypeSubscriptions,
                  ),
                  item(
                    _ServersMenu.groups,
                    LucideIcons.folder,
                    l.manualGroupsTitle,
                  ),
                  item(
                    _ServersMenu.configurations,
                    LucideIcons.fileJson,
                    l.serverCompleteConfigurationsTab,
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: ServerLoadState(
              ready: controller.ready,
              failed: controller.failed,
              failure: state.failure,
              onRetry: controller.initialize,
              child: ResponsiveContent(
                desktopMaxWidth: AppLayout.standardMaxWidth,
                child: SimpleServers(
                  controller: controller,
                  scroll: scroll,
                  favoritesOnly: _favoritesOnly,
                  searching: _searching,
                  onReset: _reset,
                  onConfigurations: () =>
                      _browse(ServerBrowserTab.configurations),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

@immutable
class ServerBrowserParams {
  const ServerBrowserParams(this.controller, this.tab);

  /// Owned by the page that opened the browser.
  final ServersController controller;
  final ServerBrowserTab tab;
}

/// Every server tool in one place: sources, sorting and complete
/// configurations.
class ServerBrowserPage extends StatefulWidget {
  const ServerBrowserPage({super.key, required this.params});

  final ServerBrowserParams params;

  @override
  State<ServerBrowserPage> createState() => _ServerBrowserPageState();
}

class _ServerBrowserPageState extends State<ServerBrowserPage> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.params.controller;
    return BlocProvider.value(
      value: controller,
      child: BlocBuilder<ServersController, ServersPageState>(
        builder: (context, state) {
          final l = AppLocalizations.of(context)!;
          return Scaffold(
            appBar: PageAppBar(
              title: Text(l.prototypeServers),
              actions: [
                IconButton(
                  tooltip: l.manualGroupNew,
                  onPressed: () => controller.createManualGroup(context),
                  icon: const Icon(LucideIcons.folderPlus, size: 20),
                ),
                IconButton(
                  tooltip: l.keyAddTitle,
                  onPressed: () => controller.addServers(context),
                  icon: const Icon(LucideIcons.plus, size: 20),
                ),
              ],
            ),
            body: SafeArea(
              child: ResponsiveContent(
                desktopMaxWidth: AppLayout.standardMaxWidth,
                child: ServerBrowser(
                  controller: controller,
                  scroll: _scroll,
                  initialTab: widget.params.tab,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class ServerGroupPage extends StatelessWidget {
  final ServerGroupParams params;
  const ServerGroupPage({super.key, required this.params});

  @override
  Widget build(BuildContext context) {
    final controller = params.controller;
    return BlocProvider.value(
      value: controller,
      child: BlocBuilder<ServersController, ServersPageState>(
        builder: (context, _) {
          final l = AppLocalizations.of(context)!;
          final group = controller
              .groups(l, filter: false)
              .where((row) => row.manual && row.id == params.groupId)
              .firstOrNull;
          return Scaffold(
            appBar: PageAppBar(
              title: Text(
                group?.name ?? l.prototypeServers,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                if (controller.query.trim().isNotEmpty)
                  IconButton(
                    tooltip: l.prototypeClear,
                    onPressed: controller.search.clear,
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ServerSortButton(controller: controller),
                const AppActivityIndicator(pinging: false),
              ],
            ),
            body: SafeArea(
              child: ResponsiveContent(
                child: group == null
                    ? Center(child: Text(l.prototypeNoServersYet))
                    : ServerGroupView(
                        controller: controller,
                        group: group,
                        groupPage: true,
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class ServerLoadState extends StatelessWidget {
  final bool ready, failed;
  final Object? failure;
  final VoidCallback onRetry;
  final Widget child;
  const ServerLoadState({
    super.key,
    required this.ready,
    required this.failed,
    this.failure,
    required this.onRetry,
    required this.child,
  });
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    if (failed) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SelectableText(appFailureMessage(l, failure)),
              FilledButton(onPressed: onRetry, child: Text(l.prototypeRetry)),
            ],
          ),
        ),
      );
    }
    if (!ready) {
      return const Center(child: CircularProgressIndicator());
    }
    return child;
  }
}
