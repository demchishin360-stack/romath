import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/repair/step_ring.dart';
import 'package:onexray/pages/connect/repair/step_row.dart';
import 'package:onexray/pages/servers/key/controller.dart';
import 'package:onexray/pages/servers/key/key_art.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

const _buttonSize = Size.fromHeight(52);

/// The screens between "no key" and "servers found".
class KeyView extends StatelessWidget {
  const KeyView({
    super.key,
    required this.state,
    required this.ready,
    this.scans = true,
    this.onPaste,
    this.onQr,
    required this.onHelp,
    required this.onHelpDone,
    this.onSkip,
    this.onOther,
    this.footer,
  });

  final KeyState state;

  /// Shown once the servers are found.
  final Widget ready;

  /// Whether QR codes come from a camera rather than a picture file.
  final bool scans;
  final VoidCallback? onPaste, onQr;
  final VoidCallback onHelp, onHelpDone;
  final VoidCallback? onSkip, onOther;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            minHeight: (constraints.maxHeight - 40).clamp(0, 640),
          ),
          child: switch (state.phase) {
            KeyPhase.input => _input(context),
            KeyPhase.help => _help(context),
            KeyPhase.working => _working(context),
            KeyPhase.ready => ready,
          },
        ),
      ),
    ),
  );

  static Widget _text(
    BuildContext context,
    String text, {
    bool strong = false,
  }) => Text(
    text,
    textAlign: TextAlign.center,
    style: AppTypography.supporting.copyWith(
      color: strong
          ? ColorManager.palette(context).foreground
          : ColorManager.palette(context).mutedForeground,
    ),
  );

  static Widget _heading(String text) => Semantics(
    header: true,
    liveRegion: true,
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: AppTypography.connectStatusTitle,
    ),
  );

  static Widget _column(List<Widget> children) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );

  Widget _input(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final (title, hint) = switch (state.problem) {
      null => (l.keyPasteTitle, l.keyPasteHint),
      KeyProblem.wrongText => (l.keyWrongTitle, l.keyWrongHint),
      KeyProblem.wrongQr => (l.keyWrongTitle, l.keyWrongQrHint),
      KeyProblem.failed => (l.keyFailedTitle, l.keyFailedHint),
    };
    return _column([
      const Center(child: KeyArt()),
      const SizedBox(height: 28),
      _heading(title),
      const SizedBox(height: 10),
      _text(context, hint, strong: state.problem != null),
      if (state.problemDetail != null) ...[
        const SizedBox(height: 8),
        _text(context, state.problemDetail!),
      ],
      const SizedBox(height: 28),
      FilledButton.icon(
        key: const ValueKey('key-paste'),
        style: FilledButton.styleFrom(minimumSize: _buttonSize),
        onPressed: onPaste,
        icon: const Icon(LucideIcons.clipboardPaste, size: 20),
        label: Text(l.keyPaste),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        key: const ValueKey('key-qr'),
        style: OutlinedButton.styleFrom(minimumSize: _buttonSize),
        onPressed: onQr,
        icon: Icon(
          scans ? LucideIcons.scanQrCode : LucideIcons.image,
          size: 20,
        ),
        label: Text(scans ? l.keyScan : l.keyOpenQr),
      ),
      const SizedBox(height: 10),
      if (onOther != null)
        TextButton(
          key: const ValueKey('key-other'),
          onPressed: onOther,
          child: Text(l.keyOther),
        ),
      TextButton(
        key: const ValueKey('key-none'),
        onPressed: onHelp,
        child: Text(l.keyNone),
      ),
      if (footer != null) ...[const SizedBox(height: 16), footer!],
    ]);
  }

  Widget _help(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return _column([
      const Center(child: KeyArt()),
      const SizedBox(height: 28),
      _heading(l.keyHelpTitle),
      const SizedBox(height: 10),
      _text(context, l.keyHelpText, strong: true),
      const SizedBox(height: 10),
      _text(context, l.keyHelpLooks),
      const SizedBox(height: 28),
      FilledButton(
        key: const ValueKey('key-help-done'),
        style: FilledButton.styleFrom(minimumSize: _buttonSize),
        onPressed: onHelpDone,
        child: Text(l.keyHelpOk),
      ),
      if (onSkip != null) ...[
        const SizedBox(height: 10),
        TextButton(
          key: const ValueKey('key-skip'),
          onPressed: onSkip,
          child: Text(l.keySkip),
        ),
      ],
    ]);
  }

  Widget _working(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final titles = [
      state.step > 0 ? l.keyStepChecked : l.keyStepCheck,
      state.step > 1 ? l.keyStepFound(state.count) : l.keyStepServers,
      l.keyStepFastest,
    ];
    RingPart part(int index) => index < state.step
        ? RingPart.done
        : index == state.step
        ? RingPart.running
        : RingPart.waiting;
    return _column([
      Center(
        child: StepRing(
          extent: 188,
          parts: [for (var i = 0; i < titles.length; i++) part(i)],
          child: Text(l.keyWorkingBadge, style: AppTypography.panelTitle),
        ),
      ),
      const SizedBox(height: 28),
      _heading(l.keyWorkingTitle),
      const SizedBox(height: 20),
      for (final (index, title) in titles.indexed)
        StepRow(state: part(index), title: title),
    ]);
  }
}

/// The burst, a title and the fastest server; [children] follow.
class KeyReady extends StatelessWidget {
  const KeyReady({
    super.key,
    required this.state,
    required this.title,
    this.note,
    required this.children,
  });

  final KeyState state;
  final String title;
  final String? note;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final fastest = state.fastest;
    return KeyView._column([
      Center(
        child: StepRing(
          extent: 132,
          celebrate: true,
          parts: const [RingPart.done, RingPart.done, RingPart.done],
          child: Icon(LucideIcons.check, size: 44, color: palette.primaryText),
        ),
      ),
      const SizedBox(height: 16),
      KeyView._heading(title),
      const SizedBox(height: 8),
      KeyView._text(context, [?note, l.keyStepFound(state.count)].join(' ')),
      const SizedBox(height: 16),
      if (fastest == null)
        KeyView._text(context, l.keyNoAnswer)
      else
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(LucideIcons.server, size: 20, color: palette.mutedStrong),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fastest.name, style: AppTypography.rowTitle),
                      Text(
                        l.keyFastest,
                        style: AppTypography.supporting.copyWith(
                          color: palette.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 130),
                  child: Text(
                    l.homeLatency(fastest.latency),
                    textAlign: TextAlign.end,
                    style: AppTypography.control.copyWith(
                      color: palette.runningText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 16),
      ...children,
    ]);
  }
}
