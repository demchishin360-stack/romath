import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/db/database/constants.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/servers/controller.dart';
import 'package:onexray/pages/servers/server_blocks.dart';
import 'package:onexray/pages/shared/widgets/button_progress.dart';
import 'package:onexray/pages/shared/widgets/page_empty_state.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// Everyday server list: automatic choice, one card per key and nothing about
/// protocols. The full browser stays one menu away.
class SimpleServers extends StatefulWidget {
  const SimpleServers({
    super.key,
    required this.controller,
    required this.scroll,
    required this.favoritesOnly,
    required this.searching,
    required this.onReset,
    required this.onConfigurations,
  });

  /// Longer lists always show the search field.
  static const searchThreshold = 10;

  final ServersController controller;
  final ScrollController scroll;
  final bool favoritesOnly;

  /// The search field was opened from the menu.
  final bool searching;

  /// Clears the search and the favorites filter.
  final VoidCallback onReset;
  final VoidCallback onConfigurations;

  @override
  State<SimpleServers> createState() => _SimpleServersState();
}

class _SimpleServersState extends State<SimpleServers> {
  final _collapsed = <String>{};

  ServersController get controller => widget.controller;

  @override
  Widget build(BuildContext context) {
    if (controller.state.catalogIsEmpty) {
      return PageEmptyState(
        onAddServers: () => controller.addServers(context),
        scrollController: widget.scroll,
      );
    }
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final gutter =
        MediaQuery.sizeOf(context).width <= AppLayout.mobileBreakpoint
        ? AppSpacing.mobilePage
        : AppSpacing.page;
    final query = controller.query.trim();
    final filtered = query.isNotEmpty || widget.favoritesOnly;
    final rows = controller.servers
        .where((row) => controller.matches(l, row))
        .where((row) => !widget.favoritesOnly || row.favorite)
        .toList();
    final blocks = ServerBlock.split(l, controller, rows);
    final items = <(ServerBlock, int)>[
      for (final block in blocks) ...[
        (block, -1),
        if (filtered || !_collapsed.contains(block.id))
          for (var index = 0; index < block.rows.length; index++)
            (block, index),
      ],
    ];
    final showSearch =
        widget.searching ||
        query.isNotEmpty ||
        controller.servers.length > SimpleServers.searchThreshold;
    return CustomScrollView(
      controller: widget.scroll,
      key: const PageStorageKey('servers-simple'),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showSearch)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      key: const ValueKey('servers-search'),
                      controller: controller.search,
                      autofocus: widget.searching && query.isEmpty,
                      style: AppTypography.input,
                      decoration: InputDecoration(
                        hintText: l.serverSearchShow,
                        prefixIcon: const Icon(LucideIcons.search, size: 18),
                        suffixIcon: query.isEmpty && !widget.searching
                            ? null
                            : IconButton(
                                key: const ValueKey('servers-search-close'),
                                tooltip: l.prototypeClear,
                                onPressed: widget.onReset,
                                icon: const Icon(LucideIcons.x, size: 18),
                              ),
                      ),
                    ),
                  ),
                if (widget.favoritesOnly)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: InputChip(
                        key: const ValueKey('servers-only-favorites'),
                        avatar: const Icon(LucideIcons.star, size: 16),
                        label: Text(l.serverOnlyFavorites),
                        onPressed: widget.onReset,
                        onDeleted: widget.onReset,
                      ),
                    ),
                  ),
                if (!filtered && rows.any(controller.catalog.outboundEligible))
                  ServerBlockSegment(
                    first: true,
                    last: true,
                    child: _automatic(context),
                  ),
              ],
            ),
          ),
        ),
        if (items.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter, vertical: 32),
              child: Column(
                children: [
                  Text(
                    filtered
                        ? l.serverNoMatchingResources
                        : l.prototypeNoServersYet,
                    textAlign: TextAlign.center,
                    style: AppTypography.supporting.copyWith(
                      color: palette.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (filtered)
                    TextButton(
                      key: const ValueKey('servers-reset'),
                      onPressed: widget.onReset,
                      child: Text(l.prototypeClear),
                    )
                  else if (controller.rawConfigurations.isNotEmpty)
                    TextButton(
                      onPressed: widget.onConfigurations,
                      child: Text(l.serverCompleteConfigurationsTab),
                    ),
                ],
              ),
            ),
          ),
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          sliver: SliverList.builder(
            itemCount: items.length,
            itemBuilder: (context, position) {
              final (block, index) = items[position];
              final last =
                  position == items.length - 1 || items[position + 1].$2 == -1;
              return ServerBlockSegment(
                first: index == -1,
                last: last,
                child: index == -1
                    ? ServerBlockHeader(
                        controller: controller,
                        block: block,
                        expanded: !last,
                        onToggle: filtered
                            ? null
                            : () => setState(() {
                                if (!_collapsed.remove(block.id)) {
                                  _collapsed.add(block.id);
                                }
                              }),
                      )
                    : _server(context, block.rows[index]),
              );
            },
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 28),
          sliver: SliverToBoxAdapter(
            child: filtered
                ? null
                : FilledButton.icon(
                    key: const ValueKey('servers-add-key'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: () => controller.addServers(context),
                    icon: const Icon(LucideIcons.plus, size: 20),
                    label: Text(l.keyAddTitle),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _automatic(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    const selection = ServerSelection.automatic();
    final selected = controller.selected(selection);
    return SimpleServerTile(
      key: const ValueKey('servers-automatic'),
      icon: LucideIcons.zap,
      title: l.prototypeAutomaticSelection,
      detail: l.serverAutoHint,
      selected: selected,
      busy: controller.selecting?.kind == SelectionKind.automatic,
      onTap: selected || controller.busy
          ? null
          : () => controller.choose(context, selection),
    );
  }

  Widget _server(BuildContext context, CoreConfigData row) {
    final l = AppLocalizations.of(context)!;
    final provider = controller.providerRow(row);
    final selected = controller.chosen(row);
    final running = controller.runningEntries.contains(row.id);
    return SimpleServerTile(
      key: ValueKey(('server', row.id)),
      icon: running
          ? LucideIcons.activity
          : provider
          ? LucideIcons.fileJson
          : null,
      title: controller.serverName(row),
      detail: provider ? null : controller.speedLabel(l, row),
      latency: provider || !PingDelayConstants.isSuccessful(row.delay)
          ? null
          : row.delay,
      favorite: row.favorite,
      selected: selected,
      busy: controller.selecting?.id == row.id,
      onTap: controller.busy ? null : () => controller.openRow(context, row),
      onMore: () => controller.openDetails(context, row),
    );
  }
}

class SimpleServerTile extends StatelessWidget {
  const SimpleServerTile({
    super.key,
    this.icon,
    required this.title,
    this.detail,
    this.latency,
    this.favorite = false,
    required this.selected,
    this.busy = false,
    required this.onTap,
    this.onMore,
  });

  final IconData? icon;
  final String title;
  final String? detail;
  final int? latency;
  final bool favorite, selected, busy;
  final VoidCallback? onTap, onMore;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final muted = selected ? palette.onSelectedFill : palette.mutedForeground;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        selected: selected,
        child: Material(
          color: selected ? palette.selectedFill : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.control),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  start: 12,
                  end: onMore == null ? 12 : 0,
                ),
                child: Row(
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 18, color: muted),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.rowTitle.copyWith(
                                fontWeight: selected ? FontWeight.w600 : null,
                                color: selected
                                    ? palette.onSelectedFill
                                    : palette.foreground,
                              ),
                            ),
                            if (detail != null)
                              Text(
                                detail!,
                                style: AppTypography.supporting.copyWith(
                                  color: muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (favorite) ...[
                      const SizedBox(width: 8),
                      Icon(LucideIcons.star, size: 16, color: muted),
                    ],
                    if (latency != null) ...[
                      const SizedBox(width: 10),
                      Text(
                        l.homeLatency(latency!),
                        style: AppTypography.control.copyWith(
                          color: selected
                              ? palette.onSelectedFill
                              : ColorManager.nodeLatency(context, latency!),
                        ),
                      ),
                    ],
                    if (busy || selected) ...[
                      const SizedBox(width: 10),
                      busy
                          ? const ButtonProgressIndicator(size: 18)
                          : Icon(
                              LucideIcons.circleCheck,
                              size: 18,
                              color: muted,
                            ),
                    ],
                    if (onMore != null)
                      IconButton(
                        tooltip: '${l.prototypeMoreActions}: $title',
                        onPressed: onMore,
                        icon: Icon(
                          LucideIcons.ellipsis,
                          size: 18,
                          color: muted,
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
