import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/shared/widgets/button_progress.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// Adds a routing profile from a link. With an empty field the one button takes
/// the link from the clipboard, so copying it elsewhere is the only other step.
class RoutingLinkCard extends StatefulWidget {
  const RoutingLinkCard({
    super.key,
    required this.adding,
    required this.enabled,
    required this.onAdd,
  });

  final bool adding, enabled;

  /// Returns whether the profile was added and the field can be cleared.
  final Future<bool> Function(String text) onAdd;

  @override
  State<RoutingLinkCard> createState() => _RoutingLinkCardState();
}

class _RoutingLinkCardState extends State<RoutingLinkCard> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_text.text.trim().isEmpty) {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      _text.text = data?.text?.trim() ?? '';
    }
    final added = await widget.onAdd(_text.text);
    if (added && mounted) _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final active = widget.enabled && !widget.adding;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.routingLinkTitle, style: AppTypography.sectionTitle),
            const SizedBox(height: 6),
            Text(
              l.routingLinkDescription,
              style: AppTypography.supporting.copyWith(
                color: palette.mutedForeground,
              ),
            ),
            const SizedBox(height: 14),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                key: const ValueKey('routing-link-field'),
                controller: _text,
                enabled: active,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.url,
                maxLines: 1,
                style: AppTypography.input,
                onSubmitted: active ? (_) => _submit() : null,
                decoration: InputDecoration(
                  hintText: 'happ://routing/onadd/…',
                  hintStyle: AppTypography.input.copyWith(
                    color: palette.mutedForeground,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder(
              valueListenable: _text,
              builder: (context, value, _) {
                final empty = value.text.trim().isEmpty;
                return FilledButton.icon(
                  key: const ValueKey('routing-link-add'),
                  onPressed: active ? _submit : null,
                  icon: widget.adding
                      ? const ButtonProgressIndicator()
                      : Icon(
                          empty ? LucideIcons.clipboard : LucideIcons.plus,
                          size: 17,
                        ),
                  label: Text(
                    widget.adding
                        ? l.prototypePleaseWait
                        : empty
                        ? l.routingLinkPaste
                        : l.prototypeAdd,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
