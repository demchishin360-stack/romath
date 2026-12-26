import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/connect/decorations.dart';
import 'package:onexray/pages/connect/dot_widgets.dart' show SecondTicker;
import 'package:onexray/pages/connect/new_year.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/motion.dart';
import 'package:onexray/pages/theme/oklch.dart';
import 'package:onexray/pages/theme/shapes.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/shared/event_bus/look.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// The primary action inside the chosen outline. It only presents state; the
/// caller owns the phase.
class HomeConnectButton extends StatelessWidget {
  const HomeConnectButton({
    super.key,
    required this.label,
    required this.connected,
    required this.failed,
    required this.busy,
    required this.onPressed,
    this.trouble = false,
    this.decoration,
    this.surface = Colors.transparent,
    this.startedAt,
  });

  final String label;
  final bool connected, failed, busy;

  /// Connected, but sites do not open.
  final bool trouble;
  final VoidCallback? onPressed;
  final DecorationKind? decoration;

  /// The color behind the button.
  final Color surface;

  /// When the session began; the ring counts its seconds.
  final DateTime? startedAt;

  static const diameter = ShapeGeometry.extent;

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    final style = AppStyle.current;
    final material = style.material;
    final content = !material
        ? palette.foreground
        : connected
        ? palette.primaryForeground
        : palette.accentForeground;
    // Narrow shapes leave less room below the middle.
    final (lift, iconSize) = switch (style.shape) {
      ButtonShape.heart when material => (20.0, 26.0),
      ButtonShape.star when material => (14.0, 36.0),
      _ => (0.0, 42.0),
    };
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(label, maxLines: 1),
    );
    OutlinedBorder border([BorderSide side = BorderSide.none]) =>
        LookShapeBorder(style.shape, inset: material ? .8 : .83, side: side);
    return Padding(
      padding: EdgeInsets.only(
        top: DecorationPainter.headroom(decoration, style.shape),
      ),
      child: ConnectMark(
        connected: connected,
        failed: failed,
        busy: busy,
        trouble: trouble,
        decoration: decoration,
        surface: surface,
        startedAt: startedAt,
        child: FilledButton(
          onPressed: onPressed,
          style: ButtonStyle(
            backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
            overlayColor: WidgetStatePropertyAll(content.withValues(alpha: .1)),
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? material
                        ? content.withValues(alpha: .6)
                        : palette.mutedForeground
                  : content,
            ),
            shape: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.focused)
                  ? border(BorderSide(color: palette.foreground, width: 2))
                  : border(),
            ),
            padding: WidgetStatePropertyAll(
              EdgeInsets.fromLTRB(50, 30, 50, 30 + lift),
            ),
            elevation: const WidgetStatePropertyAll(0),
            textStyle: WidgetStatePropertyAll(AppTypography.homeAction),
          ),
          child: material
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: lift > 0 ? 0 : 6,
                  children: [
                    Icon(LucideIcons.power, size: iconSize),
                    text,
                  ],
                )
              : text,
        ),
      ),
    );
  }
}

/// The animated outline alone. Previews show another [style] than the current
/// one.
class ConnectMark extends StatefulWidget {
  const ConnectMark({
    super.key,
    this.style,
    this.connected = true,
    this.failed = false,
    this.busy = false,
    this.trouble = false,
    this.decoration,
    this.surface = Colors.transparent,
    this.startedAt,
    this.child,
  });

  final AppStyle? style;
  final bool connected, failed, busy, trouble;
  final DecorationKind? decoration;
  final Color surface;
  final DateTime? startedAt;
  final Widget? child;

  /// Red dots after [seconds] of a session: one more each second, the whole
  /// ring at the end of a minute, then it starts over.
  static int redDots(int seconds) =>
      seconds <= 0 ? 0 : (seconds - 1) % ShapeGeometry.secondDotCount + 1;

  @override
  State<ConnectMark> createState() => _ConnectMarkState();
}

