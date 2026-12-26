import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/motion.dart';
import 'package:onexray/pages/theme/oklch.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/pages/theme/vector.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// Sits on the next card of the home screen: asleep without the VPN, awake
/// with it. A tap strokes it; it needs nothing.
class DotCat extends StatefulWidget {
  const DotCat({super.key, required this.awake, this.onPet});

  final bool awake;
  final VoidCallback? onPet;

  static const height = 47.0;

  @override
  State<DotCat> createState() => _DotCatState();
}

class _DotCatState extends State<DotCat> with SingleTickerProviderStateMixin {
  static const _sitting = [
    '..#....#......', '..##..##......', '..######....#.', '..#o##o#.....#', //
    '..######.....#', '...#pp#......#', '...######...##', '...########.#.',
    '...#########..', '...########...', '...##.#.###...', '...##.#.###...',
  ];
  static const _asleep = [
    '...#..#...........', '..######..........', '..######.#####....', //
    '..#--#--#######...', '.###############..', '.###pp#########..#',
    '..##############.#', '...#############.#', '....###########.##',
    '.....#########.##.',
  ];

  late final _pet = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  Timer? _timer;
  bool _blinking = false;

  void _syncBlink() {
    final run =
        widget.awake &&
        TickerMode.valuesOf(context).enabled &&
        !AppMotion.reducedOf(context);
    if (!run) {
      _timer?.cancel();
      _timer = null;
      _blinking = false;
      return;
    }
    _timer ??= Timer(const Duration(milliseconds: 4300), () {
      setState(() => _blinking = true);
      _timer = Timer(const Duration(milliseconds: 180), () {
        _timer = null;
        setState(() => _blinking = false);
        _syncBlink();
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncBlink();
  }

  @override
  void didUpdateWidget(DotCat oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncBlink();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pet.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final rows = widget.awake ? _sitting : _asleep;
    final width = widget.awake ? 54.0 : 78.0;
    final picture = CustomPaint(
      size: Size(width, width * rows.length / rows.first.length),
      painter: _CatPainter(
        rows: rows,
        material: AppStyle.current.material,
        fur: palette.primary,
        cheeks: oklch(dark ? .78 : .66, .13, 355),
        eyes: _blinking ? null : palette.background,
        lids: AppStyle.current.material
            ? palette.primaryForeground
            : palette.borderStrong,
      ),
    );
    return Semantics(
      button: true,
      label: AppLocalizations.of(context)!.petStroke,
      child: GestureDetector(
        key: const ValueKey('dot-cat'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!AppMotion.reducedOf(context)) _pet.forward(from: 0);
          widget.onPet?.call();
        },
        child: SizedBox(
          width: 96,
          height: DotCat.height,
          child: AnimatedBuilder(
            animation: _pet,
            builder: (context, child) => Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomRight,
              children: [
                Transform.rotate(
                  angle: math.sin(_pet.value * 6 * math.pi) * .07,
                  alignment: Alignment.bottomCenter,
                  child: child,
                ),
                if (!widget.awake)
                  PositionedDirectional(
                    start: 0,
                    top: 0,
                    child: Text(
                      'z z',
                      style: AppTypography.supporting.copyWith(
                        color: palette.mutedForeground,
                        height: 1,
                      ),
                    ),
                  ),
                if (_pet.isAnimating)
                  Positioned(
                    right: 28,
                    top: -10 - 14 * _pet.value,
                    child: Opacity(
                      opacity: 1 - _pet.value,
                      child: Icon(
                        LucideIcons.heart,
                        size: 18,
                        color: oklch(dark ? .72 : .6, .18, 5),
                      ),
                    ),
                  ),
              ],
            ),
            child: picture,
          ),
        ),
      ),
    );
  }
}

class _CatPainter extends CustomPainter {
  const _CatPainter({
    required this.rows,
    required this.material,
    required this.fur,
    required this.cheeks,
    required this.eyes,
    required this.lids,
  });

  final List<String> rows;
  final bool material;
  final Color fur, cheeks, lids;
  final Color? eyes;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / rows.first.length);
    Path cells(String keys, double radius) =>
        material ? pixelPicture(rows, keys) : dotPicture(rows, keys, radius);
    canvas
      ..drawPath(cells(eyes == null ? '#o' : '#', .46), Paint()..color = fur)
      ..drawPath(cells('p', .46), Paint()..color = cheeks)
      ..drawPath(cells('-', .3), Paint()..color = lids);
    if (eyes case final color?) {
      canvas.drawPath(cells('o', .34), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_CatPainter old) =>
      old.rows != rows ||
      old.material != material ||
      old.fur != fur ||
      old.eyes != eyes;
}
