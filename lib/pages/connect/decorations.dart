import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/tools/new_year.dart';
import 'package:onexray/pages/connect/new_year.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/motion.dart';
import 'package:onexray/pages/theme/oklch.dart';
import 'package:onexray/pages/theme/shapes.dart';
import 'package:onexray/pages/theme/slow_clock.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/pages/theme/vector.dart';
import 'package:onexray/service/shared/event_bus/look.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:onexray/service/shared/event_bus/state.dart';

/// Builds with the decoration to show now, or null without one.
class DecorationBuilder extends StatelessWidget {
  const DecorationBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, DecorationKind? decoration)
  builder;

  @override
  Widget build(BuildContext context) =>
      BlocSelector<AppEventBus, AppEventBusState, (bool, AppLook)>(
        bloc: AppEventBus.instance,
        selector: (state) => (state.decorations, state.look),
        builder: (context, value) => builder(
          context,
          value.$1 ? value.$2.decorationOn(NewYear.now()) : null,
        ),
      );
}

Color _tone(bool dark, double lightness, double chroma, double hue) =>
    oklch(dark ? lightness : lightness - .12, chroma, hue);

/// Colors of the sparks and flying figures.
List<Color> decorationColors(
  DecorationKind kind,
  AppPalette palette, {
  required bool dark,
  required bool material,
}) {
  final mixed = [
    for (final hue in const [25.0, 90.0, 150.0, 255.0, 330.0])
      _tone(dark, .8, .16, hue),
  ];
  return switch (kind) {
    DecorationKind.newYear =>
      material ? mixed : [palette.foreground, festiveRed],
    DecorationKind.cat => [palette.primary, _tone(dark, .8, .12, 355)],
    DecorationKind.sakura => [
      _tone(dark, .84, .1, 350),
      _tone(dark, .9, .06, 350),
    ],
    DecorationKind.autumn => [
      _tone(dark, .72, .17, 40),
      _tone(dark, .8, .15, 70),
      _tone(dark, .66, .18, 28),
    ],
    DecorationKind.halloween => [
      _tone(dark, .76, .17, 55),
      _tone(dark, .68, .17, 300),
    ],
    DecorationKind.hearts => [
      _tone(dark, .72, .18, 5),
      _tone(dark, .82, .11, 355),
    ],
    DecorationKind.party => mixed,
  };
}

/// One drawing in both designs: a dot picture and smooth paths.
class _Item {
  const _Item({
    required this.rows,
    required this.dotWidth,
    required this.width,
    required this.box,
    required this.pivot,
  });

  final List<String> rows;

  /// Width in the matrix design and in Material You.
  final double dotWidth, width;

  /// Coordinate space of the smooth paths.
  final Size box;

  /// The point resting on the outline, as shares of the size.
  final Offset pivot;
}

const _items = {
  DecorationKind.cat: _Item(
    rows: [
      '....o....', '...ooo...', '..oopoo..', '..oopoo..', //
      '.oopppoo.', '.oopppoo.', 'ooopppooo',
    ],
    dotWidth: 50,
    width: 54,
    box: Size(46, 42),
    pivot: Offset(.5, .86),
  ),
  DecorationKind.sakura: _Item(
    rows: [
      '...pp.pp...', '..ppppppp..', '..ppppppp..', 'ppppyyypppp', //
      'ppppyyypppp', '.pppyyyppp.', '..ppppppp..', '.pppp.pppp.',
      '..pp...pp..',
    ],
    dotWidth: 60,
    width: 58,
    box: Size(48, 48),
    pivot: Offset(.5, .5),
  ),
  DecorationKind.autumn: _Item(
    rows: [
      '.....a.....', '....aaa....', '.a..aaa..a.', '.aa.aba.aa.', //
      'aaaaabaaaaa', '.aaaabaaaa.', '..aaabaaa..', 'aaaaabaaaaa',
      '..a..b..a..', '.....b.....', '.....b.....',
    ],
    dotWidth: 62,
    width: 62,
    box: Size(48, 54),
    pivot: Offset(.5, .5),
  ),
  DecorationKind.halloween: _Item(
    rows: [
      '......v......', '.....vvv.....', '.....vvv.....', '....vvvvv....', //
      '....vvvvv....', '...ooyyyoo...', '...ooyyyoo...', '.vvvvvvvvvvv.',
      'vvvvvvvvvvvvv',
    ],
    dotWidth: 80,
    width: 84,
    box: Size(84, 64),
    pivot: Offset(.5, .86),
  ),
  DecorationKind.hearts: _Item(
    rows: [
      'rr.......rr', 'rrrr...rrrr', 'rrrrrdrrrrr', 'rrrrdddrrrr', //
      'rrrrrdrrrrr', 'rrrr...rrrr', 'rr.......rr',
    ],
    dotWidth: 66,
    width: 70,
    box: Size(64, 40),
    pivot: Offset(.5, .5),
  ),
  DecorationKind.party: _Item(
    rows: [
      '.....y.....', '....yyy....', '.....b.....', '....bbb....', //
      '....pbb....', '...bbpbb...', '...bbbyb...', '..bbybbbb..',
      '..bbbbpbb..', '.bpbbbbbyb.', 'wwwwwwwwwww',
    ],
    dotWidth: 56,
    width: 56,
    box: Size(52, 66),
    pivot: Offset(.5, .93),
  ),
};

