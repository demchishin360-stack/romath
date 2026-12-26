import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:onexray/service/shared/event_bus/state.dart';
import 'package:onexray/service/shared/ping/batch.dart';
import 'package:onexray/service/shared/failure.dart';
import 'package:onexray/core/db/database/constants.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/servers/controller.dart';
import 'package:onexray/pages/servers/menus.dart';
import 'package:onexray/pages/servers/server_blocks.dart';
import 'package:onexray/pages/servers/sort.dart';
import 'package:onexray/pages/servers/tool_button.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/pages/shared/widgets/button_progress.dart';
import 'package:onexray/pages/shared/widgets/app_favorite.dart';
import 'package:onexray/pages/shared/widgets/app_activity.dart';
import 'package:onexray/pages/shared/widgets/page_empty_state.dart';
import 'package:onexray/pages/shared/widgets/page_help.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/servers/catalog.dart';
import 'package:onexray/pages/servers/details.dart';
import 'package:onexray/pages/servers/sources.dart';
import 'package:onexray/pages/shared/widgets/page_app_bar.dart';
import 'package:onexray/pages/shared/widgets/responsive_content.dart';
import 'package:onexray/pages/shared/widgets/setting_row.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:onexray/pages/main/navigation.dart';

enum ServerBrowserTab { nodes, configurations, subscriptions }

class ServerBrowser extends StatefulWidget {
  const ServerBrowser({
    super.key,
    required this.controller,
    required this.scroll,
    this.initialTab = ServerBrowserTab.nodes,
  });
  final ServersController controller;
  final ScrollController scroll;
  final ServerBrowserTab initialTab;
  @override
  State<ServerBrowser> createState() => _ServerBrowserState();
}

class _ServerBrowserState extends State<ServerBrowser> {
  ServersController get controller => widget.controller;
  late ServerBrowserTab tab = widget.initialTab;
  int sourceId = -1;
  bool favoritesOnly = false;
  bool completeFavoritesOnly = false;
  final _collapsed = <String>{};
  int get filterSourceId =>
      sourceId > 0 && !controller.sources.any((source) => source.id == sourceId)
      ? -1
      : sourceId;

