import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/tools/new_year.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/dot_widgets.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/motion.dart';
import 'package:onexray/pages/theme/shapes.dart';
import 'package:onexray/pages/theme/slow_clock.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/shared/event_bus/look.dart';

const festiveRed = Color(0xFFE5252C);
const _bulbHues = [25.0, 45.0, 140.0, 215.0, 290.0];

Color _bulbColor(AppPalette palette, bool dark, int index) =>
    AppStyle.current.material
    ? HSLColor.fromAHSL(
        1,
        _bulbHues[index % _bulbHues.length],
        .75,
        dark ? .68 : .48,
      ).toColor()
    : index.isOdd
    ? festiveRed
    : palette.foreground;

enum GarlandState { off, running, on }

/// Lights along the top of the home screen. They follow the connection: dim,
/// blinking fast, then twinkling.
class Garland extends StatefulWidget {
  const Garland({super.key, required this.state});

  final GarlandState state;

  static const height = 36.0;

  @override
  State<Garland> createState() => _GarlandState();
}

class _GarlandState extends State<Garland> with SlowClock<Garland> {
  @override
  bool get moving => widget.state != GarlandState.off;

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: const Size(double.infinity, Garland.height),
          painter: _GarlandPainter(
            seconds: seconds,
            state: widget.state,
            still: AppMotion.reducedOf(context),
            wire: palette.mutedForeground,
            bulbs: [for (var i = 0; i < 10; i++) _bulbColor(palette, dark, i)],
            material: AppStyle.current.material,
          ),
        ),
      ),
    );
  }
}

class _GarlandPainter extends CustomPainter {
  _GarlandPainter({
    required this.seconds,
    required this.state,
    required this.still,
    required this.wire,
    required this.bulbs,
    required this.material,
  }) : super(repaint: seconds);

  static const _perSwag = 5;
  static const _sag = 13.0;

  final ValueListenable<double> seconds;
  final GarlandState state;
  final bool still, material;
  final Color wire;
  final List<Color> bulbs;

