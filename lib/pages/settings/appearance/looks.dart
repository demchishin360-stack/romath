import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/shared/event_bus/enum.dart';
import 'package:onexray/service/shared/event_bus/look.dart';
import 'package:onexray/service/shared/event_bus/state.dart';

/// A complete appearance applied with one tap.
enum LookPreset {
  classic(AppDesign.matrix),
  neon(
    AppDesign.matrix,
    color: AccentCode.violet,
    shape: ButtonShape.square,
    background: LookBackground.glow,
    animation: ConnectAnimation.pulse,
  ),
  space(
    AppDesign.matrix,
    color: AccentCode.cyan,
    shape: ButtonShape.star,
    background: LookBackground.stars,
    animation: ConnectAnimation.sparks,
  ),
  love(
    AppDesign.matrix,
    color: AccentCode.pink,
    shape: ButtonShape.heart,
    background: LookBackground.stars,
    animation: ConnectAnimation.pulse,
  ),
  ocean(
    AppDesign.materialYou,
    color: AccentCode.teal,
    shape: ButtonShape.flower,
    background: LookBackground.waves,
    animation: ConnectAnimation.fill,
  ),
  sunset(
    AppDesign.materialYou,
    color: AccentCode.orange,
    background: LookBackground.glow,
  ),
  garden(
    AppDesign.materialYou,
    color: AccentCode.green,
    shape: ButtonShape.flower,
    background: LookBackground.plain,
    animation: ConnectAnimation.sparks,
  );

  const LookPreset(
    this.design, {
    this.color,
    this.shape = ButtonShape.circle,
    this.background = LookBackground.dots,
    this.animation = ConnectAnimation.run,
  });

  final AppDesign design;

  /// Tint of the dots, or the Material You accent.
  final AccentCode? color;
  final ButtonShape shape;
  final LookBackground background;
  final ConnectAnimation animation;

  String label(AppLocalizations l) => switch (this) {
    classic => l.lookClassic,
    neon => l.lookNeon,
    space => l.lookSpace,
    love => l.lookLove,
    ocean => l.lookOcean,
    sunset => l.lookSunset,
    garden => l.lookGarden,
  };

  AppStyle get style => AppStyle(
    design: design,
    seed: color == null ? const Color(0xFF3B6FD4) : Color(color!.seed),
    tint: design == AppDesign.matrix ? color : null,
    shape: shape,
    background: background,
    animation: animation,
  );

  /// Keeps the choices a look does not cover, such as decorations.
  AppLook applyTo(AppLook look) => look.copyWith(
    shape: shape,
    background: background,
    animation: animation,
    tint: design == AppDesign.matrix ? color : null,
    clearTint: design == AppDesign.matrix && color == null,
  );

  AccentCode? get accent => design == AppDesign.materialYou ? color : null;

  bool matches(AppEventBusState state) =>
      state.design == design &&
      state.look.shape == shape &&
      state.look.background == background &&
      state.look.animation == animation &&
      (design == AppDesign.matrix
          ? state.look.tint == color
          : !state.systemAccent && state.accent == color);
}

/// A random combination that differs from [current].
(AppDesign, AppLook, AccentCode?) shuffledLook(
  AppEventBusState current, [
  math.Random? random,
]) {
  final source = random ?? math.Random();
  T pick<T>(List<T> values) => values[source.nextInt(values.length)];
  while (true) {
    final design = pick(AppDesign.values);
    final color = pick<AccentCode?>([
      ...AccentCode.values,
      if (design == AppDesign.matrix) null,
    ]);
    final matrix = design == AppDesign.matrix;
    final look = current.look.copyWith(
      shape: pick(ButtonShape.values),
      background: pick(LookBackground.values),
      animation: pick(ConnectAnimation.values),
      tint: matrix ? color : null,
      clearTint: matrix && color == null,
    );
    if (design != current.design || look != current.look) {
      return (design, look, matrix ? null : color);
    }
  }
}