  @override
  Widget build(BuildContext context) {
    if (controller.state.catalogIsEmpty) {
      return PageEmptyState(
        onAddServers: () => controller.addServers(context),
        scrollController: widget.scroll,
      );
    }
    final l = AppLocalizations.of(context)!;
    final mobile =
        MediaQuery.sizeOf(context).width <= AppLayout.mobileBreakpoint;
    final gutter = mobile ? AppSpacing.mobilePage : AppSpacing.page;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 0),
          child: ShadTabs<ServerBrowserTab>(
            key: const ValueKey('server-resource-tabs'),
            value: tab,
            scrollable: true,
            tabBarAlignment: Directionality.of(context) == TextDirection.rtl
                ? Alignment.centerRight
                : Alignment.centerLeft,
            onChanged: (value) => setState(() => tab = value),
            tabs: [
              ShadTab(
                value: ServerBrowserTab.nodes,
                content: const SizedBox.shrink(),
                height: 48,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    Text(l.serverNodesTab),
                    Text(
                      '${controller.servers.where((row) => !controller.providerRow(row)).length}',
                      style: AppTypography.supporting,
                    ),
                  ],
                ),
              ),
              ShadTab(
                value: ServerBrowserTab.configurations,
                content: const SizedBox.shrink(),
                height: 48,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    Text(l.serverCompleteConfigurationsTab),
                    Text(
                      '${controller.servers.where(controller.providerRow).length + controller.rawConfigurations.length}',
                      style: AppTypography.supporting,
                    ),
                  ],
                ),
              ),
              ShadTab(
                value: ServerBrowserTab.subscriptions,
                content: const SizedBox.shrink(),
                height: 48,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    Text(l.prototypeSubscriptions),
                    Text(
                      '${controller.sources.length}',
                      style: AppTypography.supporting,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: tab == ServerBrowserTab.subscriptions
              ? SingleChildScrollView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 28),
                  child: _subscriptions(context),
                )
              : _resources(
                  context,
                  complete: tab == ServerBrowserTab.configurations,
                ),
        ),
      ],
    );
  }

  Widget _search(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return TextField(
      key: const ValueKey('server-search'),
      controller: controller.search,
      onChanged: controller.searchChanged,
      style: AppTypography.input,
      decoration: InputDecoration(
        hintText: l.prototypeSearchSubscriptionsServers,
        prefixIcon: const Icon(LucideIcons.search, size: 18),
        suffixIcon: controller.search.text.isEmpty
            ? null
            : IconButton(
                key: const ValueKey('server-search-clear'),
                tooltip: l.prototypeClear,
                onPressed: controller.search.clear,
                icon: const Icon(LucideIcons.x, size: 18),
              ),
      ),
    );
  }

  bool _matchesSource(CoreConfigData row) =>
      filterSourceId == -1 || row.subId == filterSourceId;
  bool _matchesRaw(CoreConfigData row) {
    final query = controller.query.trim().toLowerCase();
    return (filterSourceId == -1 || filterSourceId == 0) &&
        (query.isEmpty ||
            row.name.toLowerCase().contains(query) ||
            AppLocalizations.of(context)!.xrayRawPageTitle
                .toLowerCase()
                .contains(query));
  }

  Widget? _updateVisibleSources(BuildContext context, int validSource) {
    if (validSource == 0 || controller.sources.isEmpty) return null;
    final l = AppLocalizations.of(context)!;
    if (validSource > 0) {
      final selectedSource = controller.sources
          .where((source) => source.id == validSource)
          .firstOrNull;
      if (selectedSource == null) return null;
      final disabled = controller.sourceBusy(selectedSource.id);
      final updating = controller.sourceUpdating(selectedSource.id);
      return ServerToolButton(
        buttonKey: const ValueKey('server-update-source'),
        compact: _compactTools(context),
        onPressed: disabled
            ? null
            : () => controller.sourceAction(
                context,
                selectedSource,
                SourceAction.update,
              ),
        icon: updating
            ? const ButtonProgressIndicator()
            : const Icon(LucideIcons.refreshCw, size: 17),
        label: l.prototypeCheckForUpdates,
      );
    }
    final disabled =
        controller.refreshingAllSources ||
        controller.sources.any((source) => controller.sourceBusy(source.id));
    final updating = controller.updatingAnySource;
    return ServerToolButton(
      buttonKey: const ValueKey('server-update-source'),
      compact: _compactTools(context),
      onPressed: disabled ? null : () => controller.refreshAllSources(context),
      icon: updating
          ? const ButtonProgressIndicator()
          : const Icon(LucideIcons.refreshCw, size: 17),
      label: l.prototypeUpdateAll,
    );
  }

  static bool _compactTools(BuildContext context) =>
      MediaQuery.sizeOf(context).width <= AppLayout.mobileBreakpoint;

  Widget _testVisibleNodes(BuildContext context, List<CoreConfigData> rows) {
    final l = AppLocalizations.of(context)!;
    const groupId = ServersController.mainListTestGroupId;
    final testing = controller.testingGroup(groupId);
    final cancelling = controller.cancellingGroup(groupId);
    final testable = rows.where(controller.canTest).toList();
    return ServerToolButton(
      buttonKey: const ValueKey('server-test-visible'),
      compact: _compactTools(context),
      onPressed: testing
          ? cancelling
                ? null
                : () => controller.cancelTest(groupId)
          : controller.busy ||
                testable.isEmpty ||
                testable.any(controller.serverBusy)
          ? null
          : () => controller.test(context, testable, groupId: groupId),
      icon: testing
          ? const ButtonProgressIndicator()
          : const Icon(LucideIcons.gauge, size: 17),
      label: testing
          ? cancelling
                ? l.prototypePleaseWait
                : l.prototypeCancel
          : l.prototypeTestServers,
    );
  }

  Widget _resources(BuildContext context, {required bool complete}) {
    final l = AppLocalizations.of(context)!;
    final mobile =
        MediaQuery.sizeOf(context).width <= AppLayout.mobileBreakpoint;
    final gutter = mobile ? AppSpacing.mobilePage : AppSpacing.page;
    final gap = mobile ? 12.0 : 16.0;
    final favoriteFilter = complete ? completeFavoritesOnly : favoritesOnly;
    final ordinary = controller.servers
        .where((row) => controller.providerRow(row) == complete)
        .where(_matchesSource)
        .where((row) => controller.matches(l, row))
        .where((row) => !favoriteFilter || row.favorite)
        .toList();
    final raw = complete && !favoriteFilter
        ? controller.rawConfigurations.where(_matchesRaw).toList()
        : <CoreConfigData>[];
    final count = ordinary.length + raw.length;
    final validSource = filterSourceId;
    final filtered =
        controller.query.trim().isNotEmpty ||
        validSource != -1 ||
        favoriteFilter;
    final showManualTools =
        !complete &&
        controller.query.trim().isEmpty &&
        !favoritesOnly &&
        validSource <= 0;
    final palette = ColorManager.palette(context);
    return CustomScrollView(
      controller: widget.scroll,
      key: PageStorageKey(('server-resources', complete)),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, 18, gutter, 10),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _search(context),
                SizedBox(height: gap),
                Wrap(
                  // All tools share one row on a 390 px phone.
                  spacing: mobile ? 4 : 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 140),
                      child: ShadSelect<int>(
                        key: ValueKey(('server-source-filter', validSource)),
                        initialValue: validSource,
                        selectedOptionBuilder: (_, value) => Text(
                          value == -1
                              ? l.serverAllSources
                              : value == 0
                              ? l.prototypeManualAdditions
                              : controller.sources
                                    .firstWhere((source) => source.id == value)
                                    .name,
                        ),
                        options: [
                          ShadOption(
                            value: -1,
                            child: Text(l.serverAllSources),
                          ),
                          ShadOption(
                            value: 0,
                            child: Text(l.prototypeManualAdditions),
                          ),
                          for (final source in controller.sources)
                            ShadOption(
                              value: source.id,
                              child: Text(source.name),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => sourceId = value);
                        },
                      ),
                    ),
                    if (!complete) ...[
                      ServerSortButton(controller: controller),
                      if (showManualTools && !mobile)
                        ManualServerOrderButton(controller: controller),
                      ?_updateVisibleSources(context, validSource),
                      _testVisibleNodes(context, ordinary),
                    ] else ...[
                      ?_updateVisibleSources(context, validSource),
                      FilledButton.icon(
                        onPressed: () => controller.addServers(context),
                        icon: const Icon(LucideIcons.plus, size: 17),
                        label: Text(l.prototypeAddServer),
                      ),
                      PageHelpButton(
                        title: l.serverCompleteConfigurationsTab,
                        messages: [l.completeConfigurationDefinition],
                      ),
                    ],
                    AppFavoriteButton(
                      key: const ValueKey('server-favorites-filter'),
                      tooltip: l.prototypeFavorites,
                      selected: favoriteFilter,
                      onPressed: () => setState(() {
                        if (complete) {
                          completeFavoritesOnly = !completeFavoritesOnly;
                        } else {
                          favoritesOnly = !favoritesOnly;
                        }
                      }),
                    ),
                    if (!complete)
                      const AppActivityIndicator(
                        key: ValueKey('server-probe-activity'),
                        downloading: false,
                      ),
                  ],
                ),
                if (showManualTools) ...[
                  SizedBox(height: gap),
                  SettingRow(
                    title: l.manualGroupsTitle,
                    subtitle: l.manualGroupCount(
                      controller.catalog.manualGroups.length,
                    ),
                    leading: const Icon(LucideIcons.folder, size: 19),
                    trailing: mobile
                        ? ManualServerOrderButton(
                            controller: controller,
                            compact: true,
                          )
                        : null,
                    onTap: () => context.pushScoped(
                      AppPageDestination.serverManualGroups,
                      extra: controller,
                    ),
                  ),
                ],
                // The tab already shows the unfiltered count.
                if (complete || filtered) ...[
                  SizedBox(height: gap),
                  Text(
                    complete
                        ? l.providerConfigurationCount(count)
                        : l.prototypeServerCount(count),
                    style: AppTypography.supporting.copyWith(
                      color: palette.mutedForeground,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (count == 0)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            sliver: SliverToBoxAdapter(
              child: SettingSection(
                title: '',
                padding: EdgeInsets.zero,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Text(
                          filtered
                              ? l.serverNoMatchingResources
                              : complete
                              ? l.serverNoCompleteConfigurations
                              : l.prototypeNoServersYet,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        if (filtered)
                          TextButton(
                            key: const ValueKey('server-search-reset'),
                            onPressed: () {
                              controller.search.clear();
                              setState(() {
                                sourceId = -1;
                                favoritesOnly = false;
                                completeFavoritesOnly = false;
                              });
                            },
                            child: Text(l.prototypeClear),
                          )
                        else
                          TextButton(
                            onPressed: () => controller.addServers(context),
                            child: Text(l.prototypeAddServer),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (!complete && count > 0)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            sliver: _blocks(l, ordinary),
          ),
        if (complete && count > 0)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            sliver: DecoratedSliver(
              decoration: BoxDecoration(
                color: palette.card,
                border: Border.all(color: palette.cardBorder),
                borderRadius: BorderRadius.circular(AppRadii.card),
              ),
              sliver: SliverList.builder(
                itemCount: count + 2,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      child: Text(
                        l.serverCompleteConfigurationsTab,
                        style: AppTypography.sectionTitle,
                      ),
                    );
                  }
                  if (index == count + 1) return const SizedBox(height: 18);
                  final resourceIndex = index - 1;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: resourceIndex < ordinary.length
                        ? ServerNodeRow(
                            key: ValueKey((
                              'server',
                              ordinary[resourceIndex].id,
                            )),
                            controller: controller,
                            row: ordinary[resourceIndex],
                            showDivider: false,
                          )
                        : ServerRawRow(
                            key: ValueKey((
                              'raw',
                              raw[resourceIndex - ordinary.length].id,
                            )),
                            controller: controller,
                            row: raw[resourceIndex - ordinary.length],
                          ),
                  );
                },
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 28)),
      ],
    );
  }

  Widget _blocks(AppLocalizations l, List<CoreConfigData> rows) {
    // A search must never hide its own results in a collapsed block.
    final searching = controller.query.trim().isNotEmpty;
    final items = <(ServerBlock, int)>[
      for (final block in ServerBlock.split(l, controller, rows)) ...[
        (block, -1),
        if (searching || !_collapsed.contains(block.id))
          for (var index = 0; index < block.rows.length; index++)
            (block, index),
      ],
    ];
    return SliverList.builder(
      itemCount: items.length,
      itemBuilder: (context, position) {
        final (block, index) = items[position];
        final last =
            position == items.length - 1 || items[position + 1].$2 == -1;
        if (index == -1) {
          return ServerBlockSegment(
            first: true,
            last: last,
            child: ServerBlockHeader(
              controller: controller,
              block: block,
              expanded: !last,
              onToggle: searching
                  ? null
                  : () => setState(() {
                      if (!_collapsed.remove(block.id)) {
                        _collapsed.add(block.id);
                      }
                    }),
            ),
          );
        }
        final row = block.rows[index];
        return ServerBlockSegment(
          first: false,
          last: last,
          child: ServerNodeRow(
            key: ValueKey(('server', row.id)),
            controller: controller,
            row: row,
            detail: '',
          ),
        );
      },
    );
  }

  Widget _subscriptions(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final disabled =
        controller.refreshingAllSources ||
        controller.sources.any((source) => controller.sourceBusy(source.id));
    final updating = controller.updatingAnySource;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _search(context),
          if (controller.sources.isNotEmpty) ...[
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                key: const ValueKey('subscriptions-update-all'),
                onPressed: disabled
                    ? null
                    : () => controller.refreshAllSources(context),
                icon: updating
                    ? const ButtonProgressIndicator()
                    : const Icon(LucideIcons.refreshCw, size: 17),
                label: Text(l.prototypeUpdateAll),
              ),
            ),
          ],
          const SizedBox(height: 18),
          ServerSourcesView(controller: controller),
        ],
      ),
    );
  }
}

