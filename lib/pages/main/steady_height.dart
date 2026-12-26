import 'package:material_ui/material_ui.dart';

/// Tells the tab pages whether the bottom bar is hidden by a page above them.
class BottomBarScope extends InheritedWidget {
  const BottomBarScope({super.key, required this.hidden, required super.child});

  final bool hidden;

  static bool hiddenIn(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BottomBarScope>()?.hidden ??
      false;

  @override
  bool updateShouldNotify(BottomBarScope oldWidget) =>
      hidden != oldWidget.hidden;
}

/// Keeps a tab page at the height it had with the bottom bar shown, so a page
/// scrolled to its end is still there when the user comes back to it.
class SteadyHeight extends StatefulWidget {
  const SteadyHeight({super.key, required this.child});

  final Widget child;

  @override
  State<SteadyHeight> createState() => _SteadyHeightState();
}

class _SteadyHeightState extends State<SteadyHeight> {
  Size? _shown;

  @override
  Widget build(BuildContext context) {
    final hidden = BottomBarScope.hiddenIn(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final shown = _shown;
        if (!hidden) _shown = size;
        final keep =
            hidden &&
            shown != null &&
            shown.width == size.width &&
            shown.height < size.height;
        final height = keep ? shown.height : size.height;
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: size.width,
            height: height,
            child: widget.child,
          ),
        );
      },
    );
  }
}
