import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/slow_clock.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/shared/event_bus/look.dart';

/// The living backdrop behind every page: a fine dot grid by default. It is
/// opaque, so a page can slide over another one during a transition.
class DotBackground extends StatelessWidget {
  const DotBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      const Positioned.fill(child: RepaintBoundary(child: LookBackdrop())),
      child,
    ],
  );
}

/// Paints one [LookBackground]; previews pass another [style].
class LookBackdrop extends StatefulWidget {
  const LookBackdrop({super.key, this.style, this.still = false});

  final AppStyle? style;
  final bool still;

  @override
  State<LookBackdrop> createState() => _LookBackdropState();
}

class _LookBackdropState extends State<LookBackdrop>
    with SlowClock<LookBackdrop> {
  AppStyle get _style => widget.style ?? AppStyle.current;

  @override
  bool get moving =>
      !widget.still &&
      const {
        LookBackground.stars,
        LookBackground.waves,
      }.contains(_style.background);

  @override
  Widget build(BuildContext context) {
    final style = _style;
    final palette = AppPalette.of(style, Theme.of(context).brightness);
    return CustomPaint(
      painter: _BackdropPainter(
        seconds: seconds,
        kind: style.background,
        material: style.material,
        background: palette.background,
        dot: palette.border,
        tone: palette.primary,
      ),
    );
  }
}

/// The still picture of [LookBackdrop].
void paintLookBackdrop(
  Canvas canvas,
  Size size,
  AppStyle style,
  Brightness brightness,
) {
  final palette = AppPalette.of(style, brightness);
  _BackdropPainter(
    seconds: const AlwaysStoppedAnimation(0),
    kind: style.background,
    material: style.material,
    background: palette.background,
    dot: palette.border,
    tone: palette.primary,
  ).paint(canvas, size);
}

/// A routed page whose Scaffold and app bar let the grid show through.
class DotPage extends StatelessWidget {
  const DotPage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DotBackground(
      child: Theme(
        data: theme.copyWith(
          scaffoldBackgroundColor: Colors.transparent,
          appBarTheme: theme.appBarTheme.copyWith(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            // AppBar would otherwise infer dark content from transparent black.
            systemOverlayStyle: theme.brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
          ),
        ),
        child: child,
      ),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter({
    required this.seconds,
    required this.kind,
    required this.material,
    required this.background,
    required this.dot,
    required this.tone,
  }) : super(repaint: seconds);

  static const _step = 14.0;

  final ValueListenable<double> seconds;
  final LookBackground kind;
  final bool material;
  final Color background, dot, tone;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(area)
      ..drawRect(area, Paint()..color = background);
    switch (kind) {
      case LookBackground.plain:
        break;
      case LookBackground.dots:
        _grid(canvas, size);
      case LookBackground.stars:
        _stars(canvas, size);
      case LookBackground.waves:
        _waves(canvas, size);
      case LookBackground.glow:
        _glow(canvas, area);
    }
    canvas.restore();
  }

  void _grid(Canvas canvas, Size size) {
    final columns = (size.width / _step).ceil();
    final rows = (size.height / _step).ceil();
    final points = Float32List(columns * rows * 2);
    var index = 0;
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < columns; x++) {
        points[index++] = (x + .5) * _step;
        points[index++] = (y + .5) * _step;
      }
    }
    canvas.drawRawPoints(
      PointMode.points,
      points,
      Paint()
        ..color = dot
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  void _stars(Canvas canvas, Size size) {
    final count = (size.width * size.height / 7000).round().clamp(10, 90);
    for (var i = 0; i < count; i++) {
      final light =
          .435 + .315 * math.cos((seconds.value + i * 1.7) / 4 * 2 * math.pi);
      canvas.drawCircle(
        Offset(
          (i * 61.803 + 7) % 100 / 100 * size.width,
          (i + .5) * 75.488 % 100 / 100 * size.height,
        ),
        1 + i % 3 * .5,
        Paint()..color = tone.withValues(alpha: light),
      );
    }
  }

  void _waves(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = tone.withValues(alpha: .2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = material ? 3 : 4
      ..strokeCap = StrokeCap.round;
    final length = math.max(120.0, math.min(size.width, 520)) / 2;
    for (var line = 0; line < 6; line++) {
      final phase = seconds.value / (14 + line * 3) * 4 * math.pi + line;
      final height = math.min(18.0 + line * 4, size.height * .06);
      final middle = size.height * (.1 + line * .17);
      double at(double x) =>
          middle + height * math.sin(x / length * 2 * math.pi + phase);
      if (material) {
        final path = Path()..moveTo(0, at(0));
        for (var x = 8.0; x <= size.width + 8; x += 8) {
          path.lineTo(x, at(x));
        }
        canvas.drawPath(path, paint);
      } else {
        canvas.drawPoints(PointMode.points, [
          for (var x = 5.0; x < size.width; x += 10) Offset(x, at(x)),
        ], paint);
      }
    }
  }

  void _glow(Canvas canvas, Rect area) {
    void light(Alignment center, double alpha, double radius) =>
        canvas.drawRect(
          area,
          Paint()
            ..shader = RadialGradient(
              center: center,
              radius: radius,
              colors: [
                tone.withValues(alpha: alpha),
                tone.withValues(alpha: 0),
              ],
            ).createShader(area),
        );
    light(const Alignment(0, -.52), .4, .95);
    light(const Alignment(.8, .9), .22, .7);
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.kind != kind ||
      old.material != material ||
      old.background != background ||
      old.dot != dot ||
      old.tone != tone;
}
