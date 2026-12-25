import 'package:material_ui/material_ui.dart';

/// A list tool that shrinks to its icon on phones, keeping the label as its
/// tooltip and accessible name.
class ServerToolButton extends StatelessWidget {
  const ServerToolButton({
    super.key,
    required this.buttonKey,
    required this.compact,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tooltip,
  });

  final Key buttonKey;
  final bool compact;
  final Widget icon;
  final String label;
  final String? tooltip;
  final VoidCallback? onPressed;

  static const _compactSize = 48.0;

  @override
  Widget build(BuildContext context) {
    final button = compact
        ? OutlinedButton(
            key: buttonKey,
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.square(_compactSize),
              padding: EdgeInsets.zero,
            ),
            child: Semantics(label: label, child: icon),
          )
        : OutlinedButton.icon(
            key: buttonKey,
            onPressed: onPressed,
            icon: icon,
            label: Text(label),
          );
    final message = tooltip ?? (compact ? label : null);
    return message == null
        ? button
        : Tooltip(message: message, excludeFromSemantics: true, child: button);
  }
}