Map<String, Color> _itemColors(
  DecorationKind kind,
  AppPalette palette,
  bool dark,
) => switch (kind) {
  DecorationKind.newYear => const {},
  DecorationKind.cat => {'o': palette.primary, 'p': _tone(dark, .8, .12, 355)},
  DecorationKind.sakura => {
    'p': _tone(dark, .84, .1, 350),
    'y': _tone(dark, .88, .14, 95),
  },
  DecorationKind.autumn => {
    'a': _tone(dark, .72, .17, 40),
    'b': _tone(dark, .86, .13, 80),
  },
  DecorationKind.halloween => {
    'v': _tone(dark, .66, .17, 300),
    'o': _tone(dark, .76, .17, 55),
    'y': _tone(dark, .9, .15, 95),
  },
  DecorationKind.hearts => {
    'r': _tone(dark, .72, .18, 5),
    'd': _tone(dark, .86, .09, 355),
  },
  DecorationKind.party => {
    'b': _tone(dark, .72, .14, 255),
    'y': _tone(dark, .88, .15, 95),
    'p': _tone(dark, .78, .15, 350),
    'w': palette.foreground,
  },
};

/// The item worn by the button, resting on the outline of its shape.
class DecorationPainter extends CustomPainter {
  const DecorationPainter({
    required this.kind,
    required this.shape,
    required this.palette,
    required this.material,
    required this.dark,
    required this.surface,
  });

  final DecorationKind kind;
  final ButtonShape shape;
  final AppPalette palette;
  final bool material, dark;

  /// Hides the ring behind a dotted item.
  final Color surface;

  /// Direction from the center, distance from the outline and tilt.
  static (double, double, double) _seat(ButtonShape shape) => switch (shape) {
    ButtonShape.circle => (36, 4, 38),
    ButtonShape.square => (45, -4, 45),
    ButtonShape.flower => (45, 3, 45),
    ButtonShape.star => (0, -3, 6),
    ButtonShape.heart => (40, 3, 32),
  };

  static (double, double) _ears(ButtonShape shape) => switch (shape) {
    ButtonShape.circle => (34, 26),
    ButtonShape.square => (33, 8),
    ButtonShape.flower => (45, 32),
    ButtonShape.star => (72, 62),
    ButtonShape.heart => (37, 18),
  };

