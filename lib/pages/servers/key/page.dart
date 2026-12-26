import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/main/navigation.dart';
import 'package:onexray/pages/servers/key/controller.dart';
import 'package:onexray/pages/servers/key/view.dart';
import 'package:onexray/pages/shared/widgets/page_app_bar.dart';

class AddKeyPage extends StatefulWidget {
  const AddKeyPage({super.key, this.controller});

  final KeyController? controller;

  @override
  State<AddKeyPage> createState() => _AddKeyPageState();
}

class _AddKeyPageState extends State<AddKeyPage> {
  late final _controller = widget.controller ?? KeyController();

  @override
  void dispose() {
    unawaited(_controller.close());
    super.dispose();
  }

  /// The full list of methods finishes the job itself, so close with it.
  Future<void> _other() async {
    final result = await context.pushScoped<Object?>(
      AppPageDestination.serversImport,
    );
    if (result != null && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<KeyController, KeyState>(
    bloc: _controller,
    builder: (context, state) {
      final l = AppLocalizations.of(context)!;
      return PopScope(
        canPop: state.phase == KeyPhase.input || state.phase == KeyPhase.ready,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && state.phase == KeyPhase.help) _controller.showInput();
        },
        child: Scaffold(
          appBar: PageAppBar(title: Text(l.keyAddTitle)),
          body: SafeArea(
            child: KeyView(
              state: state,
              scans: KeyController.scans,
              onPaste: () => _controller.paste(context),
              onQr: () => _controller.readQr(context),
              onHelp: _controller.showHelp,
              onHelpDone: _controller.showInput,
              onOther: _other,
              ready: KeyReady(
                state: state,
                title: state.duplicate ? l.keyDuplicateTitle : l.keyAddedTitle,
                note: state.duplicate ? l.keyDuplicateHint : null,
                children: [
                  FilledButton(
                    key: const ValueKey('key-done'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l.commonDone),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
