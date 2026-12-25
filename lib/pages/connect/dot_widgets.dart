import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/motion.dart';

/// The round primary action inside a ring of dots. It only presents state; the
/// caller owns the phase.
class HomeConnectButton extends StatefulWidget {
  const HomeConnectButton({
    super.key,
    required this.label,
    required this.connected,
    required this.failed,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final bool connected, failed, busy;
  final VoidCallback? onPressed;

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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(HomeConnectButton oldWidget) {
    super.didUpdateWidget(oldWidget);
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    return SizedBox.square(
      dimension: HomeConnectButton.diameter,
      child: CustomPaint(
        painter: _RingPainter(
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
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) =>
                    states.contains(WidgetState.hovered) ||
                        states.contains(WidgetState.pressed)
                    ? palette.accent
                    : Colors.transparent,
              ),
              foregroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? palette.mutedForeground
                    : palette.foreground,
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
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(widget.label, maxLines: 1),
            ),
          ),
        ),
      ),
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

/// A column chart on a fixed dot grid. The newest sample is on the right.
class DotChart extends StatelessWidget {
  const DotChart({super.key, required this.samples});

  static const columns = 20;
  static const rows = 7;

  /// Idle chatter must not look like a full-speed transfer.
  static const _minimumPeak = 64 * 1024;

  /// Bytes per second.
  final List<int> samples;

  /// Lit dots per column, left to right.
  static List<int> levels(List<int> samples) {
    final recent = samples.length > columns
        ? samples.sublist(samples.length - columns)
        : samples;
    final peak = recent.fold(_minimumPeak, math.max);
    return [
      for (var index = recent.length; index < columns; index++) 0,
      for (final sample in recent)
        sample <= 0 ? 0 : (sample / peak * rows).ceil(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: columns / rows,
        child: CustomPaint(
          painter: _DotGridPainter(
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

/// A single row of dots, lit up to [value].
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