  double _light(int index) {
    if (state == GarlandState.off) return .28;
    if (still) return 1;
    final fast = state == GarlandState.running;
    final phase = fast
        ? seconds.value / .8 - index % _perSwag / _perSwag
        : seconds.value / 2.4 + index * .29;
    return .675 + .325 * math.cos(phase * 2 * math.pi);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final swags = math.max(3, (size.width / 125).round());
    final width = size.width / swags;
    double wireY(double share) => 2 + 4 * _sag * share * (1 - share);
    final line = Paint()..color = wire;
    for (var swag = 0; swag < swags; swag++) {
      if (material) {
        canvas.drawPath(
          Path()
            ..moveTo(swag * width, 2)
            ..quadraticBezierTo(
              (swag + .5) * width,
              2 + 2 * _sag,
              (swag + 1) * width,
              2,
            ),
          Paint()
            ..color = wire
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      } else {
        final dots = (width / 5).round();
        for (var dot = 0; dot < dots; dot++) {
          canvas.drawCircle(
            Offset((swag + dot / dots) * width, wireY(dot / dots)),
            1,
            line,
          );
        }
      }
      for (var slot = 0; slot < _perSwag; slot++) {
        final share = (slot + .5) / _perSwag;
        final index = swag * _perSwag + slot;
        final top = Offset((swag + share) * width, wireY(share));
        final paint = Paint()
          ..color = bulbs[index % bulbs.length].withValues(
            alpha: _light(index),
          );
        if (material) {
          canvas
            ..drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(top.dx - 2, top.dy, 4, 4),
                const Radius.circular(1),
              ),
              line,
            )
            ..drawPath(
              Path()
                ..moveTo(top.dx, top.dy + 3)
                ..relativeCubicTo(5, 3, 6, 11, 0, 15)
                ..relativeCubicTo(-6, -4, -5, -12, 0, -15),
              paint,
            );
        } else {
          for (final (x, y) in const [
            (0.0, 0.0), (-4.0, 4.0), (0.0, 4.0), (4.0, 4.0), //
            (-4.0, 8.0), (0.0, 8.0), (4.0, 8.0), (0.0, 12.0),
          ]) {
            canvas.drawCircle(top + Offset(x, y + 5), 1.7, paint);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(_GarlandPainter old) =>
      old.state != state ||
      old.still != still ||
      old.wire != wire ||
      old.material != material ||
      !listEquals(old.bulbs, bulbs);
}

/// A few faint flakes over the home screen; hidden with reduced motion.
class Snowfall extends StatefulWidget {
  const Snowfall({super.key});

  @override
  State<Snowfall> createState() => _SnowfallState();
}

class _SnowfallState extends State<Snowfall> with SlowClock<Snowfall> {
  @override
  Widget build(BuildContext context) {
    if (AppMotion.reducedOf(context)) return const SizedBox.shrink();
    final palette = ColorManager.palette(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _SnowPainter(
            seconds: seconds,
            // White flakes would vanish on light cards.
            color: (dark ? palette.foreground : palette.mutedForeground)
                .withValues(alpha: .5),
            material: AppStyle.current.material,
          ),
        ),
      ),
    );
  }
}

class _SnowPainter extends CustomPainter {
  _SnowPainter({
    required this.seconds,
    required this.color,
    required this.material,
  }) : super(repaint: seconds);

  final ValueListenable<double> seconds;
  final Color color;
  final bool material;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final count = size.width > 600 ? 26 : 16;
    final travel = size.height + 28;
    for (var i = 0; i < count; i++) {
      final period = (14 + i * 7 % 11) * travel / 840;
      final share = (seconds.value + i * 5.3) % period / period;
      var y = share * travel;
      // Matrix flakes drop by half a grid cell at a time.
      if (!material) y = (y / 7).floorToDouble() * 7;
      final drift = material ? share * (i % 5 - 2) * 14 : 0;
      canvas.drawCircle(
        Offset((i * 37 + 11) % 100 / 100 * size.width + drift, y - 14),
        1 + i % 3 * .5,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) =>
      old.color != color || old.material != material;
}

/// Days, hours, minutes and seconds to the local New Year, then a greeting.
class NewYearCountdown extends StatefulWidget {
  const NewYearCountdown({super.key});

  @override
  State<NewYearCountdown> createState() => _NewYearCountdownState();
}

class _NewYearCountdownState extends State<NewYearCountdown>
    with SecondTicker<NewYearCountdown> {
  @override
  bool get ticking => true;

  @override
  void onSecond() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final caption = AppTypography.mobileNavigationLabel.copyWith(
      color: palette.mutedForeground,
      height: 1.2,
    );
    final left = NewYear.remaining(NewYear.now());
    String two(int value) => '$value'.padLeft(2, '0');
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 8, end: 16),
      child: MediaQuery.withClampedTextScaling(
        // The toolbar has a fixed height.
        maxScaleFactor: 1.2,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 3,
          children: left == null
              ? [Text(l.newYearGreeting, style: caption)]
              : [
                  Text(l.newYearUntil, style: caption),
                  Text(
                    [
                      if (left.inDays > 0) l.newYearDays(left.inDays),
                      l.newYearTime(
                        two(left.inHours % 24),
                        two(left.inMinutes % 60),
                        two(left.inSeconds % 60),
                      ),
                    ].join(' '),
                    style: AppTypography.supporting.copyWith(
                      color: palette.foreground,
                      height: 1.2,
                      fontFeatures: AppStyle.current.material
                          ? const [FontFeature.tabularFigures()]
                          : null,
                    ),
                  ),
                ],
        ),
      ),
    );
  }
}

