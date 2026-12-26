import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/advanced/tunnel/android/apps.dart';
import 'package:onexray/pages/connect/controller.dart';
import 'package:onexray/pages/connect/mode_card.dart';
import 'package:onexray/pages/main/url.dart';
import 'package:onexray/pages/shared/alert.dart';
import 'package:onexray/pages/shared/page_cubit.dart';
import 'package:onexray/pages/theme/dot_background.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:onexray/service/launch/setup.dart';
import 'package:onexray/service/shared/failure.dart';
import 'package:onexray/service/shared/menu/window/service.dart';

@immutable
class SetupPageState {
  const SetupPageState({
    this.busy = true,
    this.complete = false,
    this.regions,
    this.mode = HomeMode.direct,
    this.apps = const [],
    this.failure,
  });

  final bool busy;
  final bool complete;

  /// Null until the country is known; the saved default stays then.
  final List<String>? regions;
  final HomeMode mode;
  final List<String> apps;
  final SetupFailure? failure;

  SetupPageState copyWith({
    bool? busy,
    bool? complete,
    List<String>? regions,
    HomeMode? mode,
    List<String>? apps,
    SetupFailure? failure,
    bool clearFailure = false,
  }) => SetupPageState(
    busy: busy ?? this.busy,
    complete: complete ?? this.complete,
    regions: regions == null ? this.regions : List.unmodifiable(regions),
    mode: mode ?? this.mode,
    apps: apps == null ? this.apps : List.unmodifiable(apps),
    failure: clearFailure ? null : failure ?? this.failure,
  );
}

/// Everything around the key itself: consent, storage, mode and the first
/// connection.
class SetupController extends PageCubit<SetupPageState> {
  SetupController({
    SetupService? service,
    Future<List<String>?> Function(BuildContext, List<String>)? chooseApps,
    this._locale,
  }) : service = service ?? SetupService(),
       _chooseApps = chooseApps ?? _pushApps,
       super(const SetupPageState()) {
    unawaited(
      _perform(() async {
        // Nothing is stored before the person accepts the privacy summary.
        if (await this.service.currentStep() == SetupStep.configuration) {
          await _load();
        }
      }, initial: true),
    );
  }

  final SetupService service;
  final Locale? _locale;
  final Future<List<String>?> Function(BuildContext, List<String>) _chooseApps;
  bool _loaded = false;
  Future<void>? _region;

  static Future<List<String>?> _pushApps(
    BuildContext context,
    List<String> selected,
  ) => Navigator.of(context).push<List<String>>(
    MaterialPageRoute(
      builder: (_) => DotPage(
        child: AndroidAppsPage(mode: 'included', selected: selected),
      ),
    ),
  );

  bool get supportsApps => service.platform == ConnectionPlatform.android;

  HomeModeState get modeState => HomeModeState(
    selected: state.mode,
    regions: state.regions ?? const [],
    appCount: state.apps.length,
    supportsApps: supportsApps,
  );

  Future<void> _load() async {
    if (_loaded) return;
    await service.prepareLocal();
    _loaded = true;
    _region = _suggestRegion();
    unawaited(_region);
  }

  Future<void> _suggestRegion() async {
    try {
      final codes = await service.regionCodes();
      // Another VPN may still be on, and the address then names its country.
      // Russian speakers need their banks direct, so trust the phone there.
      final locale =
          _locale ?? WidgetsBinding.instance.platformDispatcher.locale;
      final region = locale.languageCode == 'ru'
          ? locale.countryCode ?? 'RU'
          : await service.suggestRegion();
      if (region != null && codes.contains(region)) {
        emit(state.copyWith(regions: [region]));
      }
    } catch (_) {
      // Only a convenience; the mode can be changed on the home screen.
    }
  }

  /// Runs before the first key is stored. False leaves the failure on screen.
  Future<bool> prepare() async {
    if (_loaded) return true;
    await _perform(() async {
      await service.acceptPrivacy();
      await _load();
    });
    return _loaded;
  }

  Future<void> retry() => _perform(() async {
    if (await service.currentStep() == SetupStep.configuration) await _load();
  });

  Future<void> selectMode(BuildContext context, HomeMode mode) async {
    if (state.busy) return;
    if (mode == HomeMode.apps) {
      final apps = await _chooseApps(context, state.apps);
      if (apps == null || apps.isEmpty) return;
      emit(state.copyWith(mode: mode, apps: apps));
    } else {
      emit(state.copyWith(mode: mode));
    }
  }

  /// Leaves the first run. [connect] starts the VPN on the home screen.
  Future<void> finish({required bool connect}) async {
    if (!await prepare()) return;
    await _perform(() async {
      // Leaving at once must not keep the untouched default, China.
      await _region?.timeout(const Duration(seconds: 3), onTimeout: () {});
      await service.finish(
        regions: state.regions,
        trafficMode: state.mode == HomeMode.direct
            ? TrafficMode.smart
            : TrafficMode.allVpn,
        includedApps: state.mode == HomeMode.apps ? state.apps : null,
      );
      ConnectController.connectWhenReady = connect;
      emit(state.copyWith(complete: true));
    });
  }

  void openPrivacy(BuildContext context) =>
      unawaited(context.push('${RouterPath.setup}/privacy'));

  void goConnect(BuildContext context) => context.go(RouterPath.connect);

  Future<void> openDataFolder(BuildContext context) async {
    try {
      await service.openDataFolder();
    } catch (_) {
      if (context.mounted) {
        ContextAlert.showToast(
          context,
          AppLocalizations.of(context)!.prototypeTemporarilyUnavailable,
        );
      }
    }
  }

  void quit() => unawaited(WindowService().quit());

  bool get storageBlocked => state.failure?.component == 'database';

  String failureText(AppLocalizations l10n) =>
      switch (state.failure?.component) {
        'database' => appFailureMessage(
          l10n,
          state.failure,
          operation: l10n.setupStorageUnavailable,
        ),
        _ => appFailureMessage(l10n, state.failure),
      };

  Future<void> _perform(
    Future<void> Function() action, {
    bool initial = false,
  }) async {
    if (state.busy && !initial) return;
    emit(state.copyWith(busy: true, clearFailure: true));
    try {
      await action();
    } catch (error) {
      emit(
        state.copyWith(
          failure: error is SetupFailure
              ? error
              : SetupFailure('local', cause: error),
        ),
      );
    } finally {
      emit(state.copyWith(busy: false));
    }
  }
}