class _ConnectMarkState extends State<ConnectMark>
    with TickerProviderStateMixin, SecondTicker<ConnectMark> {
  late final _spin = AnimationController(vsync: this);
  late final _fill = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
    value: widget.connected ? 1 : 0,
  );
  late final _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  AppStyle get _style => widget.style ?? AppStyle.current;

  /// Only the dotted ring of a working session counts seconds.
  @override
  bool get ticking =>
      widget.startedAt != null &&
      widget.connected &&
      !widget.busy &&
      !widget.trouble &&
      !_style.material;

  @override
  void onSecond() => setState(() {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ConnectMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.decoration != null &&
        widget.connected &&
        !oldWidget.connected &&
        !AppMotion.reducedOf(context)) {
      _burst.forward(from: 0);
    }
    _sync();
  }

  void _sync() {
    final still = AppMotion.reducedOf(context);
    final period = Duration(
      milliseconds: !widget.busy
          ? 1200
          : switch (_style.animation) {
              ConnectAnimation.run => _style.material ? 1100 : 1320,
              ConnectAnimation.pulse => 1200,
              ConnectAnimation.fill => 2200,
              ConnectAnimation.sparks => 900,
            },
    );
    if ((widget.busy || widget.trouble) && !still) {
      if (!_spin.isAnimating || _spin.duration != period) {
        _spin
          ..duration = period
          ..repeat();
      }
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
    final brightness = Theme.of(context).brightness;
    final style = _style;
    final palette = AppPalette.of(style, brightness);
    final dark = brightness == Brightness.dark;
    final decoration = widget.decoration;
    final seconds = ticking
        ? DateTime.now().difference(widget.startedAt!).inSeconds
        : 0;
    return SizedBox.square(
      dimension: ShapeGeometry.extent,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _MarkPainter(
              spin: _spin,
              fill: _fill,
              busy: widget.busy,
              trouble: widget.trouble && !widget.busy,
              still: AppMotion.reducedOf(context),
              red: ConnectMark.redDots(seconds),
              style: style,
              off: widget.failed ? palette.destructive : palette.borderStrong,
              on: palette.primary,
              alarm: style.material ? oklch(.64, .2, 25) : palette.restarting,
              disc: !style.material
                  ? null
                  : widget.connected
                  ? palette.primarySolid
                  : palette.selectedSurface,
            ),
            child: widget.child,
          ),
          if (decoration != null) ...[
            IgnorePointer(
              child: CustomPaint(
                painter: BurstPainter(
                  progress: _burst,
                  shape: style.shape,
                  colors: decorationColors(
                    decoration,
                    palette,
                    dark: dark,
                    material: style.material,
                  ),
                ),
              ),
            ),
            IgnorePointer(
              child: CustomPaint(
                painter: DecorationPainter(
                  kind: decoration,
                  shape: style.shape,
                  palette: palette,
                  material: style.material,
                  dark: dark,
                  surface: widget.surface,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The still picture of [ConnectMark].
void paintConnectMark(
  Canvas canvas,
  Size size,
  AppStyle style,
  Brightness brightness, {
  required bool connected,
  required bool busy,
}) {
  final palette = AppPalette.of(style, brightness);
  _MarkPainter(
    spin: const AlwaysStoppedAnimation(.35),
    fill: AlwaysStoppedAnimation(connected ? 1 : 0),
    busy: busy,
    trouble: false,
    still: true,
    style: style,
    off: palette.borderStrong,
    on: palette.primary,
    alarm: style.material ? oklch(.64, .2, 25) : palette.restarting,
    disc: !style.material
        ? null
        : connected
        ? palette.primarySolid
        : palette.selectedSurface,
  ).paint(canvas, size);
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({
    required this.spin,
    required this.fill,
    required this.busy,
    required this.trouble,
    required this.still,
    required this.style,
    this.red = 0,
    required this.off,
    required this.on,
    required this.alarm,
    required this.disc,
  }) : super(repaint: Listenable.merge([spin, fill]));

  static const _radius = 3.6;
  static const _tail = 14;
  static const _stroke = 8.0;

  final Animation<double> spin, fill;
  final bool busy, trouble, still;

  /// Dots from the top that count the current minute.
  final int red;
  final AppStyle style;
  final Color off, on, alarm;
  final Color? disc;

  double _wave(double phase) => .5 - .5 * math.cos(phase * 2 * math.pi);

  double get _alarmLight => still ? 1 : .35 + .65 * _wave(spin.value);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.shortestSide / ShapeGeometry.extent);
    final geometry = ShapeGeometry.of(style.shape);
    if (style.material) {
      _paintLine(canvas, geometry);
    } else {
      _paintDots(canvas, geometry);
    }
    canvas.restore();
  }

  void _paintDots(Canvas canvas, ShapeGeometry geometry) {
    const count = ShapeGeometry.secondDotCount;
    final head = spin.value * count;
    final paint = Paint();
    for (final (index, dot) in geometry.secondDots.indexed) {
      if (busy) {
        paint.color = switch (style.animation) {
          ConnectAnimation.run => () {
            final behind = (head - index) % count;
            return behind < _tail
                ? Color.lerp(alarm, off, behind / _tail)!
                : off;
          }(),
          ConnectAnimation.pulse => Color.lerp(off, on, _wave(spin.value))!,
          ConnectAnimation.fill => () {
            final phase = (spin.value - index / count * .6) % 1;
            return phase > .04 && phase < .6 ? on : off;
          }(),
          ConnectAnimation.sparks => Color.lerp(
            off,
            on,
            _wave(spin.value + const [.11, .69, .39, .89, 0][index % 5]),
          )!,
        };
      } else if (trouble && index >= 20 && index < 40) {
        paint.color = Color.lerp(off, alarm, _alarmLight)!;
      } else {
        paint.color = index < red
            ? alarm
            : index < fill.value * count
            ? on
            : off;
      }
      canvas.drawCircle(dot, _radius, paint);
    }
  }

  void _paintLine(Canvas canvas, ShapeGeometry geometry) {
    canvas.drawPath(geometry.path(scale: .8), Paint()..color = disc!);
    final outline = geometry.path();
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = off;
    canvas.drawPath(outline, paint);
    final metric = outline.computeMetrics().first;
    void segment(double from, double share, Color color) {
      paint.color = color;
      final start = from % 1 * metric.length;
      final end = start + share * metric.length;
      canvas.drawPath(metric.extractPath(start, end), paint);
      if (end > metric.length) {
        canvas.drawPath(metric.extractPath(0, end - metric.length), paint);
      }
    }

    if (busy) {
      switch (style.animation) {
        case ConnectAnimation.run:
          segment(spin.value, .26, on);
        case ConnectAnimation.pulse:
          canvas.drawPath(
            outline,
            paint..color = Color.lerp(off, on, _wave(spin.value))!,
          );
        case ConnectAnimation.fill:
          segment(0, math.min(1, spin.value / .8), on);
        case ConnectAnimation.sparks:
          for (var i = 0; i < 16; i++) {
            segment(
              i / 16 + spin.value / 16,
              .008,
              Color.lerp(off, on, .4 + .6 * _wave(spin.value + i % 5 / 5))!,
            );
          }
      }
    } else if (trouble) {
      canvas.drawPath(outline, paint..color = on);
      segment(.35, .3, Color.lerp(off, alarm, _alarmLight)!);
    } else if (fill.value >= 1) {
      canvas.drawPath(outline, paint..color = on);
    } else if (fill.value > 0) {
      segment(0, fill.value, on);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.busy != busy ||
      old.trouble != trouble ||
      old.still != still ||
      old.red != red ||
      old.style != style ||
      old.off != off ||
      old.on != on ||
      old.disc != disc;
}
