import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/tools/platform.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/servers/import/controller.dart';
import 'package:onexray/pages/servers/subscription/format_confirmation.dart';
import 'package:onexray/pages/shared/page_cubit.dart';
import 'package:onexray/service/servers/import.dart';
import 'package:onexray/service/servers/key.dart';
import 'package:onexray/service/servers/subscription/failure.dart';
import 'package:onexray/service/servers/subscription/model.dart';
import 'package:onexray/service/shared/failure.dart';

enum KeyPhase { input, help, working, ready }

enum KeyProblem { wrongText, wrongQr, failed }

@immutable
class KeyState {
  const KeyState({
    this.phase = KeyPhase.input,
    this.step = 0,
    this.problem,
    this.problemDetail,
    this.count = 0,
    this.duplicate = false,
    this.fastest,
  });

  static const steps = 3;

  final KeyPhase phase;

  /// Finished steps while [KeyPhase.working].
  final int step;
  final KeyProblem? problem;
  final String? problemDetail;
  final int count;
  final bool duplicate;
  final ({String name, int latency})? fastest;

  KeyState copyWith({
    KeyPhase? phase,
    int? step,
    int? count,
    bool? duplicate,
    ({String name, int latency})? fastest,
  }) => KeyState(
    phase: phase ?? this.phase,
    step: step ?? this.step,
    count: count ?? this.count,
    duplicate: duplicate ?? this.duplicate,
    fastest: fastest ?? this.fastest,
  );
}

/// Shared by the first run and "Add a key".
class KeyController extends PageCubit<KeyState> {
  KeyController({
    this._service,
    this.prepare,
    Future<String?> Function()? readClipboard,
    Future<String?> Function(BuildContext)? readQr,
    this.minimumStep = const Duration(milliseconds: 600),
  }) : _readClipboard = readClipboard ?? ServerImportService.readClipboard,
       _readQr = readQr ?? _scan,
       super(const KeyState());

  final KeyImportService? _service;

  /// Opens the storage on the first run; false keeps the input screen.
  final Future<bool> Function()? prepare;
  final Future<String?> Function() _readClipboard;
  final Future<String?> Function(BuildContext) _readQr;

  /// Keeps each finished step readable.
  final Duration minimumStep;

  static bool get scans => AppPlatform.isMobile;

  static Future<String?> _scan(BuildContext context) async {
    if (!scans) return ServerImportService.pickTextFile();
    final scanner = ServerImportController();
    try {
      return await scanner.scan(context);
    } finally {
      await scanner.close();
    }
  }

  void showHelp() => emit(const KeyState(phase: KeyPhase.help));

  void showInput() => emit(const KeyState());

  /// Phones scan with the camera, computers open a picture.
  Future<void> readQr(BuildContext context) async {
    if (state.phase != KeyPhase.input) return;
    if (prepare != null && !await prepare!()) return;
    if (!context.mounted) return;
    String? text;
    try {
      text = await _readQr(context);
      if (text == null) return;
    } catch (_) {
      emit(const KeyState(problem: KeyProblem.wrongQr));
      return;
    }
    if (context.mounted) await add(context, text, fromQr: true);
  }

  Future<void> paste(BuildContext context) async {
    if (state.phase != KeyPhase.input) return;
    String? text;
    try {
      text = await _readClipboard();
    } catch (_) {
      // An unreadable clipboard is the same as an empty one.
    }
    if (context.mounted) await add(context, text ?? '');
  }

  Future<void> add(
    BuildContext context,
    String text, {
    bool fromQr = false,
  }) async {
    if (state.phase == KeyPhase.working) return;
    final l = AppLocalizations.of(context)!;
    emit(const KeyState(phase: KeyPhase.working));
    Future<T> step<T>(Future<T> Function() action) async {
      final (result, _) = await (
        action(),
        Future<void>.delayed(minimumStep),
      ).wait;
      return result;
    }

    try {
      if (prepare != null && !await prepare!()) {
        emit(const KeyState());
        return;
      }
      final service = _service ?? KeyImportService();
      final key = await step(
        () => service.add(
          text,
          confirmOrdinary: (name) => !context.mounted
              ? Future.value(false)
              : confirmOrdinarySubscription(context, name),
        ),
      );
      emit(state.copyWith(step: 1));
      await step(() async {});
      emit(state.copyWith(step: 2, count: key.count, duplicate: key.duplicate));
      ({String name, int latency})? fastest;
      try {
        fastest = await step(() => service.fastest(key));
      } catch (_) {
        // The key is saved; only the measurement is missing.
      }
      emit(
        state.copyWith(
          phase: KeyPhase.ready,
          step: KeyState.steps,
          fastest: fastest,
        ),
      );
    } catch (error) {
      final cause = error is ParallelWaitError<dynamic, dynamic>
          ? error.errors.$1?.error ?? error
          : error;
      emit(
        cause is NotAKeyException
            ? KeyState(
                problem: fromQr ? KeyProblem.wrongQr : KeyProblem.wrongText,
              )
            : KeyState(
                problem: KeyProblem.failed,
                problemDetail: _detail(l, cause),
              ),
      );
    }
  }

  static String? _detail(AppLocalizations l, Object error) {
    if (error is! KeyFailedException) return appFailureMessage(l, error);
    final result = error.result;
    if (result == null || result.status == SubscriptionUpdateResult.success) {
      return null;
    }
    return subscriptionFailureMessage(l, result.status, error: result.error);
  }
}
