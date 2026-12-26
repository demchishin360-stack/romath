import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/settings/appearance/looks.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/shapes.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/shared/event_bus/look.dart';
import 'package:onexray/service/shared/event_bus/state.dart';

/// The ready look closest to [state]. The design weighs most, then the color.
LookPreset nearestPreset(AppEventBusState state) {
  final current = AppStyle.of(state);
  int score(LookPreset preset) {
    final style = preset.style;
    final sameColor = style.material
        ? style.seed == current.seed
        : style.tint == current.tint;
    return (style.design == current.design ? 9 : 0) +
        (sameColor ? 3 : 0) +
        (style.shape == current.shape ? 2 : 0) +
        (style.background == current.background ? 1 : 0);
  }

  return LookPreset.values.reduce(
    (best, preset) => score(preset) > score(best) ? preset : best,
  );
}

/// The launcher icon shown for the user's choice.
LookPreset launcherPreset(AppEventBusState state) => switch (state.look.icon) {
  LauncherIcon.look => nearestPreset(state),
  LauncherIcon.classic => LookPreset.classic,
  LauncherIcon.neon => LookPreset.neon,
  LauncherIcon.space => LookPreset.space,
  LauncherIcon.love => LookPreset.love,
  LauncherIcon.ocean => LookPreset.ocean,
  LauncherIcon.sunset => LookPreset.sunset,
  LauncherIcon.garden => LookPreset.garden,
};

/// Drawing of one launcher icon on a 108 dp adaptive canvas around the origin.
/// The Android resources are generated from the same numbers.
class LauncherArt {
  LauncherArt(this.preset);

  final LookPreset preset;

  static const canvas = 108.0;

  /// The part a launcher shows.
  static const visible = 72.0;
  static const _ring = 56.0 / ShapeGeometry.extent;
  static const ringDot = 2.45;

  static const _letter = [
    '####.',
    '#...#',
    '#...#',
    '####.',
    '#.#..',
    '#..#.',
    '#...#',
  ];

  bool get material => preset.style.material;

  AppPalette get _palette => AppPalette.of(preset.style, Brightness.dark);
  Color get background =>
      material ? _palette.selectedSurface : _palette.background;
  Color get ring => _palette.primary;
  Color get letter =>
      material ? _palette.primaryForeground : _palette.foreground;

  ShapeGeometry get _geometry => ShapeGeometry.of(preset.shape);

  /// Every other dot of the button outline; Material You fills it instead.
  List<Offset> get ringDots => [
    for (final (index, dot) in _geometry.dots.indexed)
      if (index.isEven) dot * _ring,
  ];

  List<Offset> get outline => _geometry.outline(_ring);

  double get letterDot => 1.3 * _letterScale;

  /// Narrow outlines leave less room for the letter.
  double get _letterScale => switch (preset.shape) {
    ButtonShape.heart => .7,
    ButtonShape.star => .8,
    _ => 1,
  };

  List<Offset> get letterDots => [
    for (final (y, row) in _letter.indexed)
      for (var x = 0; x < row.length; x++)
        if (row[x] == '#')
          Offset((x - 2) * 3.1, (y - 3) * 3.1) * _letterScale +
              (preset.shape == ButtonShape.heart
                  ? const Offset(0, .8)
                  : Offset.zero),
  ];

  /// The stem, bowl and leg of the Material You letter.
  static const letterStroke = 3.6;
  static const letterPath =
      'M-5.2,8.5L-5.2,-8.5L1.2,-8.5A4.6,4.6 0 0 1 1.2,0.7'
      'L-5.2,0.7M1,0.7L6.2,8.5';

  void paint(Canvas canvas) {
    final paint = Paint()..color = ring;
    if (!material) {
      for (final dot in ringDots) {
        canvas.drawCircle(dot, ringDot, paint);
      }
      paint.color = letter;
      for (final dot in letterDots) {
        canvas.drawCircle(dot, letterDot, paint);
      }
      return;
    }
    canvas.drawPath(Path()..addPolygon(outline, true), paint);
    canvas.drawPath(
      Path()
        ..moveTo(-5.2, 8.5)
        ..lineTo(-5.2, -8.5)
        ..lineTo(1.2, -8.5)
        ..arcToPoint(const Offset(1.2, .7), radius: const Radius.circular(4.6))
        ..lineTo(-5.2, .7)
        ..moveTo(1, .7)
        ..lineTo(6.2, 8.5),
      Paint()
        ..color = letter
        ..style = PaintingStyle.stroke
        ..strokeWidth = letterStroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }
}

/// The icon as a launcher shows it.
class LauncherIconPicture extends StatelessWidget {
  const LauncherIconPicture({super.key, required this.preset, this.size = 60});

  final LookPreset preset;
  final double size;

  @override
  Widget build(BuildContext context) {
    final art = LauncherArt(preset);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: ColorManager.palette(context).borderStrong),
          borderRadius: BorderRadius.circular(size * .28),
        ),
        decoration: BoxDecoration(
          color: art.background,
          borderRadius: BorderRadius.circular(size * .28),
        ),
        child: CustomPaint(painter: _LauncherPainter(art)),
      ),
    );
  }
}

class _LauncherPainter extends CustomPainter {
  const _LauncherPainter(this.art);

  final LauncherArt art;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.shortestSide / LauncherArt.visible);
    art.paint(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LauncherPainter old) => old.art.preset != art.preset;
}
