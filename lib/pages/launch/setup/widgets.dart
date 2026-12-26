import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/pages/shared/widgets/responsive_content.dart';
import 'package:onexray/pages/shared/widgets/button_progress.dart';

/// A full-page setup layout. The surrounding Scaffold owns fixed actions.
class SetupBody extends StatelessWidget {
  const SetupBody({
    super.key,
    required this.children,
    this.header,
    this.bottom,
    this.top = 24,
  });

  final List<Widget> children;
  final Widget? header;
  final Widget? bottom;
  final double top;

  @override
  Widget build(BuildContext context) {
    final mobile =
        MediaQuery.sizeOf(context).width <= AppLayout.mobileBreakpoint;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: ResponsiveContent(
          desktopMaxWidth: AppLayout.setupContentMaxWidth,
          adaptiveBreakpoint: AppLayout.setupContentMaxWidth,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                mobile ? AppSpacing.mobilePage : AppSpacing.page,
                top,
                mobile ? AppSpacing.mobilePage : AppSpacing.page,
                24,
              ),
              child: Column(
                mainAxisAlignment: header != null || bottom != null
                    ? MainAxisAlignment.spaceBetween
                    : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ?header,
                  Padding(
                    padding: EdgeInsets.only(
                      top: header == null ? 0 : 32,
                      bottom: bottom == null ? 0 : 32,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
                  ),
                  ?bottom,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SetupActionButton extends StatelessWidget {
  const SetupActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.outline = false,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool outline;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final mobile =
        MediaQuery.sizeOf(context).width <= AppLayout.mobileBreakpoint;
    final palette = ColorManager.palette(context);
    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(0, mobile ? 48 : 42)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      textStyle: WidgetStatePropertyAll(AppTypography.control),
      backgroundColor: outline
          ? null
          : WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? palette.border.withValues(alpha: .7)
                  : null,
            ),
      foregroundColor: outline
          ? null
          : WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? palette.mutedForeground.withValues(alpha: .7)
                  : null,
            ),
    );
    final text = ButtonProgress(
      busy: busy,
      child: Text(label, textAlign: TextAlign.center),
    );
    return outline
        ? OutlinedButton(onPressed: onPressed, style: style, child: text)
        : FilledButton(onPressed: onPressed, style: style, child: text);
  }
}

class SetupError extends StatelessWidget {
  const SetupError({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: AppTypography.setupError.copyWith(
          color: ColorManager.palette(context).destructive,
        ),
      ),
    ),
  );
}
