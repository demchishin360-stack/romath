import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/tools/platform.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/mode_card.dart';
import 'package:onexray/pages/launch/setup/controller.dart';
import 'package:onexray/pages/launch/setup/widgets.dart';
import 'package:onexray/pages/servers/key/controller.dart';
import 'package:onexray/pages/servers/key/view.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/dot_background.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

export 'controller.dart' show SetupController, SetupPageState;
export 'privacy.dart' show SetupPrivacyPage, SetupPrivacyView;

/// One screen from "paste your key" to a working connection.
class SetupPage extends StatefulWidget {
  const SetupPage({super.key, this.setup, this.keys, this.desktop});

  final SetupController? setup;
  final KeyController? keys;
  final bool? desktop;

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  late final _setup = widget.setup ?? SetupController();
  late final _keys = widget.keys ?? KeyController(prepare: _setup.prepare);

  @override
  void dispose() {
    unawaited(_keys.close());
    unawaited(_setup.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<SetupController, SetupPageState>(
        bloc: _setup,
        listenWhen: (previous, next) => !previous.complete && next.complete,
        listener: (context, _) => _setup.goConnect(context),
        builder: (context, setup) => BlocBuilder<KeyController, KeyState>(
          bloc: _keys,
          builder: (context, state) => PopScope(
            canPop: state.phase == KeyPhase.input,
            onPopInvokedWithResult: (popped, _) {
              if (!popped && state.phase == KeyPhase.help) _keys.showInput();
            },
            child: Scaffold(
              body: DotPage(
                child: SafeArea(
                  child: Column(
                    children: [
                      Expanded(
                        child: KeyView(
                          state: state,
                          scans: KeyController.scans,
                          onPaste: setup.busy
                              ? null
                              : () => _keys.paste(context),
                          onQr: setup.busy ? null : () => _keys.readQr(context),
                          onHelp: _keys.showHelp,
                          onHelpDone: _keys.showInput,
                          onSkip: setup.busy
                              ? null
                              : () => _setup.finish(connect: false),
                          footer: _privacy(context),
                          ready: _ready(context, state, setup),
                        ),
                      ),
                      if (setup.failure != null) _failure(context, setup),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _privacy(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final muted = ColorManager.palette(context).mutedForeground;
    return Column(
      children: [
        Text(
          l.keyPrivacyLead,
          textAlign: TextAlign.center,
          style: AppTypography.metadata.copyWith(color: muted),
        ),
        TextButton(
          key: const ValueKey('setup-privacy'),
          onPressed: () => _setup.openPrivacy(context),
          child: Text(l.prototypePrivacyPolicy),
        ),
      ],
    );
  }

  Widget _ready(BuildContext context, KeyState state, SetupPageState setup) {
    final l = AppLocalizations.of(context)!;
    final muted = AppTypography.supporting.copyWith(
      color: ColorManager.palette(context).mutedForeground,
    );
    return KeyReady(
      state: state,
      title: l.keyReadyTitle,
      children: [
        Text(l.keyModeQuestion, textAlign: TextAlign.center, style: muted),
        const SizedBox(height: 10),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: ModeChoices(
              state: _setup.modeState,
              onSelect: setup.busy
                  ? null
                  : (mode) => _setup.selectMode(context, mode),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_setup.supportsApps) ...[
          Text(l.keyPermissionHint, textAlign: TextAlign.center, style: muted),
          const SizedBox(height: 12),
        ],
        FilledButton.icon(
          key: const ValueKey('setup-connect'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: setup.busy ? null : () => _setup.finish(connect: true),
          icon: const Icon(LucideIcons.power, size: 20),
          label: Text(l.keyConnect),
        ),
      ],
    );
  }

  Widget _failure(BuildContext context, SetupPageState setup) {
    final l = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SetupError(text: _setup.failureText(l)),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                key: const ValueKey('setup-retry'),
                onPressed: setup.busy ? null : _setup.retry,
                child: Text(l.prototypeRetry),
              ),
              if (_setup.storageBlocked &&
                  (widget.desktop ?? AppPlatform.isDesktop)) ...[
                TextButton(
                  onPressed: () => _setup.openDataFolder(context),
                  child: Text(l.setupOpenDataFolder),
                ),
                TextButton(
                  onPressed: _setup.quit,
                  child: Text(l.menuBarQuitApp),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
