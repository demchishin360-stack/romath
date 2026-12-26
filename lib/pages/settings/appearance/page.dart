import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/tools/new_year.dart';
import 'package:onexray/core/tools/platform.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/settings/appearance/controller.dart';
import 'package:onexray/pages/settings/appearance/look_sections.dart';
import 'package:onexray/pages/settings/appearance/preview.dart';
import 'package:onexray/pages/settings/widgets.dart';
import 'package:onexray/pages/shared/widgets/setting_row.dart';
import 'package:onexray/pages/shared/widgets/settings_page.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/shared/event_bus/enum.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:onexray/service/shared/event_bus/state.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return SettingsPageScaffold(
      title: l.appearanceTitle,
      body: BlocBuilder<AppEventBus, AppEventBusState>(
        bloc: AppEventBus.instance,
        builder: (context, state) {
          void apply(Future<void> Function(AppEventBus bus) change) =>
              AppearanceController.apply(context, change);
          final shown = state.decorations
              ? state.look.decorationOn(NewYear.now())
              : null;
          return SettingsPageScroll(
            padding: EdgeInsets.zero,
            child: Padding(
              padding: settingsContentPadding(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 20,
                children: [
                  LookPreview(decoration: shown),
                  LookPresets(state: state, apply: apply),
                  DecorationSection(state: state, shown: shown, apply: apply),
                  if (AppPlatform.isAndroid || AppPlatform.isWindows)
                    LauncherIconSection(state: state, apply: apply),
                  SettingSection(
                    title: l.petTitle,
                    icon: LucideIcons.heart,
                    padding: EdgeInsets.zero,
                    children: [
                      SwitchSettingRow(
                        title: l.petCat,
                        subtitle: l.petCatHint,
                        value: state.look.pet,
                        onChanged: (value) => apply(
                          (bus) => bus.updateLook(
                            bus.state.look.copyWith(pet: value),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SettingSection(
                    title: l.appearanceStyle,
                    icon: LucideIcons.palette,
                    padding: EdgeInsets.zero,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 10,
                        children: [
                          for (final design in AppDesign.values)
                            Expanded(
                              child: DesignOption(
                                style: AppStyle(
                                  design: design,
                                  seed: AppStyle.of(state).seed,
                                ),
                                selected: state.design == design,
                                onTap: () =>
                                    apply((bus) => bus.updateDesign(design)),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  SettingSection(
                    title: l.themePageTitle,
                    icon: LucideIcons.sun,
                    padding: EdgeInsets.zero,
                    children: [
                      SettingsThemeOptions(
                        selected: state.themeCode,
                        onSelected: (theme) =>
                            apply((bus) => bus.updateThemeCode(theme)),
                      ),
                    ],
                  ),
                  if (state.design == AppDesign.materialYou)
                    SettingSection(
                      title: l.appearanceAccent,
                      icon: LucideIcons.droplet,
                      padding: EdgeInsets.zero,
                      children: [
                        if (state.deviceAccent != null)
                          SwitchSettingRow(
                            title: l.appearanceSystemAccent,
                            subtitle: AppPlatform.isAndroid
                                ? l.appearanceAccentWallpaper
                                : l.appearanceAccentWindows,
                            value: state.systemAccent,
                            onChanged: (value) =>
                                apply((bus) => bus.updateSystemAccent(value)),
                          ),
                        _AccentGrid(
                          selected:
                              state.systemAccent && state.deviceAccent != null
                              ? null
                              : state.systemAccent
                              ? AccentCode.blue
                              : state.accent,
                          onSelected: (accent) =>
                              apply((bus) => bus.updateAccent(accent)),
                        ),
                      ],
                    ),
                  if (state.design == AppDesign.matrix)
                    TintSection(
                      look: state.look,
                      apply: apply,
                      label: (accent) => accentLabel(l, accent),
                    ),
                  LookDetails(state: state, apply: apply),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

String accentLabel(AppLocalizations l, AccentCode accent) => switch (accent) {
  AccentCode.blue => l.accentBlue,
  AccentCode.cyan => l.accentCyan,
  AccentCode.teal => l.accentTeal,
  AccentCode.green => l.accentGreen,
  AccentCode.yellow => l.accentYellow,
  AccentCode.orange => l.accentOrange,
  AccentCode.pink => l.accentPink,
  AccentCode.violet => l.accentViolet,
};

class _AccentGrid extends StatelessWidget {
  const _AccentGrid({required this.selected, required this.onSelected});

  final AccentCode? selected;
  final ValueChanged<AccentCode> onSelected;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    Widget swatch(AccentCode accent, double width) {
      final chosen = accent == selected;
      final container = AppPalette.of(
        AppStyle(design: AppDesign.materialYou, seed: Color(accent.seed)),
        Theme.of(context).brightness,
      ).selection;
      return SizedBox(
        width: width,
        child: Semantics(
          selected: chosen,
          button: true,
          child: InkWell(
            key: ValueKey('accent-${accent.name}'),
            onTap: () => onSelected(accent),
            borderRadius: BorderRadius.circular(AppRadii.card),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                spacing: 6,
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        width: 3,
                        color: chosen ? palette.primary : Colors.transparent,
                      ),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [.5, .5],
                          colors: [Color(accent.seed), container],
                        ),
                      ),
                      child: chosen
                          ? const Icon(
                              LucideIcons.check,
                              size: 20,
                              color: Colors.white,
                              shadows: [
                                Shadow(blurRadius: 3, color: Colors.black54),
                              ],
                            )
                          : null,
                    ),
                  ),
                  Text(
                    accentLabel(l, accent),
                    textAlign: TextAlign.center,
                    style: AppTypography.supporting.copyWith(
                      color: chosen
                          ? palette.foreground
                          : palette.mutedForeground,
                      fontWeight: chosen ? FontWeight.w600 : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final scaled = MediaQuery.textScalerOf(context).scale(13) / 13;
        // Full rows of eight, four or two; long names keep their own line.
        final columns = [8, 4, 2].firstWhere(
          (count) => constraints.maxWidth / count >= 76 * scaled,
          orElse: () => 2,
        );
        return Wrap(
          runSpacing: 4,
          children: [
            for (final accent in AccentCode.values)
              swatch(accent, constraints.maxWidth / columns),
          ],
        );
      },
    );
  }
}
