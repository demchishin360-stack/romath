import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/style.dart';

/// The fine dot grid behind every page, plain in Material You. It is opaque, so a page can slide over
/// another one during a transition.
class DotBackground extends StatelessWidget {
  const DotBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _DotGridPainter(
                background: palette.background,
                dot: AppStyle.current.material ? null : palette.border,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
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

class _DotGridPainter extends CustomPainter {
  const _DotGridPainter({required this.background, required this.dot});

  static const _step = 14.0;

  final Color background;
  final Color? dot;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final dot = this.dot;
    if (dot == null) return;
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

  @override
  bool shouldRepaint(_DotGridPainter old) =>
      old.background != background || old.dot != dot;
}
