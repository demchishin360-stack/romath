import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/launch/setup/selectors.dart';
import 'package:onexray/pages/shared/widgets/button_progress.dart';
import 'package:onexray/pages/shared/widgets/setting_row.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// Ready answers to "what goes through the VPN".
enum HomeMode { direct, all, apps, custom }

@immutable
class HomeModeState {
  const HomeModeState({
    required this.selected,
    this.regions = const [],
    this.appCount = 0,
    this.supportsApps = false,
    this.customName,
    this.blockAds = false,
  });

  final HomeMode selected;

  /// Countries whose sites skip the VPN in [HomeMode.direct].
  final List<String> regions;
  final int appCount;
  final bool supportsApps;

  /// The person's own rules; they stay one tap away in every mode.
  final String? customName;
  final bool blockAds;

  List<HomeMode> get choices => [
    HomeMode.direct,
    HomeMode.all,
    if (supportsApps) HomeMode.apps,
    if (selected == HomeMode.custom || customName != null) HomeMode.custom,
  ];

  /// Ad rules exist only next to other routing rules.
  bool get supportsAds =>
      selected == HomeMode.direct || selected == HomeMode.custom;

  IconData icon(HomeMode mode) => switch (mode) {
    HomeMode.direct => LucideIcons.route,
    HomeMode.all => LucideIcons.globe,
    HomeMode.apps => LucideIcons.appWindow,
    HomeMode.custom => LucideIcons.listOrdered,
  };

  String title(AppLocalizations l, HomeMode mode) => switch (mode) {
    HomeMode.direct =>
      regions.length == 1 && regions.single == 'RU'
          ? l.modeRussianDirect
          : regions.isEmpty
          ? l.prototypeSmartRouting
          : l.modeLocalDirect,
    HomeMode.all => l.modeAll,
    HomeMode.apps => l.modeApps,
    HomeMode.custom => customName ?? l.modeCustom,
  };

  String? hint(AppLocalizations l, HomeMode mode) => switch (mode) {
    HomeMode.direct =>
      regions.length == 1 && regions.single == 'RU'
          ? l.modeRussianDirectHint
          : regions.isEmpty
          ? null
          : directRegionsSummary(l, regions),
    HomeMode.all => l.modeAllHint,
    HomeMode.apps => appCount > 0 ? l.modeAppsCount(appCount) : l.modeAppsEmpty,
    HomeMode.custom => customName == null ? null : l.modeCustom,
  };
}

/// The radio list alone; the first run shows it without the card.
class ModeChoices extends StatelessWidget {
  const ModeChoices({super.key, required this.state, required this.onSelect});

  final HomeModeState state;
  final ValueChanged<HomeMode>? onSelect;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final mode in state.choices)
          () {
            final selected = state.selected == mode;
            final hint = state.hint(l, mode);
            final foreground = selected
                ? palette.onSelectedFill
                : palette.foreground;
            final muted = selected
                ? palette.onSelectedFill
                : palette.mutedForeground;
            return Semantics(
              key: ValueKey('home-mode-${mode.name}'),
              inMutuallyExclusiveGroup: true,
              checked: selected,
              child: Material(
                color: selected ? palette.selectedFill : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadii.control),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: selected || onSelect == null
                      ? null
                      : () => onSelect!(mode),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(state.icon(mode), size: 20, color: muted),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state.title(l, mode),
                                style: AppTypography.rowTitle.copyWith(
                                  color: foreground,
                                ),
                              ),
                              if (hint != null)
                                Text(
                                  hint,
                                  style: AppTypography.supporting.copyWith(
                                    color: muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (selected) ...[
                          const SizedBox(width: 10),
                          Icon(LucideIcons.circleCheck, size: 18, color: muted),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          }(),
      ],
    );
  }
}

/// One closed row on the home screen that opens into the ready modes.
class HomeModeCard extends StatefulWidget {
  const HomeModeCard({
    super.key,
    required this.state,
    this.changing = false,
    this.onSelect,
    this.onChooseApps,
    this.onBlockAds,
    required this.onMore,
  });

  final HomeModeState state;
  final bool changing;

  /// Null while a connection change is in progress.
  final ValueChanged<HomeMode>? onSelect;
  final VoidCallback? onChooseApps;
  final ValueChanged<bool>? onBlockAds;
  final VoidCallback? onMore;

  @override
  State<HomeModeCard> createState() => _HomeModeCardState();
}

class _HomeModeCardState extends State<HomeModeCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final state = widget.state;
    return Card(
      key: const ValueKey('home-mode'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: _open,
              child: InkWell(
                key: const ValueKey('home-mode-toggle'),
                borderRadius: BorderRadius.circular(AppRadii.control),
                onTap: () => setState(() => _open = !_open),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        state.icon(state.selected),
                        size: 20,
                        color: palette.mutedStrong,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.modeTitle,
                              style: AppTypography.supporting.copyWith(
                                color: palette.mutedForeground,
                              ),
                            ),
                            Text(
                              state.title(l, state.selected),
                              style: AppTypography.rowTitle,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (widget.changing)
                        const ButtonProgressIndicator(size: 18)
                      else
                        Icon(
                          _open
                              ? LucideIcons.chevronUp
                              : LucideIcons.chevronDown,
                          size: 18,
                          color: palette.mutedForeground,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (_open) ...[
              const SizedBox(height: 8),
              ModeChoices(state: state, onSelect: widget.onSelect),
              if (state.selected == HomeMode.apps)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: const ValueKey('home-mode-choose-apps'),
                    onPressed: widget.onChooseApps,
                    icon: const Icon(LucideIcons.list, size: 18),
                    label: Text(l.modeAppsChoose),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SwitchSettingRow(
                  key: const ValueKey('home-mode-ads'),
                  title: l.routingBlockAds,
                  subtitle: state.supportsAds
                      ? l.routingBlockAdsHint
                      : l.modeAdsUnavailable,
                  value: state.blockAds && state.supportsAds,
                  onChanged: state.supportsAds ? widget.onBlockAds : null,
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: const ValueKey('home-mode-more'),
                  onPressed: widget.onMore,
                  icon: const Icon(LucideIcons.slidersHorizontal, size: 18),
                  label: Text(l.modeMore),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
