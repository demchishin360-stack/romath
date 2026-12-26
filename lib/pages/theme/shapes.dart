import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:onexray/service/shared/event_bus/look.dart';

/// Geometry of a connection button shape around the origin, sized for the
/// 216 px button.
class ShapeGeometry {
  ShapeGeometry._(this.dots, this.secondDots, this._outline);

  static const extent = 216.0;
  static const dotCount = 44;

  /// The connection ring has a dot for every second of a minute.
  static const secondDotCount = 60;
  static const _samples = 880;
  static const _diameter = 202.8;

  static final _cache = <ButtonShape, ShapeGeometry>{};

  static ShapeGeometry of(ButtonShape shape) =>
      _cache.putIfAbsent(shape, () => _build(shape));

  /// Evenly spaced along the outline, clockwise from the top.
  final List<Offset> dots;

  /// The same outline divided into [secondDotCount] dots.
  final List<Offset> secondDots;
  final List<Offset> _outline;

  static Offset _point(ButtonShape shape, double t) {
    final s = math.sin(t), c = math.cos(t);
    Offset polar(double radius) => Offset(radius * s, -radius * c);
    return switch (shape) {
      ButtonShape.circle => polar(1),
      ButtonShape.square => polar(
        math.pow(math.pow(s.abs(), 5) + math.pow(c.abs(), 5), -.2).toDouble(),
      ),
      ButtonShape.flower => polar(1 + .1 * math.cos(8 * t)),
      ButtonShape.star => polar(1 + .24 * math.cos(5 * t)),
      ButtonShape.heart => Offset(
        16 * s * s * s,
        -(13 * c - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)),
      ),
    };
  }

  static ShapeGeometry _build(ButtonShape shape) {
    final raw = [
      for (var i = 0; i <= _samples; i++)
        _point(shape, i / _samples * 2 * math.pi),
    ];
    var bounds = Rect.fromPoints(raw.first, raw.first);
    for (final point in raw) {
      bounds = bounds.expandToInclude(Rect.fromPoints(point, point));
    }
    final scale = _diameter / math.max(bounds.width, bounds.height);
    final points = [for (final point in raw) (point - bounds.center) * scale];
    final lengths = [0.0];
    for (var i = 1; i < points.length; i++) {
      lengths.add(lengths.last + (points[i] - points[i - 1]).distance);
    }
    List<Offset> spread(int count) {
      final dots = <Offset>[];
      var cursor = 0;
      for (var i = 0; i < count; i++) {
        final target = lengths.last * i / count;
        while (lengths[cursor] < target) {
          cursor++;
        }
        dots.add(points[cursor]);
      }
      return dots;
    }

    return ShapeGeometry._(spread(dotCount), spread(secondDotCount), [
      for (var i = 0; i < _samples; i += 4) points[i],
    ]);
  }

  /// The outline scaled by [scale] and moved to [center].
  Path path({double scale = 1, Offset center = Offset.zero}) =>
      Path()..addPolygon([for (final p in outline(scale)) p + center], true);

  List<Offset> outline(double scale) => [for (final p in _outline) p * scale];

  /// Where a ray at [degrees] from the top meets the outline.
  Offset edge(double degrees, double outward) {
    final angle = degrees * math.pi / 180;
    final direction = Offset(math.sin(angle), -math.cos(angle));
    var best = -2.0, distance = 0.0;
    for (final dot in dots) {
      final length = dot.distance;
      final alignment =
          (dot.dx * direction.dx + dot.dy * direction.dy) / length;
      if (alignment > best) {
        best = alignment;
        distance = length;
      }
    }
    return direction * (distance + outward);
  }
}

/// Clips ink and focus to the button shape.
class LookShapeBorder extends OutlinedBorder {
  const LookShapeBorder(this.shape, {this.inset = 1, super.side});

  final ButtonShape shape;

  /// Share of the full outline this border covers.
  final double inset;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      ShapeGeometry.of(shape).path(
        scale: inset * rect.shortestSide / ShapeGeometry.extent,
        center: rect.center,
      );

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    canvas.drawPath(getOuterPath(rect), side.toPaint());
  }

  @override
  LookShapeBorder copyWith({BorderSide? side}) =>
      LookShapeBorder(shape, inset: inset, side: side ?? this.side);

  @override
  ShapeBorder scale(double t) =>
      LookShapeBorder(shape, inset: inset, side: side.scale(t));
}
