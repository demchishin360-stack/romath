import 'package:flutter/widgets.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/service/shared/event_bus/enum.dart';
import 'package:onexray/service/shared/event_bus/look.dart';
import 'package:onexray/service/shared/event_bus/state.dart';

/// The interface design in use. Palettes, typography and shapes read [current];
/// [AppStyleScope] replaces it and rebuilds every mounted widget.
@immutable
class AppStyle {
  const AppStyle({
    this.design = AppDesign.matrix,
    this.seed = const Color(0xFF3B6FD4),
    this.tint,
    this.shape = ButtonShape.circle,
    this.background = LookBackground.dots,
    this.animation = ConnectAnimation.run,
  });

  factory AppStyle.of(AppEventBusState state) => AppStyle(
    design: state.design,
    seed: Color(
      state.systemAccent
          ? state.deviceAccent ?? AccentCode.blue.seed
          : state.accent.seed,
    ),
    tint: state.look.tint,
    shape: state.look.shape,
    background: state.look.background,
    animation: state.look.animation,
  );

  static AppStyle current = const AppStyle();

  final AppDesign design;

  /// Generates the Material You palette; the matrix design ignores it.
  final Color seed;

  /// Colors the matrix dots; Material You ignores it.
  final AccentCode? tint;
  final ButtonShape shape;
  final LookBackground background;
  final ConnectAnimation animation;

  bool get material => design == AppDesign.materialYou;

  double get cardRadius => material ? 24 : AppRadii.card;

  @override
  bool operator ==(Object other) =>
      other is AppStyle &&
      other.design == design &&
      other.seed == seed &&
      other.tint == tint &&
      other.shape == shape &&
      other.background == background &&
      other.animation == animation;

  @override
  int get hashCode =>
      Object.hash(design, seed, tint, shape, background, animation);
}

/// Applies [style] before its descendants build. Text styles are plain getters,
/// so a change also rebuilds widgets that depend on no theme, keeping their
/// state and the navigation stack.
class AppStyleScope extends StatefulWidget {
  const AppStyleScope({
    super.key,
    required this.style,
    this.onResume,
    required this.child,
  });

  final AppStyle style;

  /// The device accent may have changed in the background.
  final VoidCallback? onResume;
  final Widget child;

  @override
  State<AppStyleScope> createState() => _AppStyleScopeState();
}

class _AppStyleScopeState extends State<AppStyleScope> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    AppStyle.current = widget.style;
    _lifecycle = AppLifecycleListener(onResume: widget.onResume);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(AppStyleScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style == widget.style) return;
    AppStyle.current = widget.style;
    void rebuild(Element element) {
      element
        ..markNeedsBuild()
        ..visitChildren(rebuild);
    }

    // Descendants may be marked while this ancestor is still building.
    (context as Element).visitChildren(rebuild);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
