import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/motion.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// A key drawn with dots, or a plain icon in Material You.
class KeyArt extends StatefulWidget {
  const KeyArt({super.key});

  @override
  State<KeyArt> createState() => _KeyArtState();
}

class _KeyArtState extends State<KeyArt> with SingleTickerProviderStateMixin {
  late final _shine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppStyle.current.material || AppMotion.reducedOf(context)) {
      _shine.stop();
    } else if (!_shine.isAnimating) {
      _shine.repeat();
    }
  }

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    return ExcludeSemantics(
      child: AppStyle.current.material
          ? Container(
              width: 128,
              height: 128,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.selectedSurface,
              ),
              child: Icon(
                LucideIcons.keyRound,
                size: 56,
                color: palette.primaryText,
              ),
            )
          : CustomPaint(
              size: const Size(240, 96),
              painter: _KeyPainter(
                shine: _shine,
                on: palette.primary,
                off: palette.border,
              ),
            ),
    );
  }
}

class _KeyPainter extends CustomPainter {
  _KeyPainter({required this.shine, required this.on, required this.off})
    : super(repaint: shine);

  static const _rows = [
    '....................',
    '...####.............',
    '..##..##............',
    '.##....###########..',
    '.##....###########..',
    '..##..##...##..##...',
    '...####....##..##...',
    '....................',
  ];

  final Animation<double> shine;
  final Color on, off;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _rows.first.length;
    final paint = Paint();
    for (final (y, row) in _rows.indexed) {
      for (var x = 0; x < row.length; x++) {
        final key = row[x] == '#';
        // One bright band runs along the key.
        final distance = ((shine.value * 1.6 - .3) - x / row.length).abs();
        final glow = shine.isAnimating
            ? (1 - distance / .18).clamp(0.0, 1.0)
            : 1.0;
        paint.color = key ? on.withValues(alpha: .62 + .38 * glow) : off;
        canvas.drawCircle(
          Offset((x + .5) * cell, (y + .5) * cell),
          cell * .38,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_KeyPainter old) => old.on != on || old.off != off;
}
