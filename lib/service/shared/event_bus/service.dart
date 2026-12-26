import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:onexray/core/constants/preferences.dart';
import 'package:onexray/core/system_accent.dart';
import 'package:onexray/service/settings/app_update/service.dart';
import 'package:onexray/service/servers/sort.dart';
import 'package:onexray/service/shared/event_bus/enum.dart';
import 'package:onexray/service/shared/event_bus/look.dart';
import 'package:onexray/service/shared/event_bus/state.dart';
import 'package:onexray/service/manager.dart';
import 'package:onexray/service/shared/ping/batch.dart';
import 'package:onexray/service/shared/apple_widget/service.dart';

class AppEventBus extends Cubit<AppEventBusState> {
  static late AppEventBus instance;

  bool _closing = false;
  int _downloads = 0;

  bool get _isActive => !_closing && !isClosed;

  AppEventBus() : super(AppEventBusState.initial()) {
    instance = this;
  }

  Future<void> asyncInitTheme() async {
    final themeCode = await PreferencesKey().readThemeCode();
    final languageCode = await PreferencesKey().readLanguageCode();
    final serverSort = await PreferencesKey().readServerSort();
    final design = await PreferencesKey().readDesign();
    final accent = await PreferencesKey().readAccent();
    final systemAccent = await PreferencesKey().readSystemAccent();
    final decorations = await PreferencesKey().readDecorations();
    final look = AppLook.decode(await PreferencesKey().readLook());
    final deviceAccent = await SystemAccent.read();
    if (!_isActive) {
      return;
    }
    emit(
      state.copyWith(
        themeCode: ThemeCode.fromString(themeCode),
        languageCode: LanguageCode.fromString(languageCode),
        serverSort: ServerSortOrder.fromString(serverSort),
        design: AppDesign.fromString(design),
        accent: AccentCode.fromString(accent),
        systemAccent: systemAccent,
        deviceAccent: deviceAccent,
        decorations: decorations,
        look: look,
      ),
    );
    await AppleWidgetService().setLanguage(state.languageCode.name);
  }

  void updatePinging(bool value) {
    emit(state.copyWith(pinging: value));
  }

  void updatePingResults(Map<int, PingBatchResult> results) {
    final failures = {...state.pingFailures};
    for (final entry in results.entries) {
      if (!entry.value.success) {
        failures[entry.key] = entry.value;
      } else {
        failures.remove(entry.key);
      }
    }
    emit(state.copyWith(pingFailures: Map.unmodifiable(failures)));
  }

  void clearPingFailures() => emit(state.copyWith(pingFailures: const {}));

  void resetServerSort() =>
      emit(state.copyWith(serverSort: ServerSortOrder.defaultOrder));

  Future<void> setServerSort(ServerSortOrder value) async {
    await PreferencesKey().saveServerSort(value.preferenceValue);
    if (!_isActive) return;
    emit(state.copyWith(serverSort: value));
  }

  Future<T> trackDownload<T>(Future<T> Function() action) async {
    if (_downloads++ == 0) emit(state.copyWith(downloading: true));
    try {
      return await action();
    } finally {
      if (--_downloads == 0) emit(state.copyWith(downloading: false));
    }
  }

  void updateAppUpdateInfo(AppUpdateInfo? value) {
    if (value == null) {
      updateAppUpdateSession(null);
      return;
    }
    final existing = state.appUpdateSession;
    if (existing != null &&
        existing.info.latestVersion == value.latestVersion) {
      updateAppUpdateSession(existing.copyWith(info: value));
      return;
    }
    updateAppUpdateSession(AppUpdateSessionState(info: value));
  }

  void updateAppUpdateSession(AppUpdateSessionState? value) {
    emit(
      value == null
          ? state.copyWith(clearAppUpdateSession: true)
          : state.copyWith(appUpdateSession: value),
    );
  }

  Future<void> updateThemeCode(ThemeCode value) async {
    await PreferencesKey().saveThemeCode(value.name);
    if (!_isActive) {
      return;
    }
    emit(state.copyWith(themeCode: value));
  }

  Future<void> updateDesign(AppDesign value) async {
    await PreferencesKey().saveDesign(value.name);
    emit(state.copyWith(design: value));
  }

  /// Choosing a preset stops following the system accent.
  Future<void> updateAccent(AccentCode value) async {
    await PreferencesKey().saveAccent(value.name);
    await PreferencesKey().saveSystemAccent(false);
    emit(state.copyWith(accent: value, systemAccent: false));
  }

  Future<void> updateSystemAccent(bool value) async {
    await PreferencesKey().saveSystemAccent(value);
    emit(state.copyWith(systemAccent: value));
  }

  Future<void> updateLook(AppLook value) async {
    await PreferencesKey().saveLook(value.encode());
    emit(state.copyWith(look: value));
  }

  /// Applies a complete look at once. A null [accent] keeps the current one.
  Future<void> applyLook(
    AppDesign design,
    AppLook look, {
    AccentCode? accent,
  }) async {
    final preferences = PreferencesKey();
    await preferences.saveDesign(design.name);
    await preferences.saveLook(look.encode());
    if (accent != null) {
      await preferences.saveAccent(accent.name);
      await preferences.saveSystemAccent(false);
    }
    emit(
      state.copyWith(
        design: design,
        look: look,
        accent: accent,
        systemAccent: accent == null ? null : false,
      ),
    );
  }

  Future<void> updateDecorations(bool value) async {
    await PreferencesKey().saveDecorations(value);
    emit(state.copyWith(decorations: value));
  }

  /// The wallpaper or Windows accent can change while the App is in background.
  Future<void> refreshDeviceAccent() async {
    final value = await SystemAccent.read();
    if (value != null && value != state.deviceAccent) {
      emit(state.copyWith(deviceAccent: value));
    }
  }

  Future<void> updateLanguageCode(LanguageCode value) async {
    await PreferencesKey().saveLanguageCode(value.name);
    if (!_isActive) {
      return;
    }
    emit(state.copyWith(languageCode: value));
    await AppleWidgetService().setLanguage(value.name);
  }

  @override
  void emit(AppEventBusState state) {
    if (!_isActive) {
      return;
    }
    super.emit(state);
  }

  @override
  Future<void> close() {
    if (_closing || isClosed) {
      return Future.value();
    }
    _closing = true;
    ServiceManager.serviceDispose();
    return super.close();
  }
}
