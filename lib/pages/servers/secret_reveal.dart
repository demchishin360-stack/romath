import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/shared/widgets/setting_row.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// Keeps a key off the screen, and out of screenshots, until it is asked for.
/// Give it a key of the asset it protects, so that another one starts hidden.
class SecretReveal extends StatefulWidget {
  const SecretReveal({super.key, required this.child});

  final Widget child;

  @override
  State<SecretReveal> createState() => _SecretRevealState();
}

class _SecretRevealState extends State<SecretReveal> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            l.keyHiddenHint,
            style: AppTypography.supporting.copyWith(
              color: ColorManager.palette(context).mutedForeground,
            ),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const ValueKey('secret-reveal'),
            onPressed: () => setState(() => _shown = !_shown),
            icon: Icon(_shown ? LucideIcons.eyeOff : LucideIcons.eye, size: 18),
            label: Text(_shown ? l.keyHide : l.keyShow),
          ),
        ),
        if (_shown) widget.child,
      ],
    );
  }
}

/// A subscription link is the key itself, so only its site is shown at first.
class SecretLinkRow extends StatefulWidget {
  const SecretLinkRow({super.key, required this.title, required this.url});

  final String title, url;

  @override
  State<SecretLinkRow> createState() => _SecretLinkRowState();
}

class _SecretLinkRowState extends State<SecretLinkRow> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final host = Uri.tryParse(widget.url)?.host ?? '';
    return SettingRow(
      title: widget.title,
      subtitle: _shown ? widget.url : '$host/•••',
      valueMaxLines: 4,
      trailing: IconButton(
        key: const ValueKey('secret-link-reveal'),
        tooltip: _shown ? l.keyHide : l.keyShow,
        onPressed: () => setState(() => _shown = !_shown),
        icon: Icon(_shown ? LucideIcons.eyeOff : LucideIcons.eye, size: 18),
      ),
    );
  }
}
