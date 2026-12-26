import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/style.dart';

export 'package:onexray/pages/connect/connect_button.dart'
    show HomeConnectButton;

/// Calls [onSecond] while the widget is on a visible page and [ticking].
mixin SecondTicker<T extends StatefulWidget> on State<T> {
  Timer? _timer;

  bool get ticking;
  void onSecond();

  void syncTicker() {
    if (!ticking || !TickerMode.valuesOf(context).enabled) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => onSecond());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncTicker();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncTicker();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Session time in large dots; dim zeros while there is no session.
class SessionClock extends StatefulWidget {
  const SessionClock({
    super.key,
    required this.startedAt,
    required this.semanticsLabel,
    required this.fontSize,
  });

  final DateTime? startedAt;
  final String semanticsLabel;
  final double fontSize;

  @override
  State<SessionClock> createState() => _SessionClockState();
}

class _SessionClockState extends State<SessionClock>
    with SecondTicker<SessionClock> {
  @override
  bool get ticking => widget.startedAt != null;

  @override
  void onSecond() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    final started = widget.startedAt;
    final elapsed = started == null
        ? Duration.zero
        : DateTime.now().difference(started);
    final seconds = math.max(0, elapsed.inSeconds);
    final value = [
      seconds ~/ 3600,
      seconds ~/ 60 % 60,
      seconds % 60,
    ].map((part) => '$part'.padLeft(2, '0')).join(':');
    return Semantics(
      label: widget.semanticsLabel,
      value: started == null ? null : value,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          value,
          maxLines: 1,
          textDirection: TextDirection.ltr,
          textScaler: TextScaler.noScaling,
          style: AppTypography.homeClock.copyWith(
            fontSize: widget.fontSize,
            color: started == null ? palette.borderStrong : palette.foreground,
          ),
        ),
      ),
    );
  }
}

/// Recent speed as columns of dots, or a smooth line in Material You. The newest
/// sample is on the right.
class DotChart extends StatelessWidget {
  const DotChart({super.key, required this.samples});

  static const columns = 20;
  static const rows = 7;

  /// Idle chatter must not look like a full-speed transfer.
  static const _minimumPeak = 64 * 1024;

  /// Bytes per second.
  final List<int> samples;

  /// Lit dots per column, left to right.
  static List<int> levels(List<int> samples) => [
    for (final value in fractions(samples)) (value * rows).ceil(),
  ];

  /// Each column's share of the recent peak, left to right.
  static List<double> fractions(List<int> samples) {
    final recent = samples.length > columns
        ? samples.sublist(samples.length - columns)
        : samples;
    final peak = recent.fold(_minimumPeak, math.max);
    return [
      for (var index = recent.length; index < columns; index++) 0,
      for (final sample in recent) math.max(0, sample) / peak,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: columns / rows,
        child: CustomPaint(
          painter: AppStyle.current.material
              ? _LinePainter(values: fractions(samples), color: palette.primary)
              : _DotGridPainter(
                  columns: columns,
                  rows: rows,
                  lit: (x, y, levels) => rows - y <= levels[x],
                  levels: levels(samples),
                  on: palette.primary,
                  off: palette.border,
                ),
        ),
      ),
    );
  }
}

/// A single row of dots lit up to [value], or a rounded bar in Material You.
class DotProgress extends StatelessWidget {
  const DotProgress({
    super.key,
    required this.value,
    required this.semanticsLabel,
    this.warning = false,
  });

  /// Keeps the dots evenly dense from a phone card to a wide window.
  static const _pitch = 9.0;

  final double value;
  final String semanticsLabel;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    return Semantics(
      label: semanticsLabel,
      value: '${(value * 100).round()}%',
      child: SizedBox(
        height: 8,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (AppStyle.current.material) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: value.clamp(0, 1).toDouble(),
                  minHeight: 8,
                  color: warning ? palette.restarting : palette.primary,
                  backgroundColor: palette.borderStrong,
                ),
              );
            }
            final dots = math.max(1, constraints.maxWidth ~/ _pitch);
            return CustomPaint(
              painter: _DotGridPainter(
                columns: dots,
                rows: 1,
                lit: (x, _, levels) => x < levels.single,
                levels: [value <= 0 ? 0 : (value * dots).ceil()],
                on: warning ? palette.restarting : palette.primary,
                off: palette.borderStrong,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 1.5;
    final step = size.width / (values.length - 1);
    Offset at(int index) => Offset(
      index * step,
      size.height - inset - values[index] * (size.height - 2 * inset),
    );
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var index = 1; index < values.length; index++) {
      final from = at(index - 1), to = at(index);
      final middle = (from.dx + to.dx) / 2;
      line.cubicTo(middle, from.dy, middle, to.dy, to.dx, to.dy);
    }
    canvas
      ..drawPath(
        Path.from(line)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close(),
        Paint()..color = color.withValues(alpha: .18),
      )
      ..drawPath(
        line,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.color != color || !listEquals(old.values, values);
}

class _DotGridPainter extends CustomPainter {
  const _DotGridPainter({
    required this.columns,
    required this.rows,
    required this.lit,
    required this.levels,
    required this.on,
    required this.off,
  });

  final int columns, rows;
  final bool Function(int x, int y, List<int> levels) lit;
  final List<int> levels;
  final Color on, off;

  @override
  void paint(Canvas canvas, Size size) {
    final stepX = size.width / columns;
    final stepY = size.height / rows;
    final radius = math.min(stepX, stepY) * .36;
    final paint = Paint();
    for (var x = 0; x < columns; x++) {
      for (var y = 0; y < rows; y++) {
        paint.color = lit(x, y, levels) ? on : off;
        canvas.drawCircle(
          Offset((x + .5) * stepX, (y + .5) * stepY),
          radius,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DotGridPainter old) =>
      old.on != on ||
      old.off != off ||
      old.columns != columns ||
      !_same(old.levels, levels);

  static bool _same(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }
}
