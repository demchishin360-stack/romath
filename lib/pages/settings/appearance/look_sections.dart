import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/tools/platform.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/connect_button.dart';
import 'package:onexray/pages/settings/appearance/launcher_icon.dart';
import 'package:onexray/pages/settings/appearance/looks.dart';
import 'package:onexray/pages/shared/widgets/setting_row.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/dot_background.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/oklch.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/journal/achievements.dart';
import 'package:onexray/service/shared/event_bus/enum.dart';
import 'package:onexray/service/shared/event_bus/look.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:onexray/service/shared/event_bus/state.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

typedef ApplyLook = void Function(
  Future<void> Function(AppEventBus bus) change,
);

/// A small picture of the button at [size] logical pixels.
class LookMark extends StatelessWidget {
  const LookMark({
    super.key,
    required this.size,
    this.style,
    this.busy = false,
    this.decoration,
    this.surface = Colors.transparent,
  });

  final double size;
  final AppStyle? style;
  final bool busy;
  final DecorationKind? decoration;
  final Color surface;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: FittedBox(
        clipBehavior: Clip.none,
        child: ConnectMark(
          style: style,
          connected: !busy,
          busy: busy,
          decoration: decoration,
          surface: surface,
        ),
      ),
    ),
  );
}

/// The current button; a tap plays a connection.
class LookPreview extends StatefulWidget {
  const LookPreview({super.key, required this.decoration});

  final DecorationKind? decoration;

  @override
  State<LookPreview> createState() => _LookPreviewState();
}

class _LookPreviewState extends State<LookPreview> {
  Timer? _timer;
  bool _busy = false;