/// Draws the hat with its brim at the origin of [canvas].
void paintSantaHat(
  Canvas canvas, {
  required bool material,
  required Color surface,
  required Color fur,
  required Color outline,
}) {
  final width = material ? 92.0 : 78.0;
  final size = Size(width, width * (material ? 84 / 120 : 11 / 17));
  canvas
    ..save()
    ..translate(-size.width * .42, -size.height * .78);
  if (material) {
    _SmoothHatPainter(outline: outline).paint(canvas, size);
  } else {
    _DotHatPainter(surface: surface, fur: fur).paint(canvas, size);
  }
  canvas.restore();
}

const _hatRows = [
  '......rrrr.......', '....rrrrrrrr.....', '...rrrrrrrrrrr...', //
  '..rrrrrrrr.rrrr..', '..rrrrrrrr...rr..', '.rrrrrrrrrr.wwww.',
  '.rrrrrrrrrr.wwww.', '.rrrrrrrrrr.wwww.', 'wwwwwwwwwwww.ww..',
  'wwwwwwwwwwwww....', 'wwwwwwwwwwwww....',
];

class _DotHatPainter extends CustomPainter {
  const _DotHatPainter({required this.surface, required this.fur});

  final Color surface, fur;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _hatRows.first.length;
    void dots(double radius, Color? Function(String cell) color) {
      for (final (y, row) in _hatRows.indexed) {
        for (var x = 0; x < row.length; x++) {
          final fill = row[x] == '.' ? null : color(row[x]);
          if (fill == null) continue;
          canvas.drawCircle(
            Offset((x + .5) * cell, (y + .5) * cell),
            radius * cell,
            Paint()..color = fill,
          );
        }
      }
    }

    dots(.95, (_) => surface);
    dots(.44, (value) => value == 'r' ? festiveRed : fur);
  }

  @override
  bool shouldRepaint(_DotHatPainter old) =>
      old.surface != surface || old.fur != fur;
}

class _SmoothHatPainter extends CustomPainter {
  const _SmoothHatPainter({required this.outline});

  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    final band = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4, 58, 96, 22),
      const Radius.circular(11),
    );
    const ball = Offset(108, 55);
    final fur = Paint()..color = const Color(0xFFF7F7F7);
    final edge = Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas
      ..drawPath(
        Path()
          ..moveTo(12, 64)
          ..cubicTo(16, 30, 38, 6, 66, 6)
          ..cubicTo(92, 6, 106, 26, 108, 52)
          ..cubicTo(100, 40, 92, 34, 83, 33)
          ..cubicTo(91, 44, 93, 54, 93, 64)
          ..close(),
        Paint()..color = festiveRed,
      )
      ..drawPath(
        Path()
          ..moveTo(83, 33)
          ..cubicTo(75, 23, 65, 19, 55, 20)
          ..cubicTo(67, 28, 73, 44, 73, 64)
          ..lineTo(93, 64)
          ..cubicTo(93, 54, 91, 44, 83, 33)
          ..close(),
        Paint()..color = Colors.black.withValues(alpha: .16),
      )
      ..drawRRect(band, fur)
      ..drawRRect(band, edge)
      ..drawCircle(ball, 11, fur)
      ..drawCircle(ball, 11, edge);
  }

  @override
  bool shouldRepaint(_SmoothHatPainter old) => old.outline != outline;
}

/// Sparks that leave the outline once when the connection succeeds.
class BurstPainter extends CustomPainter {
  BurstPainter({
    required this.progress,
    required this.shape,
    required this.colors,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final ButtonShape shape;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (!progress.isAnimating) return;
    final value = progress.value;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / ShapeGeometry.extent);
    final alpha = value < .6 ? 1.0 : (1 - value) / .4;
    for (final (i, dot) in ShapeGeometry.of(shape).dots.indexed) {
      final reach =
          const [22, 40, 58][i % 3] * Curves.easeOutCubic.transform(value);
      canvas.drawCircle(
        dot * (1 + reach / dot.distance),
        i % 3 == 0 ? 3.8 : 2.6,
        Paint()..color = colors[i % colors.length].withValues(alpha: alpha),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BurstPainter old) =>
      old.shape != shape || !listEquals(old.colors, colors);
}
