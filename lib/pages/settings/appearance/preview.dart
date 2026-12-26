import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// A selectable design with a miniature of its home screen.
class DesignOption extends StatelessWidget {
  const DesignOption({
    super.key,
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final AppStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    const radius = BorderRadius.all(Radius.circular(20));
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        key: ValueKey('design-${style.design.name}'),
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 12),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              width: 2,
              color: selected ? palette.primary : Colors.transparent,
            ),
          ),
          child: Column(
            spacing: 10,
            children: [
              ExcludeSemantics(child: _Preview(style: style)),
              Text(
                style.design.label,
                textAlign: TextAlign.center,
                style: AppTypography.control,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.style});

  final AppStyle style;

  @override
  Widget build(BuildContext context) {
    // The option shows its own design, whichever one is active.
    final colors = AppPalette.of(style, Theme.of(context).brightness);
    final material = style.material;
    return Container(
      height: 170,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(14),
      ),
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: colors.borderStrong),
        borderRadius: BorderRadius.circular(14),
      ),
      child: CustomPaint(
        painter: material ? null : _MatrixPainter(colors),
        child: Column(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 10,
                children: [
                  if (material)
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.primarySolid,
                        border: Border.all(
                          width: 5,
                          strokeAlign: BorderSide.strokeAlignOutside,
                          color: colors.borderStrong,
                        ),
                      ),
                      child: Icon(
                        LucideIcons.power,
                        size: 28,
                        color: colors.primaryForeground,
                      ),
                    )
                  else
                    CustomPaint(
                      size: const Size.square(78),
                      painter: _RingPainter(colors.foreground),
                    ),
                  Text(
                    '24:13',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontFamily: material
                          ? AppFontFamily.system
                          : AppFontFamily.dot,
                      fontSize: material ? 18 : 22,
                      fontWeight: material ? FontWeight.w600 : FontWeight.w400,
                      height: 1,
                      color: colors.foreground,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              height: material ? 30 : 24,
              margin: material
                  ? EdgeInsets.zero
                  : const EdgeInsets.fromLTRB(10, 0, 10, 10),
              decoration: BoxDecoration(
                color: material ? colors.card : colors.popover,
                border: material ? null : Border.all(color: colors.border),
                borderRadius: BorderRadius.circular(material ? 0 : 12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var tab = 0; tab < 3; tab++)
                    Container(
                      width: tab == 0 ? 28 : 7,
                      height: tab == 0 ? 14 : 7,
                      decoration: ShapeDecoration(
                        shape: const StadiumBorder(),
                        color: tab > 0
                            ? colors.mutedForeground
                            : material
                            ? colors.selectedSurface
                            : colors.primarySolid,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MatrixPainter extends CustomPainter {
  const _MatrixPainter(this.colors);

  final AppPalette colors;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = colors.border;
    for (var y = 7.0; y < size.height; y += 14) {
      for (var x = 7.0; x < size.width; x += 14) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_MatrixPainter old) => old.colors != colors;
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const dots = 32;
    final paint = Paint()..color = color;
    for (var index = 0; index < dots; index++) {
      final angle = index / dots * 2 * math.pi;
      canvas.drawCircle(
        size.center(Offset.zero) +
            Offset(math.cos(angle), math.sin(angle)) *
                (size.shortestSide / 2 - 3),
        2,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.color != color;
}