  void _play() {
    _timer?.cancel();
    setState(() => _busy = true);
    _timer = Timer(const Duration(milliseconds: 2600), () {
      setState(() => _busy = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('look-preview'),
        onTap: _play,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 20, 22),
          child: Row(
            spacing: 22,
            children: [
              LookMark(
                size: 108,
                busy: _busy,
                decoration: widget.decoration,
                surface: palette.card,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Text(
                      _busy ? l.prototypeConnecting : l.lookPreviewTitle,
                      style: AppTypography.panelTitle,
                    ),
                    Text(
                      l.lookPreviewHint,
                      style: AppTypography.supporting.copyWith(
                        color: palette.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tappable tile with a picture and a label.
class LookTile extends StatelessWidget {
  const LookTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    const radius = BorderRadius.all(Radius.circular(18));
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              width: 2,
              color: selected ? palette.primary : Colors.transparent,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              child,
              Text(
                label,
                textAlign: TextAlign.center,
                style: AppTypography.badge.copyWith(
                  color: selected ? palette.foreground : palette.mutedStrong,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Equal tiles, as many per row as fit.
class LookGrid extends StatelessWidget {
  const LookGrid({super.key, required this.children, this.minimum = 96});

  final List<Widget> children;
  final double minimum;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scaled = MediaQuery.textScalerOf(context).scale(13) / 13;
      final columns = (constraints.maxWidth / (minimum * scaled)).floor().clamp(
        2,
        5,
      );
      return Wrap(
        runSpacing: 6,
        children: [
          for (final child in children)
            SizedBox(width: constraints.maxWidth / columns, child: child),
        ],
      );
    },
  );
}

class LookPresets extends StatelessWidget {
  const LookPresets({super.key, required this.state, required this.apply});

  final AppEventBusState state;
  final ApplyLook apply;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return SettingSection(
      title: l.lookPresets,
      icon: LucideIcons.sparkles,
      padding: EdgeInsets.zero,
      action: IconButton(
        key: const ValueKey('look-shuffle'),
        tooltip: l.lookShuffle,
        icon: const Icon(LucideIcons.shuffle, size: 20),
        onPressed: () {
          final (design, look, accent) = shuffledLook(state);
          apply((bus) => bus.applyLook(design, look, accent: accent));
          unawaited(Achievements.instance.count(Achievement.fashion));
        },
      ),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 6,
            children: [
              for (final preset in LookPreset.values)
                SizedBox(
                  width: 112,
                  child: LookTile(
                    key: ValueKey('look-${preset.name}'),
                    label: preset.label(l),
                    selected: preset.matches(state),
                    onTap: () {
                      if (!preset.matches(state)) {
                        unawaited(
                          Achievements.instance.count(Achievement.fashion),
                        );
                      }
                      apply(
                        (bus) => bus.applyLook(
                          preset.design,
                          preset.applyTo(bus.state.look),
                          accent: preset.accent,
                        ),
                      );
                    },
                    child: _PresetPicture(style: preset.style),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PresetPicture extends StatelessWidget {
  const _PresetPicture({required this.style});

  final AppStyle style;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(style, Theme.of(context).brightness);
    return Container(
      height: 118,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: colors.borderStrong),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          LookBackdrop(style: style, still: true),
          Center(child: LookMark(size: 76, style: style)),
        ],
      ),
    );
  }
}

/// Button shape, background and connection animation.
class LookDetails extends StatelessWidget {
  const LookDetails({super.key, required this.state, required this.apply});

  final AppEventBusState state;
  final ApplyLook apply;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final style = AppStyle.of(state);
    final look = state.look;
    void change(AppLook value) => apply((bus) => bus.updateLook(value));
    AppStyle variant({
      ButtonShape? shape,
      LookBackground? background,
      ConnectAnimation? animation,
    }) => AppStyle(
      design: style.design,
      seed: style.seed,
      tint: style.tint,
      shape: shape ?? style.shape,
      background: background ?? style.background,
      animation: animation ?? style.animation,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        SettingSection(
          title: l.lookShape,
          icon: LucideIcons.shapes,
          padding: EdgeInsets.zero,
          children: [
            LookGrid(
              children: [
                for (final shape in ButtonShape.values)
                  LookTile(
                    key: ValueKey('shape-${shape.name}'),
                    label: switch (shape) {
                      ButtonShape.circle => l.shapeCircle,
                      ButtonShape.square => l.shapeSquare,
                      ButtonShape.flower => l.shapeFlower,
                      ButtonShape.star => l.shapeStar,
                      ButtonShape.heart => l.shapeHeart,
                    },
                    selected: look.shape == shape,
                    onTap: () => change(look.copyWith(shape: shape)),
                    child: LookMark(size: 64, style: variant(shape: shape)),
                  ),
              ],
            ),
          ],
        ),
        SettingSection(
          title: l.lookBackground,
          icon: LucideIcons.image,
          padding: EdgeInsets.zero,
          children: [
            LookGrid(
              children: [
                for (final background in LookBackground.values)
                  LookTile(
                    key: ValueKey('background-${background.name}'),
                    label: switch (background) {
                      LookBackground.dots => l.backgroundDots,
                      LookBackground.plain => l.backgroundPlain,
                      LookBackground.stars => l.backgroundStars,
                      LookBackground.waves => l.backgroundWaves,
                      LookBackground.glow => l.backgroundGlow,
                    },
                    selected: look.background == background,
                    onTap: () => change(look.copyWith(background: background)),
                    child: Container(
                      height: 64,
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      foregroundDecoration: BoxDecoration(
                        border: Border.all(
                          color: ColorManager.palette(context).borderStrong,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SizedBox.expand(
                        child: LookBackdrop(
                          style: variant(background: background),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        SettingSection(
          title: l.lookAnimation,
          icon: LucideIcons.activity,
          padding: EdgeInsets.zero,
          children: [
            LookGrid(
              children: [
                for (final animation in ConnectAnimation.values)
                  LookTile(
                    key: ValueKey('animation-${animation.name}'),
                    label: switch (animation) {
                      ConnectAnimation.run => l.animationRun,
                      ConnectAnimation.pulse => l.animationPulse,
                      ConnectAnimation.fill => l.animationFill,
                      ConnectAnimation.sparks => l.animationSparks,
                    },
                    selected: look.animation == animation,
                    onTap: () => change(look.copyWith(animation: animation)),
                    child: LookMark(
                      size: 64,
                      busy: true,
                      style: variant(animation: animation),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// Android's launcher icon.
class LauncherIconSection extends StatelessWidget {
  const LauncherIconSection({
    super.key,
    required this.state,
    required this.apply,
  });

  final AppEventBusState state;
  final ApplyLook apply;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    return SettingSection(
      title: l.iconTitle,
      icon: LucideIcons.house,
      padding: EdgeInsets.zero,
      children: [
        LookGrid(
          minimum: 84,
          children: [
            for (final icon in LauncherIcon.values)
              () {
                final preset = launcherPreset(
                  state.copyWith(look: state.look.copyWith(icon: icon)),
                );
                return LookTile(
                  key: ValueKey('icon-${icon.name}'),
                  label: icon == LauncherIcon.look
                      ? l.iconFollowLook
                      : preset.label(l),
                  selected: state.look.icon == icon,
                  onTap: () => apply(
                    (bus) =>
                        bus.updateLook(bus.state.look.copyWith(icon: icon)),
                  ),
                  child: LauncherIconPicture(preset: preset),
                );
              }(),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Text(
            AppPlatform.isWindows ? l.iconHintWindows : l.iconHint,
            style: AppTypography.supporting.copyWith(
              color: palette.mutedForeground,
            ),
          ),
        ),
      ],
    );
  }
}

/// Colors of the matrix dots. Red is absent: it means trouble.
class TintSection extends StatelessWidget {
  const TintSection({
    super.key,
    required this.look,
    required this.apply,
    required this.label,
  });

  final AppLook look;
  final ApplyLook apply;
  final String Function(AccentCode accent) label;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final brightness = Theme.of(context).brightness;
    return SettingSection(
      title: l.lookTint,
      icon: LucideIcons.droplet,
      padding: EdgeInsets.zero,
      children: [
        LookGrid(
          minimum: 100,
          children: [
            for (final tint in [null, ...AccentCode.values])
              LookTile(
                key: ValueKey('tint-${tint?.name ?? 'none'}'),
                label: tint == null ? l.lookTintNone : label(tint),
                selected: look.tint == tint,
                onTap: () => apply(
                  (bus) => bus.updateLook(
                    bus.state.look.copyWith(
                      tint: tint,
                      clearTint: tint == null,
                    ),
                  ),
                ),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tint?.dots(brightness),
                    gradient: tint == null
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            stops: [.5, .5],
                            colors: [Color(0xFFF4F4F4), Color(0xFF0A0A0A)],
                          )
                        : null,
                    border: Border.all(color: palette.borderStrong),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class DecorationSection extends StatelessWidget {
  const DecorationSection({
    super.key,
    required this.state,
    required this.shown,
    required this.apply,
  });

  final AppEventBusState state;

  /// What the calendar or the user's choice shows now.
  final DecorationKind? shown;
  final ApplyLook apply;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final look = state.look;
    return SettingSection(
      title: l.appearanceDecorations,
      icon: LucideIcons.gift,
      padding: EdgeInsets.zero,
      children: [
        SwitchSettingRow(
          title: l.decorationsShow,
          subtitle: l.decorationsShowHint,
          value: state.decorations,
          onChanged: (value) => apply((bus) => bus.updateDecorations(value)),
        ),
        if (state.decorations) ...[
          SwitchSettingRow(
            title: l.decorationsSeason,
            subtitle: l.decorationsSeasonHint,
            value: look.seasonal,
            onChanged: (value) => apply(
              (bus) => bus.updateLook(bus.state.look.copyWith(seasonal: value)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: LookGrid(
              children: [
                for (final kind in DecorationKind.values)
                  LookTile(
                    key: ValueKey('decoration-${kind.name}'),
                    label: switch (kind) {
                      DecorationKind.newYear => l.decorationNewYear,
                      DecorationKind.cat => l.decorationCat,
                      DecorationKind.sakura => l.decorationSakura,
                      DecorationKind.autumn => l.decorationAutumn,
                      DecorationKind.halloween => l.decorationHalloween,
                      DecorationKind.hearts => l.decorationHearts,
                      DecorationKind.party => l.decorationParty,
                    },
                    selected: shown == kind,
                    // Choosing one stops following the calendar.
                    onTap: () => apply(
                      (bus) => bus.updateLook(
                        bus.state.look.copyWith(
                          decoration: kind,
                          seasonal: false,
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: AppStyle.current.shape == ButtonShape.star
                            ? 18
                            : 12,
                      ),
                      child: LookMark(
                        size: 72,
                        decoration: kind,
                        surface: palette.card,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
