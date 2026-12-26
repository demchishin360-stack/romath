import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:onexray/service/shared/event_bus/enum.dart';

/// Outline of the connection button. Names are persisted.
enum ButtonShape { circle, square, flower, star, heart }

/// Drawn behind every page. Names are persisted.
enum LookBackground { dots, plain, stars, waves, glow }

/// Movement of the button while it connects. Names are persisted.
enum ConnectAnimation { run, pulse, fill, sparks }

/// Android's launcher icon: the one closest to the current look, or a fixed
/// one per ready look. Names are persisted.
enum LauncherIcon { look, classic, neon, space, love, ocean, sunset, garden }

/// Items on the button and figures around it. Names are persisted.
enum DecorationKind {
  newYear,
  cat,
  sakura,
  autumn,
  halloween,
  hearts,
  party;

  /// The decoration of [date] in the device's own calendar, if any.
  static DecorationKind? season(DateTime date) {
    final day = date.month * 100 + date.day;
    if (day >= 1215 || day <= 114) return newYear;
    if (day >= 210 && day <= 214) return hearts;
    if (day >= 1025 && day <= 1031) return halloween;
    if (date.month >= 9 && date.month <= 11) return autumn;
    if (date.month == 4 || date.month == 5) return sakura;
    return null;
  }
}

/// Appearance choices beyond the design, theme and accent.
@immutable
class AppLook {
  const AppLook({
    this.shape = ButtonShape.circle,
    this.background = LookBackground.dots,
    this.animation = ConnectAnimation.run,
    this.tint,
    this.seasonal = true,
    this.decoration = DecorationKind.newYear,
    this.pet = true,
    this.icon = LauncherIcon.classic,
  });

  factory AppLook.decode(String? source) {
    if (source == null) return const AppLook();
    try {
      final json = jsonDecode(source) as Map<String, dynamic>;
      T? read<T extends Enum>(List<T> values, String key) =>
          values.firstWhereOrNull((value) => value.name == json[key]);
      const initial = AppLook();
      return AppLook(
        shape: read(ButtonShape.values, 'shape') ?? initial.shape,
        background:
            read(LookBackground.values, 'background') ?? initial.background,
        animation:
            read(ConnectAnimation.values, 'animation') ?? initial.animation,
        tint: read(AccentCode.values, 'tint'),
        seasonal: json['seasonal'] as bool? ?? initial.seasonal,
        decoration:
            read(DecorationKind.values, 'decoration') ?? initial.decoration,
        pet: json['pet'] as bool? ?? initial.pet,
        icon: read(LauncherIcon.values, 'icon') ?? initial.icon,
      );
    } catch (_) {
      // A damaged preference must not keep the app from starting.
      return const AppLook();
    }
  }

  final ButtonShape shape;
  final LookBackground background;
  final ConnectAnimation animation;

  /// Color of the matrix dots; null keeps them black or white.
  final AccentCode? tint;

  /// Follow the calendar instead of [decoration].
  final bool seasonal;
  final DecorationKind decoration;

  /// The dot cat on the home screen.
  final bool pet;

  /// Changing it can move the icon on some launchers, so only the user does.
  final LauncherIcon icon;

  DecorationKind? decorationOn(DateTime date) =>
      seasonal ? DecorationKind.season(date) : decoration;

  String encode() => jsonEncode({
    'shape': shape.name,
    'background': background.name,
    'animation': animation.name,
    if (tint != null) 'tint': tint!.name,
    'seasonal': seasonal,
    'decoration': decoration.name,
    'pet': pet,
    'icon': icon.name,
  });

  AppLook copyWith({
    ButtonShape? shape,
    LookBackground? background,
    ConnectAnimation? animation,
    AccentCode? tint,
    bool clearTint = false,
    bool? seasonal,
    DecorationKind? decoration,
    bool? pet,
    LauncherIcon? icon,
  }) => AppLook(
    shape: shape ?? this.shape,
    background: background ?? this.background,
    animation: animation ?? this.animation,
    tint: clearTint ? null : tint ?? this.tint,
    seasonal: seasonal ?? this.seasonal,
    decoration: decoration ?? this.decoration,
    pet: pet ?? this.pet,
    icon: icon ?? this.icon,
  );

  @override
  bool operator ==(Object other) =>
      other is AppLook &&
      other.shape == shape &&
      other.background == background &&
      other.animation == animation &&
      other.tint == tint &&
      other.seasonal == seasonal &&
      other.decoration == decoration &&
      other.pet == pet &&
      other.icon == icon;

  @override
  int get hashCode => Object.hash(
    shape,
    background,
    animation,
    tint,
    seasonal,
    decoration,
    pet,
    icon,
  );
}