  /// Room a tall item needs above the button.
  static double headroom(DecorationKind? kind, ButtonShape shape) =>
      shape == ButtonShape.star && kind != null && kind != DecorationKind.cat
      ? 34
      : 0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / ShapeGeometry.extent);
    canvas.translate(ShapeGeometry.extent / 2, ShapeGeometry.extent / 2);
    if (kind == DecorationKind.cat) {
      final (angle, tilt) = _ears(shape);
      _place(canvas, -angle, -3, -tilt);
      _place(canvas, angle, -3, tilt);
    } else {
      final (angle, outward, tilt) = _seat(shape);
      final centered = const {
        DecorationKind.sakura,
        DecorationKind.autumn,
        DecorationKind.hearts,
      }.contains(kind);
      _place(
        canvas,
        angle,
        centered ? 0 : outward,
        centered ? tilt * .6 : tilt,
      );
    }
    canvas.restore();
  }

  void _place(Canvas canvas, double angle, double outward, double tilt) {
    final seat = ShapeGeometry.of(shape).edge(angle, outward);
    canvas
      ..save()
      ..translate(seat.dx, seat.dy)
      ..rotate(tilt * math.pi / 180);
    if (kind == DecorationKind.newYear) {
      paintSantaHat(
        canvas,
        material: material,
        surface: surface,
        fur: dark ? palette.foreground : palette.borderStrong,
        outline: dark ? Colors.transparent : palette.borderStrong,
      );
    } else {
      final item = _items[kind]!;
      final space = material
          ? item.box
          : Size(item.rows.first.length.toDouble(), item.rows.length + 0.0);
      final width = material ? item.width : item.dotWidth;
      canvas
        ..scale(width / space.width)
        ..translate(
          -space.width * item.pivot.dx,
          -space.height * item.pivot.dy,
        );
      final colors = _itemColors(kind, palette, dark);
      if (material) {
        _smooth(canvas, colors);
      } else {
        canvas.drawPath(
          dotPicture(item.rows, colors.keys.join(), .95),
          Paint()..color = surface,
        );
        for (final MapEntry(:key, :value) in colors.entries) {
          canvas.drawPath(
            dotPicture(item.rows, key, .44),
            Paint()..color = value,
          );
        }
      }
    }
    canvas.restore();
  }

  void _smooth(Canvas canvas, Map<String, Color> colors) {
    void fill(String key, String path) =>
        canvas.drawPath(parseVector(path), Paint()..color = colors[key]!);
    void band(String key, Rect rect) => canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.shortestSide / 2)),
      Paint()..color = colors[key]!,
    );
    switch (kind) {
      case DecorationKind.newYear:
        break;
      case DecorationKind.cat:
        fill('o', 'M2 40C5 22 13 6 21 2q2-1 4 0c8 4 16 20 19 38Z');
        fill('p', 'M12 40c2-12 6-21 11-25 5 4 9 13 11 25Z');
      case DecorationKind.sakura:
        for (var petal = 0; petal < 5; petal++) {
          canvas
            ..save()
            ..translate(24, 24)
            ..rotate(petal * 2 * math.pi / 5)
            ..translate(-24, -24);
          fill('p', 'M24 24C12 18 13 6 20 2l4 4 4-4c7 4 8 16-4 22Z');
          canvas.restore();
        }
        canvas.drawCircle(
          const Offset(24, 24),
          5,
          Paint()..color = colors['y']!,
        );
      case DecorationKind.autumn:
        fill(
          'a',
          'M24 3l5 10 6-4-1 12 9-4-3 8 6 4-13 8 2 5-11-2-11 2 2-5-13-8 6-4'
              '-3-8 9 4-1-12 6 4Z',
        );
        canvas.drawPath(
          parseVector('M24 16v36M24 32l-9-6M24 32l9-6'),
          Paint()
            ..color = colors['b']!
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round,
        );
      case DecorationKind.halloween:
        fill(
          'v',
          'M20 54C28 36 32 16 46 3c3-2 6 0 5 3-2 6 2 12 5 20 3 9 6 19 8 28Z',
        );
        fill('o', 'M23.5 45h38l2.5 9H20Z');
        canvas.drawRect(
          const Rect.fromLTWH(38.5, 45.5, 8, 8),
          Paint()
            ..color = colors['y']!
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
        band('v', const Rect.fromLTWH(2, 53, 80, 10));
      case DecorationKind.hearts:
        fill(
          'r',
          'M32 20C22 8 10 0 5 3c-5 4-5 30 0 34 5 3 17-5 27-17Z'
              'M32 20C42 8 54 0 59 3c5 4 5 30 0 34-5 3-17-5-27-17Z',
        );
        band('d', const Rect.fromLTWH(25, 12, 14, 16));
      case DecorationKind.party:
        fill('b', 'M24 10q2-3 4 0l20 50H4Z');
        fill('p', 'M19 23l13-3 3 7-19 5ZM12 41l26-7 3 8-32 8Z');
        canvas.drawCircle(
          const Offset(26, 8),
          7,
          Paint()..color = colors['y']!,
        );
        band('w', const Rect.fromLTWH(1, 56, 50, 9));
    }
  }

  @override
  bool shouldRepaint(DecorationPainter old) =>
      old.kind != kind ||
      old.shape != shape ||
      old.palette != palette ||
      old.material != material ||
      old.surface != surface;
}