class ServerManualGroupsPage extends StatelessWidget {
  const ServerManualGroupsPage({super.key, required this.controller});
  final ServersController controller;
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ServersController, ServersPageState>(
    bloc: controller,
    builder: (context, state) {
      final l = AppLocalizations.of(context)!;
      final groups = controller
          .groups(l, filter: false)
          .where((group) => group.manual)
          .toList();
      return Scaffold(
        appBar: PageAppBar(title: Text(l.manualGroupsTitle)),
        body: SafeArea(
          child: ResponsiveContent(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                MediaQuery.sizeOf(context).width <= AppLayout.mobileBreakpoint
                    ? 16
                    : 28,
                16,
                MediaQuery.sizeOf(context).width <= AppLayout.mobileBreakpoint
                    ? 16
                    : 28,
                28,
              ),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => controller.createManualGroup(context),
                      icon: const Icon(LucideIcons.folderPlus, size: 17),
                      label: Text(l.manualGroupNew),
                    ),
                    ManualGroupOrderButton(
                      controller: controller,
                      showLabel: true,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SettingSection(
                  title: l.manualGroupsTitle,
                  padding: EdgeInsets.zero,
                  dividerIndent: 0,
                  children: [
                    if (groups.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(l.manualGroupEmpty),
                      ),
                    for (final group in groups)
                      SettingRow(
                        title: group.name,
                        subtitle: l.prototypeServerCount(group.rows.length),
                        leading: const Icon(LucideIcons.folder, size: 19),
                        trailing: group.manualGroupId == null
                            ? null
                            : IconButton(
                                tooltip:
                                    '${l.prototypeMoreActions}: ${group.name}',
                                onPressed: controller.manualGroupBusy(group)
                                    ? null
                                    : () => controller.openManualGroupMenu(
                                        context,
                                        group,
                                      ),
                                icon: const Icon(
                                  LucideIcons.ellipsis,
                                  size: 18,
                                ),
                              ),
                        onTap: () => controller.browse(context, group),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class ServerRawRow extends StatelessWidget {
  const ServerRawRow({super.key, required this.controller, required this.row});
  final ServersController controller;
  final CoreConfigData row;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final selected =
        controller.configuration.connection.expert &&
        controller.configuration.connection.rawId == row.id;
    final running =
        controller.connectionView.phase == ConnectionPhase.connected &&
        controller.connectionView.runtime?.configuration.connection.expert ==
            true &&
        controller.connectionView.runtime?.configuration.connection.rawId ==
            row.id;
    final palette = ColorManager.palette(context);
    return Material(
      color: selected
          ? palette.selectedFill
          : running
          ? palette.runningFill
          : palette.card,
      borderRadius: BorderRadius.circular(AppRadii.control),
      clipBehavior: Clip.antiAlias,
      child: SelectedRowTheme(
        selected: selected,
        builder: (rowContext) => SettingRow(
          title: row.name,
          subtitle: l.xrayRawPageTitle,
          leading: const Icon(LucideIcons.fileJson, size: 19),
          titleTrailing: selected || running
              ? Icon(
                  running ? LucideIcons.activity : LucideIcons.circleCheck,
                  size: 16,
                  color: ColorManager.palette(rowContext).primary,
                )
              : null,
          onTap: () => context.pushScoped(
            AppPageDestination.serverResource,
            extra: ServerResourceParams(
              controller: controller,
              resourceId: row.id,
              raw: true,
            ),
          ),
        ),
      ),
    );
  }
}

class ServerGroupView extends StatelessWidget {
  final ServersController controller;
  final ServerGroup group;
  final bool groupPage;
  const ServerGroupView({
    super.key,
    required this.controller,
    required this.group,
    this.groupPage = false,
  });

  @override
  Widget build(BuildContext context) {
    final mobile =
        MediaQuery.sizeOf(context).width <= AppLayout.mobileBreakpoint;
    final card = _card(context, mobile);
    return Padding(
      padding: mobile
          ? const EdgeInsets.fromLTRB(16, 16, 16, 28)
          : const EdgeInsets.fromLTRB(
              AppSpacing.page,
              16,
              AppSpacing.page,
              AppSpacing.desktopPageBottom,
            ),
      child: card,
    );
  }

  Widget _card(BuildContext context, bool mobile) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    const headerCount = 1;
    return Material(
      color: palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(1),
        child: ListView.builder(
          key: PageStorageKey('servers:${group.id}'),
          primary: true,
          padding: EdgeInsets.zero,
          itemCount:
              headerCount +
              (group.visibleRows.isEmpty ? 1 : group.visibleRows.length),
          itemBuilder: (context, index) {
            if (index == 0) {
              return Container(
                constraints: const BoxConstraints(minHeight: 0),
                padding: const EdgeInsets.symmetric(
                  horizontal: 17,
                  vertical: 15,
                ),
                child: mobile
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _heading(context, mobile),
                          const SizedBox(height: 12),
                          _actions(context, mobile),
                        ],
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) => Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: constraints.maxWidth,
                              ),
                              child: _heading(context, mobile),
                            ),
                            _actions(context, mobile),
                          ],
                        ),
                      ),
              );
            }
            if (group.visibleRows.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 28,
                ),
                child: group.rows.isEmpty
                    ? Column(
                        children: [
                          Text(
                            l.manualGroupEmpty,
                            textAlign: TextAlign.center,
                            style: AppTypography.rowValue,
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: () => controller.addServers(context),
                            icon: const Icon(LucideIcons.plus, size: 16),
                            label: Text(l.prototypeAddServer),
                          ),
                        ],
                      )
                    : Text(
                        l.prototypeNoServersYet,
                        textAlign: TextAlign.center,
                        style: AppTypography.rowValue.copyWith(
                          color: palette.mutedForeground,
                        ),
                      ),
              );
            }
            final rowIndex = index - headerCount;
            final row = group.visibleRows[rowIndex];
            return Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                0,
                18,
                rowIndex == group.visibleRows.length - 1 ? 18 : 0,
              ),
              child: ServerNodeRow(
                key: ValueKey(row.id),
                controller: controller,
                row: row,
                detail: controller.sourceName(l, row),
                showDivider: false,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _heading(BuildContext context, bool mobile) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final label = Padding(
      padding: EdgeInsets.only(top: mobile ? 4 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            controller.summary(l, group),
            style: AppTypography.serverGroupSummary.copyWith(
              color: palette.mutedForeground,
            ),
          ),
        ],
      ),
    );
    return Row(
      mainAxisSize: mobile ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Icon(LucideIcons.folder, size: 20, color: palette.mutedForeground),
        const SizedBox(width: 13),
        if (mobile) Expanded(child: label) else Flexible(child: label),
      ],
    );
  }

  Widget _actions(BuildContext context, bool mobile) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final testing = controller.testingGroup(group.id);
    final cancelling = controller.cancellingGroup(group.id);
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton(
          onPressed: testing
              ? cancelling
                    ? null
                    : () => controller.cancelTest(group.id)
              : group.rows.isEmpty || group.rows.any(controller.serverBusy)
              ? null
              : () => controller.test(context, group.rows, groupId: group.id),
          style: OutlinedButton.styleFrom(
            minimumSize: Size(
              0,
              AppLayout.touchExtent(
                mobile
                    ? AppLayout.mobileButtonMinHeight
                    : AppLayout.buttonMinHeight,
                platform: Theme.of(context).platform,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 15),
            foregroundColor: palette.foreground,
            backgroundColor: palette.card,
            side: BorderSide(color: palette.borderStrong),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            textStyle: AppTypography.serverGroupAction,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.standard,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppActivityBuilder(
                builder: (context, activity) => activity.pinging
                    ? const ButtonProgressIndicator()
                    : const Icon(LucideIcons.refreshCw, size: 16),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  testing
                      ? cancelling
                            ? l.prototypePleaseWait
                            : l.prototypeCancel
                      : l.prototypeTestServers,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
        if (group.manual && group.rows.length > 1)
          Tooltip(
            message: controller.query.trim().isNotEmpty
                ? l.manualOrderClearSearch
                : l.manualServerOrder,
            child: OutlinedButton.icon(
              onPressed:
                  controller.query.trim().isNotEmpty ||
                      controller.manualGroupBusy(group)
                  ? null
                  : () => controller.openServerOrder(context, group),
              icon: const Icon(LucideIcons.listOrdered, size: 16),
              label: Text(l.manualServerOrder),
            ),
          ),
        if (group.manualGroupId != null)
          IconButton(
            tooltip: '${l.prototypeMoreActions}: ${group.name}',
            onPressed: controller.manualGroupBusy(group)
                ? null
                : () => controller.openManualGroupMenu(
                    context,
                    group,
                    closeAfterDeletion: groupPage,
                  ),
            icon: const Icon(LucideIcons.ellipsis, size: 18),
          ),
      ],
    );
  }
}

