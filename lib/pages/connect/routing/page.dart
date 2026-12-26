import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/routing/controller.dart';
import 'package:onexray/pages/connect/routing/link_card.dart';
import 'package:onexray/pages/main/navigation.dart';
import 'package:onexray/pages/servers/server_blocks.dart';
import 'package:onexray/pages/shared/widgets/page_app_bar.dart';
import 'package:onexray/pages/shared/widgets/setting_row.dart';
import 'package:onexray/pages/shared/widgets/settings_page.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:onexray/service/shared/failure.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class RoutingPage extends StatefulWidget {
  const RoutingPage({super.key, this.controller});
  final RoutingPageController? controller;

  @override
  State<RoutingPage> createState() => _RoutingPageState();
}

class _RoutingPageState extends State<RoutingPage> {
  late final controller = widget.controller ?? RoutingPageController();

  @override
  void dispose() {
    if (widget.controller == null) unawaited(controller.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: controller,
    child: BlocBuilder<RoutingPageController, RoutingPageState>(
      builder: (context, state) {
        final l = AppLocalizations.of(context)!;
        final settings = state.configuration?.connection;
        final mobile =
            MediaQuery.sizeOf(context).width <= AppLayout.mobileBreakpoint;
        final gutter = mobile ? AppSpacing.mobilePage : AppSpacing.page;
        final palette = ColorManager.palette(context);
        return Scaffold(
          appBar: PageAppBar(
            title: Text(l.navigationRouting),
            headingAction: IconButton(
              tooltip: l.prototypeNewCustomRoute,
              onPressed: !state.busy && state.profiles.length < 3
                  ? () => controller.edit(context)
                  : null,
              icon: const Icon(LucideIcons.plus),
            ),
          ),
          body: SafeArea(
            child: settings == null
                ? Center(
                    child: state.failed
                        ? Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SelectableText(
                                  appFailureMessage(l, state.failure),
                                ),
                                const SizedBox(height: 12),
                                TextButton(
                                  onPressed: controller.load,
                                  child: Text(l.prototypeRetry),
                                ),
                              ],
                            ),
                          )
                        : const CircularProgressIndicator(),
                  )
                : SettingsPageScroll(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      gutter,
                      16,
                      gutter,
                      24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 14,
                      children: [
                        if (state.completeConfiguration)
                          ShadAlert(
                            icon: const Icon(LucideIcons.info, size: 18),
                            description: Text(l.routingStoredPreferenceNotice),
                          ),
                        RoutingLinkCard(
                          adding: state.addingLink,
                          enabled: !state.busy,
                          onAdd: (text) => controller.addLink(context, text),
                        ),
                        if (state.error != null)
                          ShadAlert.destructive(
                            description: SelectableText(state.error!),
                          ),
                        _choice(
                          context,
                          title: l.prototypeSmartRouting,
                          selected: settings.trafficMode == TrafficMode.smart,
                          icon: LucideIcons.route,
                          useKey: const ValueKey('routing-use-smart'),
                          onUse: () =>
                              controller.select(context, TrafficMode.smart),
                          onEdit: () => context.pushScoped(
                            AppPageDestination.smartRouting,
                          ),
                        ),
                        _choice(
                          context,
                          title: controller.proxyMode
                              ? l.desktopAllViaProxy
                              : l.prototypeAllViaVpn,
                          selected: settings.trafficMode == TrafficMode.allVpn,
                          icon: LucideIcons.shield,
                          useKey: const ValueKey('routing-use-all'),
                          onUse: () =>
                              controller.select(context, TrafficMode.allVpn),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l.prototypeCustomRouting,
                                style: AppTypography.sectionTitle,
                              ),
                            ),
                            Text(
                              '${state.profiles.length}/3',
                              style: AppTypography.supporting.copyWith(
                                color: palette.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                        for (final row in state.profiles)
                          _choice(
                            context,
                            key: ValueKey('routing-profile-${row.id}'),
                            title: row.name,
                            description: state.profileErrors.containsKey(row.id)
                                ? l.prototypeTemporarilyUnavailable
                                : row.advanced
                                ? l.routingAdvancedJson
                                : l.prototypeRuleCount(
                                    controller
                                            .configurationFor(row)
                                            ?.ruleCount ??
                                        0,
                                  ),
                            canUse: controller.canUseProfile(row.id),
                            useKey: ValueKey('routing-use-profile-${row.id}'),
                            diagnostic: state.profileErrors[row.id] == null
                                ? null
                                : appFailureMessage(
                                    l,
                                    state.profileErrors[row.id],
                                  ),
                            selected:
                                settings.trafficMode == TrafficMode.custom &&
                                settings.customId == row.id,
                            icon: row.advanced
                                ? LucideIcons.fileJson
                                : LucideIcons.listOrdered,
                            onUse: () => controller.select(
                              context,
                              TrafficMode.custom,
                              id: row.id,
                            ),
                            onEdit: () => controller.edit(context, row),
                            onDelete: () => controller.delete(context, row),
                          ),
                        if (state.profiles.isEmpty)
                          SettingSection(
                            title: l.prototypeNoCustomRoutes,
                            padding: EdgeInsets.zero,
                            icon: LucideIcons.listOrdered,
                            children: const [],
                          ),
                        SettingSection(
                          title: '',
                          padding: EdgeInsets.zero,
                          children: [
                            SwitchSettingRow(
                              key: const ValueKey('routing-block-ads'),
                              title: l.routingBlockAds,
                              subtitle: l.routingBlockAdsHint,
                              value: controller.blockAds,
                              onChanged:
                                  state.busy ||
                                      settings.trafficMode == TrafficMode.allVpn
                                  ? null
                                  : (value) =>
                                        controller.setBlockAds(context, value),
                            ),
                            if (!state.completeConfiguration)
                              SettingRow(
                                key: const ValueKey('routing-final-exit'),
                                title: l.prototypeVpnFinalExit,
                                value: settings.configuredFinalExitId == null
                                    ? l.prototypeNotSet
                                    : l.prototypeCurrentSelection,
                                showChevron: true,
                                enabled: !state.busy,
                                onTap: () =>
                                    controller.chooseFinalExit(context),
                              ),
                          ],
                        ),
                        SettingSection(
                          title: l.prototypeRoutingData,
                          padding: EdgeInsets.zero,
                          children: [
                            SettingRow(
                              title: l.prototypeRoutingDataSummary,
                              leading: const Icon(
                                LucideIcons.database,
                                size: 19,
                              ),
                              decorateLeading: false,
                              showChevron: true,
                              onTap: () => context.pushScoped(
                                AppPageDestination.routingData,
                              ),
                            ),
                          ],
                        ),
                        if (state.failed) ...[
                          ShadAlert.destructive(
                            description: SelectableText(
                              appFailureMessage(l, state.failure),
                            ),
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: ShadButton.outline(
                              enabled: !state.busy,
                              onPressed: controller.load,
                              child: Text(l.prototypeRetry),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        );
      },
    ),
  );

  Widget _choice(
    BuildContext context, {
    Key? key,
    required String title,
    String? description,
    required bool selected,
    required IconData icon,
    required VoidCallback onUse,
    Key? useKey,
    bool canUse = true,
    String? diagnostic,
    VoidCallback? onEdit,
    VoidCallback? onDelete,
  }) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final busy = controller.state.busy;
    return Semantics(
      key: key,
      selected: selected,
      child: Material(
        color: selected ? palette.selectedFill : palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(
            color: selected ? palette.selectedFill : palette.cardBorder,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        // Handlers keep the outer context, so dialogs use the normal theme.
        child: SelectedRowTheme(
          selected: selected,
          builder: (context) {
            final colors = ColorManager.palette(context);
            Widget action(
              String label,
              IconData icon,
              VoidCallback onPressed,
            ) => IconButton(
              tooltip: label,
              onPressed: busy ? null : onPressed,
              icon: Icon(icon, size: 18),
            );
            return InkWell(
              key: useKey,
              onTap: selected || busy || !canUse ? null : onUse,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 8, 8, 8),
                  child: Row(
                    children: [
                      Icon(
                        selected ? LucideIcons.circleCheck : icon,
                        size: 20,
                        color: selected
                            ? colors.foreground
                            : colors.mutedForeground,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Text(
                              title,
                              style: AppTypography.sectionTitle.copyWith(
                                color: colors.foreground,
                              ),
                            ),
                            if (description != null)
                              Text(
                                description,
                                style: AppTypography.supporting.copyWith(
                                  color: colors.mutedForeground,
                                ),
                              ),
                            if (diagnostic != null)
                              Semantics(
                                liveRegion: true,
                                child: SelectableText(
                                  diagnostic,
                                  style: AppTypography.supporting.copyWith(
                                    color: colors.destructive,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (onEdit != null)
                        action(l.prototypeEdit, LucideIcons.pencil, onEdit),
                      if (onDelete != null)
                        action(l.prototypeDelete, LucideIcons.trash2, onDelete),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
