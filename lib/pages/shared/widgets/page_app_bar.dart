import 'package:macos_window_utils/widgets/macos_toolbar_passthrough.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/main/desktop_window.dart';

/// Uses the standard themed AppBar and preserves native macOS hit forwarding.
class PageAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PageAppBar({
    super.key,
    required this.title,
    this.headingAction,
    this.leading,
    this.actions,
    this.bottom,
  });

  final Widget title;
  final Widget? headingAction;
  final Widget? leading;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize => AppBar(bottom: bottom).preferredSize;

  @override
  Widget build(BuildContext context) {
    final insets = MacOSWindowInsets.maybeOf(context);
    final route = ModalRoute.of(context);
    final forwardClicks =
        insets != null &&
        insets.titlebarHeight > 0 &&
        MediaQuery.paddingOf(context).top == 0 &&
        TickerMode.valuesOf(context).enabled &&
        (route?.isCurrent ?? true);
    var effectiveLeading = leading;
    if (forwardClicks && effectiveLeading == null) {
      if (Scaffold.maybeOf(context)?.hasDrawer ?? false) {
        effectiveLeading = const DrawerButton();
      } else if (route?.impliesAppBarDismissal ?? false) {
        effectiveLeading = route!.fullscreenDialog
            ? const CloseButton()
            : const BackButton();
      }
    }
    final effectiveActions = <Widget>[...?actions];
    Widget passThrough(Widget child) =>
        forwardClicks ? _AnimatedToolbarPassthrough(child: child) : child;
    final pageTitle = title;
    final toolbarTitle =
        pageTitle is Text &&
            pageTitle.data != null &&
            pageTitle.data!.length > 40
        ? Tooltip(
            message: pageTitle.data!,
            excludeFromSemantics: true,
            child: pageTitle,
          )
        : pageTitle;
    return AppBar(
      title: toolbarTitle,
      leading: effectiveLeading == null ? null : passThrough(effectiveLeading),
      actions: [
        for (final action in effectiveActions) passThrough(action),
        if (headingAction != null) passThrough(headingAction!),
      ],
      bottom: bottom,
    );
  }
}

/// Route transitions transform the page without laying out its buttons again.
class _AnimatedToolbarPassthrough extends StatefulWidget {
  const _AnimatedToolbarPassthrough({required this.child});

  final Widget child;

  @override
  State<_AnimatedToolbarPassthrough> createState() =>
      _AnimatedToolbarPassthroughState();
}

class _AnimatedToolbarPassthroughState
    extends State<_AnimatedToolbarPassthrough> {
  final _passthrough = GlobalKey<MacosToolbarPassthroughState>();
  List<Animation<double>> _animations = [];
  bool _updateScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final animation in _animations) {
      animation.removeListener(_updateAfterFrame);
    }
    final route = ModalRoute.of(context);
    _animations = [?route?.animation, ?route?.secondaryAnimation];
    for (final animation in _animations) {
      animation.addListener(_updateAfterFrame);
    }
  }

  void _updateAfterFrame() {
    if (_updateScheduled) return;
    _updateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateScheduled = false;
      if (mounted) _passthrough.currentState?.requestUpdate();
    });
  }

  @override
  void dispose() {
    for (final animation in _animations) {
      animation.removeListener(_updateAfterFrame);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      MacosToolbarPassthrough(key: _passthrough, child: widget.child);
}