class ServerNodeRow extends StatelessWidget {
  final ServersController controller;
  final CoreConfigData row;
  final String? detail;
  final bool showDivider;
  const ServerNodeRow({
    super.key,
    required this.controller,
    required this.row,
    this.detail,
    this.showDivider = false,
  });

  @override
  Widget build(
    BuildContext context,
  ) => BlocSelector<AppEventBus, AppEventBusState, PingBatchResult?>(
    bloc: AppEventBus.instance,
    selector: (state) => state.pingFailures[row.id],
    builder: (context, failure) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _row(
          context,
          running: controller.runningEntries.contains(row.id),
          chosen: controller.chosen(row),
          protocol: controller.protocol(row),
        ),
        if (failure != null && row.type == 'outbound')
          ExpansionTile(
            key: PageStorageKey(('server-ping-failure', row.id, failure)),
            shape: const Border(),
            collapsedShape: const Border(),
            tilePadding: const EdgeInsets.symmetric(horizontal: 16),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            iconColor: ColorManager.palette(context).destructive,
            collapsedIconColor: ColorManager.palette(context).destructive,
            title: Text(
              '${AppLocalizations.of(context)!.prototypeSpeedTest} · ${AppLocalizations.of(context)!.resultFailed}',
              style: AppTypography.settingsDetailNote.copyWith(
                color: ColorManager.palette(context).destructive,
              ),
            ),
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SelectableText(
                  appFailureMessage(
                    AppLocalizations.of(context)!,
                    failure.error,
                    operation: AppLocalizations.of(context)!.prototypeSpeedTest,
                  ),
                  key: PageStorageKey('server-ping-diagnostic-${row.id}'),
                  style: AppTypography.settingsDetailNote.copyWith(
                    color: ColorManager.palette(context).destructive,
                  ),
                ),
              ),
            ],
          ),
      ],
    ),
  );

  Widget _row(
    BuildContext context, {
    required bool running,
    required bool chosen,
    required String protocol,
  }) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final provider = controller.providerRow(row);
    final metadata = [
      if (protocol.isNotEmpty) protocol,
      detail ?? controller.sourceName(l, row),
    ].where((value) => value.isNotEmpty).join(' · ');
    return Column(
      children: [
        Material(
          color: chosen
              ? palette.selectedFill
              : running
              ? palette.runningFill
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.control),
          clipBehavior: Clip.antiAlias,
          child: SelectedRowTheme(
            selected: chosen,
            builder: (rowContext) {
              final p = ColorManager.palette(rowContext);
              final latency = Text(
                PingDelayConstants.isSuccessful(row.delay)
                    ? l.homeLatency(row.delay)
                    : controller.health(l, row),
                textAlign: TextAlign.end,
                style: AppTypography.metadata.copyWith(
                  fontWeight: chosen ? FontWeight.w600 : null,
                  color: ColorManager.nodeLatency(rowContext, row.delay),
                ),
              );
              return Semantics(
                selected: chosen,
                child: InkWell(
                  onTap: controller.selecting != null
                      ? null
                      : () => controller.openRow(context, row),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 0, 8),
                    child: LayoutBuilder(
                      builder: (_, constraints) {
                        final compact = constraints.maxWidth < 288;
                        return Row(
                          children: [
                            if (provider || running || chosen) ...[
                              Icon(
                                running
                                    ? LucideIcons.activity
                                    : chosen
                                    ? LucideIcons.circleCheck
                                    : LucideIcons.fileJson,
                                size: 18,
                                color: running || chosen
                                    ? p.primaryText
                                    : p.mutedForeground,
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 4,
                                children: [
                                  Text(
                                    controller.serverName(row),
                                    style: AppTypography.serverNodeTitle
                                        .copyWith(
                                          fontWeight: chosen
                                              ? FontWeight.w600
                                              : null,
                                          color: p.foreground,
                                        ),
                                  ),
                                  if (metadata.isNotEmpty)
                                    Text(
                                      metadata,
                                      style: AppTypography.metadata.copyWith(
                                        color: p.mutedForeground,
                                      ),
                                    ),
                                  if (compact && !provider) latency,
                                ],
                              ),
                            ),
                            if (!compact && !provider)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: 8,
                                ),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 88,
                                  ),
                                  child: latency,
                                ),
                              ),
                            AppFavoriteButton(
                              tooltip: row.favorite
                                  ? l.prototypeRemoveFavorite
                                  : l.prototypeAddFavorite,
                              onPressed: controller.serverBusy(row)
                                  ? null
                                  : () =>
                                        controller.toggleFavorite(context, row),
                              selected: row.favorite,
                              busy: controller.favoritingIds.contains(row.id),
                              size: 17,
                            ),
                            ServerMenu(
                              controller: controller,
                              row: row,
                              hostContext: context,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (showDivider) Divider(height: 1, color: palette.border),
      ],
    );
  }
}

class ServerMenu extends StatelessWidget {
  final ServersController controller;
  final CoreConfigData row;

  /// Opens the menu outside a selected row's inverted theme.
  final BuildContext? hostContext;
  const ServerMenu({
    super.key,
    required this.controller,
    required this.row,
    this.hostContext,
  });

  static Future<void> open(
    BuildContext context,
    ServersController controller,
    CoreConfigData row,
  ) async {
    final l = AppLocalizations.of(context)!;
    final action = await showServerActionsMenu(
      context,
      name: controller.serverName(row),
      source: controller.sourceName(l, row),
      provider: controller.providerRow(row),
      canMove: ServerCatalog.isManual(row),
    );
    if (context.mounted && action != null) {
      await controller.serverAction(context, row, action);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return IconButton(
      tooltip: '${l.prototypeMoreActions}: ${controller.serverName(row)}',
      onPressed: controller.serverBusy(row)
          ? null
          : () => open(hostContext ?? context, controller, row),
      style: IconButton.styleFrom(
        foregroundColor: ColorManager.palette(context).mutedStrong,
        iconSize: 18,
        padding: EdgeInsets.zero,
        minimumSize: Size.square(
          AppLayout.touchExtent(36, platform: Theme.of(context).platform),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const RoundedRectangleBorder(),
      ),
      icon: const Icon(LucideIcons.ellipsis),
    );
  }
}
