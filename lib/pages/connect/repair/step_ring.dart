import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/connect/new_year.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/motion.dart';
import 'package:onexray/pages/theme/oklch.dart';
import 'package:onexray/pages/theme/shapes.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/shared/event_bus/look.dart';

enum RingPart { waiting, running, done, failed }

/// The home ring split into one arc per step. A [celebrate] ring bursts once
/// when it first becomes complete.
class StepRing extends StatefulWidget {
  const StepRing({
    super.key,
    required this.parts,
    required this.child,
    this.celebrate = false,
    this.extent = 148,
  });

  final List<RingPart> parts;
  final Widget child;
  final bool celebrate;
  final double extent;

  @override
  State<StepRing> createState() => _StepRingState();
}

class _StepRingState extends State<StepRing> with TickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  bool _celebrated = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(StepRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final still = AppMotion.reducedOf(context);
    if (widget.parts.contains(RingPart.running) && !still) {
      if (!_pulse.isAnimating) _pulse.repeat();
    } else {
      _pulse
        ..stop()
        ..value = 0;
    }
    if (widget.celebrate && !_celebrated && !still) _burst.forward(from: 0);
    _celebrated = widget.celebrate;
  }

  @override
  void dispose() {
    _pulse.dispose();
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    final material = AppStyle.current.material;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: widget.extent,
        child: CustomPaint(
          foregroundPainter: BurstPainter(
            progress: _burst,
            shape: ButtonShape.circle,
            colors: [palette.primary],
          ),
          painter: _StepRingPainter(
            pulse: _pulse,
            parts: widget.parts,
            material: material,
            off: palette.borderStrong,
            on: palette.primary,
            failed: material ? oklch(.64, .2, 25) : palette.restarting,
          ),
          child: Center(child: widget.child),
        ),
      ),
    );
  }
}

class _StepRingPainter extends CustomPainter {
  _StepRingPainter({
    required this.pulse,
    required this.parts,
    required this.material,
    required this.off,
    required this.on,
    required this.failed,
  }) : super(repaint: pulse);

  final Animation<double> pulse;
  final List<RingPart> parts;
  final bool material;
  final Color off, on, failed;

  Color _color(RingPart part) => switch (part) {
    RingPart.waiting => off,
    RingPart.done => on,
    RingPart.failed => failed,
    RingPart.running => Color.lerp(
      off,
      on,
      .2 + .8 * (.5 - .5 * math.cos(pulse.value * 2 * math.pi)),
    )!,
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.shortestSide / ShapeGeometry.extent);
    final paint = Paint();
    if (material) {
      const radius = 102.0, gap = .12;
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round;
      final sweep = 2 * math.pi / parts.length;
      for (final (index, part) in parts.indexed) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: radius),
          -math.pi / 2 + index * sweep + gap,
          sweep - gap * 2,
          false,
          paint..color = _color(part),
        );
      }
    } else {
      final dots = ShapeGeometry.of(ButtonShape.circle).dots;
      for (final (index, dot) in dots.indexed) {
        final part = parts[index * parts.length ~/ dots.length];
        canvas.drawCircle(dot, 5.4, paint..color = _color(part));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StepRingPainter old) =>
      !listEquals(old.parts, parts) ||
      old.material != material ||
      old.on != on ||
      old.off != off ||
      old.failed != failed;
}