/// Petals, leaves, bats and other figures over the home screen.
class Flyers extends StatefulWidget {
  const Flyers({super.key, required this.kind});

  final DecorationKind kind;

  @override
  State<Flyers> createState() => _FlyersState();
}

class _FlyersState extends State<Flyers> with SlowClock<Flyers> {
  @override
  Widget build(BuildContext context) {
    if (widget.kind == DecorationKind.newYear) return const Snowfall();
    if (AppMotion.reducedOf(context)) return const SizedBox.shrink();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final material = AppStyle.current.material;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _FlyersPainter(
            seconds: seconds,
            kind: widget.kind,
            material: material,
            colors: decorationColors(
              widget.kind,
              ColorManager.palette(context),
              dark: dark,
              material: material,
            ),
          ),
        ),
      ),
    );
  }
}

class _FlyersPainter extends CustomPainter {
  _FlyersPainter({
    required this.seconds,
    required this.kind,
    required this.material,
    required this.colors,
  }) : super(repaint: seconds);

  final ValueListenable<double> seconds;
  final DecorationKind kind;
  final bool material;
  final List<Color> colors;

  static const _rows = {
    DecorationKind.cat: [
      '..#.#..', '#.#.#.#', '#.....#', '..###..', '.#####.', '.#####.', //
    ],
    DecorationKind.sakura: ['..##', '.###', '####', '###.', '##..'],
    DecorationKind.autumn: [
      '...#...', '.#.#.#.', '.#####.', '#######', '.#####.', '...#...', //
      '...#...',
    ],
    DecorationKind.halloween: [
      '#...#.#...#', '##..###..##', '###########', '.#########.', //
      '..##.#.##..', '.....#.....',
    ],
    DecorationKind.hearts: ['.#.#.', '#####', '#####', '.###.', '..#..'],
    DecorationKind.party: ['##', '##', '##'],
  };

  static final _figures = <(DecorationKind, bool), Path>{};

