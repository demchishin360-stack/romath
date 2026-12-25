import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';

/// The brand letter in dots, inverted like the selected navigation item.
class DotLogo extends StatelessWidget {
  const DotLogo({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.primarySolid,
          borderRadius: BorderRadius.circular(size * .28),
        ),
        child: Text(
          'R',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontFamily: AppFontFamily.sans,
            // Seven dots of three pixels at the default size.
            fontSize: size * .9375,
            height: 1,
            color: palette.primaryForeground,
          ),
        ),
      ),
    );
  }
}
