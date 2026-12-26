import 'dart:math' as math;
import 'dart:ui';

import 'package:onexray/service/shared/event_bus/enum.dart';

/// Perceptually even colors, so every hue looks equally bright.
Color oklch(double lightness, double chroma, double hue) {
  final angle = hue * math.pi / 180;
  final a = chroma * math.cos(angle), b = chroma * math.sin(angle);
  double cube(double value) => value * value * value;
  final l = cube(lightness + .3963377774 * a + .2158037573 * b);
  final m = cube(lightness - .1055613458 * a - .0638541728 * b);
  final s = cube(lightness - .0894841775 * a - 1.2914855480 * b);
  double channel(double value) {
    final linear = value.clamp(0.0, 1.0);
    return linear <= .0031308
        ? 12.92 * linear
        : 1.055 * math.pow(linear, 1 / 2.4) - .055;
  }

  return Color.from(
    alpha: 1,
    red: channel(4.0767416621 * l - 3.3077115913 * m + .2309699292 * s),
    green: channel(-1.2684380046 * l + 2.6097574011 * m - .3413193965 * s),
    blue: channel(-.0041960863 * l - .7034186147 * m + 1.7076147010 * s),
  );
}

extension AccentHue on AccentCode {
  double get hue => switch (this) {
    AccentCode.blue => 255,
    AccentCode.cyan => 225,
    AccentCode.teal => 190,
    AccentCode.green => 145,
    AccentCode.yellow => 95,
    AccentCode.orange => 55,
    AccentCode.pink => 355,
    AccentCode.violet => 300,
  };

  /// The matrix dots in this color.
  Color dots(Brightness brightness) =>
      oklch(brightness == Brightness.dark ? .8 : .5, .15, hue);
}
