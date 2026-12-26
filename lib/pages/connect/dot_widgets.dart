import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/connect/new_year.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/motion.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// The round primary action inside a ring: dots, or a smooth progress arc in
/// Material You. It only presents state; the
/// caller owns the phase.
class HomeConnectButton extends StatefulWidget {
  const HomeConnectButton({
    super.key,
    required this.label,
    required this.connected,
    required this.failed,
    required this.busy,
    required this.onPressed,
    this.festive = false,
    this.surface = Colors.transparent,
  });

  final String label;
  final bool connected, failed, busy;
  final VoidCallback? onPressed;

  /// Wears the hat and throws sparks when the connection succeeds.
  final bool festive;

  /// The color behind the button.
  final Color surface;

  static const diameter = 216.0;

  @override
  State<HomeConnectButton> createState() => _HomeConnectButtonState();
}

class _HomeConnectButtonState extends State<HomeConnectButton>
    with TickerProviderStateMixin {
  static const _buttonInset = 18.0;

  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1320),
  );
  late final _fill = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
    value: widget.connected ? 1 : 0,
  );
  late final _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(HomeConnectButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.festive &&
        widget.connected &&
        !oldWidget.connected &&
        !AppMotion.reducedOf(context)) {
      _burst.forward(from: 0);
    }
    _sync();
  }

  void _sync() {
    final still = AppMotion.reducedOf(context);
    if (widget.busy && !still) {
      if (!_spin.isAnimating) _spin.repeat();
    } else {
      _spin
        ..stop()
        ..value = 0;
    }
    if (!widget.connected) {
      _fill.value = 0;
    } else if (still) {
      _fill.value = 1;
    } else if (_fill.value < 1 && !_fill.isAnimating) {
      _fill.forward();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _fill.dispose();
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    final material = AppStyle.current.material;
    final fill = !material
        ? null
        : widget.connected
        ? palette.primarySolid
        : palette.selectedSurface;
    final content = !material
        ? palette.foreground
        : widget.connected
        ? palette.primaryForeground
        : palette.accentForeground;
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(widget.label, maxLines: 1),
    );
    final button = SizedBox.square(
      dimension: HomeConnectButton.diameter,
      child: CustomPaint(
        painter: material
            ? _ArcPainter(
                spin: _spin,
                fill: _fill,
                busy: widget.busy,
                off: widget.failed ? palette.destructive : palette.borderStrong,
                on: palette.primary,
              )
            : _RingPainter(
                spin: _spin,
                fill: _fill,
                busy: widget.busy,
                off: widget.failed ? palette.destructive : palette.borderStrong,
                on: palette.foreground,
                accent: palette.restarting,
              ),
        child: Padding(
          padding: const EdgeInsets.all(_buttonInset),
          child: FilledButton(
            onPressed: widget.onPressed,
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.resolveWith((states) {
                final active =
                    states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.pressed);
                if (fill == null) {
                  return active ? palette.accent : Colors.transparent;
                }
                return active
                    ? Color.alphaBlend(content.withValues(alpha: .1), fill)
                    : fill;
              }),
              foregroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? material
                          ? content.withValues(alpha: .6)
                          : palette.mutedForeground
                    : content,
              ),
              shape: WidgetStateProperty.resolveWith(
                (states) => CircleBorder(
                  side: states.contains(WidgetState.focused)
                      ? BorderSide(color: palette.foreground, width: 2)
                      : BorderSide.none,
                ),
              ),
              padding: const WidgetStatePropertyAll(EdgeInsets.all(12)),
              elevation: const WidgetStatePropertyAll(0),
              textStyle: WidgetStatePropertyAll(AppTypography.homeAction),
            ),
            child: material
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [const Icon(LucideIcons.power, size: 42), label],
                  )
                : label,
          ),
        ),
      ),
    );
    final hat = SantaHat.offset();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        button,
        if (widget.festive) ...[
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: BurstPainter(
                  progress: _burst,
                  palette: palette,
                  dark: Theme.of(context).brightness == Brightness.dark,
                ),
              ),
            ),
          ),
          Positioned(
            left: hat.dx,
            top: hat.dy,
            child: IgnorePointer(child: SantaHat(surface: widget.surface)),
          ),
        ],
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.spin,
    required this.fill,
    required this.busy,
    required this.off,
    required this.on,
    required this.accent,
  }) : super(repaint: Listenable.merge([spin, fill]));

  static const _dots = 44;
  static const _tail = 10;
  static const _radius = 4.6;

  final Animation<double> spin, fill;
  final bool busy;
  final Color off, on, accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final distance = size.shortestSide / 2 - _radius - 2;
    final head = spin.value * _dots;
    final paint = Paint();
    for (var index = 0; index < _dots; index++) {
      if (busy) {
        final behind = (head - index) % _dots;
        paint.color = behind < _tail
            ? Color.lerp(accent, off, behind / _tail)!
            : off;
      } else {
        paint.color = index < fill.value * _dots ? on : off;
      }
      final angle = index / _dots * 2 * math.pi - math.pi / 2;
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * distance,
        _radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.busy != busy ||
      old.off != off ||
      old.on != on ||
      old.accent != accent;
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.spin,
    required this.fill,
    required this.busy,
    required this.off,
    required this.on,
  }) : super(repaint: Listenable.merge([spin, fill]));

  static const _stroke = 8.0;

  final Animation<double> spin, fill;
  final bool busy;
  final Color off, on;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2 + 1);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..color = off;
    canvas.drawOval(rect, paint);
    const turn = 2 * math.pi;
    final sweep = busy ? turn * .26 : turn * fill.value;
    if (sweep == 0) return;
    canvas.drawArc(
      rect,
      (busy ? spin.value * turn : 0) - math.pi / 2,
      sweep,
      false,
      paint..color = on,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.busy != busy || old.off != off || old.on != on;
}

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
                  on: palette.foreground,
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
                on: warning ? palette.restarting : palette.foreground,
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