  /// Centered and one unit wide.
  static Path _figure(
    DecorationKind kind,
    bool material,
  ) => _figures.putIfAbsent((kind, material), () {
    final Path path;
    final Size box;
    if (!material) {
      final rows = _rows[kind]!;
      path = dotPicture(rows, '#', .43);
      box = Size(rows.first.length.toDouble(), rows.length.toDouble());
    } else {
      box = const Size.square(24);
      path = switch (kind) {
        DecorationKind.cat =>
          parseVector(
              'M12 12C16 12 20 16 19 20C18 23 15 21 12 21C9 21 6 23 5 20'
              'C4 16 8 12 12 12Z',
            )
            ..addOval(
              Rect.fromCircle(center: const Offset(3.5, 9.5), radius: 2.3),
            )
            ..addOval(Rect.fromCircle(center: const Offset(8, 5), radius: 2.5))
            ..addOval(Rect.fromCircle(center: const Offset(16, 5), radius: 2.5))
            ..addOval(
              Rect.fromCircle(center: const Offset(20.5, 9.5), radius: 2.3),
            ),
        DecorationKind.sakura => parseVector(
          'M12 2C20 8 20 17 12 22C4 17 4 8 12 2Z',
        ),
        DecorationKind.autumn => parseVector(
          'M12 2C20 6 21 14 13 19v4h-2v-4C3 14 4 6 12 2Z',
        ),
        DecorationKind.halloween => parseVector(
          'M12 9l1.5-3 1.5 3c3-3 6-3 9-1-3 1-4 4-4 7-2-2-4-2-5 0l-3 4-3-4'
          'c-1-2-3-2-5 0 0-3-1-6-4-7 3-2 6-2 9 1l1.5-3Z',
        ),
        DecorationKind.hearts => parseVector(
          'M12 21C4 15 1 11 3 6.5 5 3 10 3 12 7c2-4 7-4 9-.5'
          'C23 11 20 15 12 21Z',
        ),
        _ => parseVector('M8 4h8v14H8Z'),
      };
    }
    return path.transform(
      (Matrix4.identity()
            ..scaleByDouble(1 / box.width, 1 / box.width, 1, 1)
            ..translateByDouble(-box.width / 2, -box.height / 2, 0, 1))
          .storage,
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    final figure = _figure(kind, material);
    final count = size.width > 600 ? 18 : 11;
    for (var i = 0; i < count; i++) {
      final period = (12 + i * 7 % 9) * math.max(1, size.height / 840);
      final share = (seconds.value + i * 4.7) % period / period;
      final p = (i * 61.803 + 9) % 100 / 100, q = (i + .5) * 75.488 % 100 / 100;
      final sway = math.sin(share * math.pi) * (i % 5 - 2) * 24;
      var alpha = .5, turn = 0.0, scale = 1.0;
      Offset at;
      switch (kind) {
        case DecorationKind.cat:
          // Prints appear, stay a while and fade.
          alpha = share < .12
              ? share / .12
              : share < .4
              ? 1
              : math.max(0, (.6 - share) / .2);
          alpha *= .45;
          turn = math.pi / 9;
          at = Offset(p * size.width, q * size.height);
        case DecorationKind.halloween:
          at = Offset(
            share * (size.width + 120) - 60,
            q * size.height + math.sin(share * 4 * math.pi) * 24,
          );
        case DecorationKind.hearts:
          scale = 1 + .15 * math.sin(share * math.pi);
          at = Offset(
            p * size.width + sway,
            size.height + 40 - share * (size.height + 80),
          );
        default:
          turn = share * 2 * math.pi;
          at = Offset(p * size.width + sway, share * (size.height + 80) - 40);
      }
      final width = switch (kind) {
        DecorationKind.party => 8.0,
        DecorationKind.halloween => 36.0,
        DecorationKind.cat => 22.0,
        _ => 18.0 + i % 3 * 4,
      };
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(turn)
        ..scale(width * scale)
        ..drawPath(
          figure,
          Paint()
            ..color = colors[i % colors.length].withValues(
              alpha: alpha.clamp(0.0, 1.0),
            ),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_FlyersPainter old) =>
      old.kind != kind ||
      old.material != material ||
      !listEquals(old.colors, colors);
}

/// Party flags along the top of the home screen.
class PartyFlags extends StatelessWidget {
  const PartyFlags({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    return IgnorePointer(
      child: CustomPaint(
        size: const Size(double.infinity, Garland.height),
        painter: _FlagsPainter(
          wire: palette.mutedForeground,
          colors: decorationColors(
            DecorationKind.party,
            palette,
            dark: Theme.of(context).brightness == Brightness.dark,
            material: true,
          ),
        ),
      ),
    );
  }
}

class _FlagsPainter extends CustomPainter {
  const _FlagsPainter({required this.wire, required this.colors});

  final Color wire;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    double line(double share) => 4 + 24 * share * (1 - share);
    canvas.drawPath(
      Path()
        ..moveTo(0, 4)
        ..quadraticBezierTo(size.width / 2, 16, size.width, 4),
      Paint()
        ..color = wire
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    final count = math.max(8, size.width ~/ 39);
    for (var i = 0; i < count; i++) {
      final share = (i + .5) / count;
      final x = share * size.width, y = line(share);
      canvas.drawPath(
        Path()..addPolygon([
          Offset(x - 11, y),
          Offset(x + 11, y),
          Offset(x, y + 20),
        ], true),
        Paint()..color = colors[i % colors.length],
      );
    }
  }

  @override
  bool shouldRepaint(_FlagsPainter old) =>
      old.wire != wire || !listEquals(old.colors, colors);
}
