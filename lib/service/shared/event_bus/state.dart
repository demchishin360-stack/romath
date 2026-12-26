import 'package:onexray/service/settings/app_update/service.dart';
import 'package:onexray/service/servers/sort.dart';
import 'package:onexray/service/shared/event_bus/enum.dart';
import 'package:onexray/service/shared/event_bus/look.dart';
import 'package:onexray/service/shared/ping/batch.dart';

class AppEventBusState {
  /// Includes queued and automatic node probes, not just page-owned tests.
  final bool pinging;

  /// True while any subscription, Geodata or App update download is running.
  final bool downloading;
  final AppUpdateSessionState? appUpdateSession;
  final ThemeCode themeCode;
  final LanguageCode languageCode;
  final ServerSortOrder serverSort;
  final AppDesign design;
  final AccentCode accent;

  /// Prefer [deviceAccent] over [accent].
  final bool systemAccent;

  /// ARGB, or null where the system offers no accent.
  final int? deviceAccent;

  /// Shows decorations; [look] decides which.
  final bool decorations;
  final AppLook look;

  /// Latest failed probe per node, in memory only; a successful retry clears it.
  final Map<int, PingBatchResult> pingFailures;

  AppUpdateInfo? get appUpdateInfo => appUpdateSession?.info;

  const AppEventBusState({
    required this.pinging,
    required this.downloading,
    required this.appUpdateSession,
    required this.themeCode,
    required this.languageCode,
    this.serverSort = ServerSortOrder.defaultOrder,
    this.design = AppDesign.matrix,
    this.accent = AccentCode.blue,
    this.systemAccent = true,
    this.deviceAccent,
    this.decorations = true,
    this.look = const AppLook(),
    this.pingFailures = const {},
  });

  factory AppEventBusState.initial() => const AppEventBusState(
    pinging: false,
    downloading: false,
    appUpdateSession: null,
    themeCode: ThemeCode.system,
    languageCode: LanguageCode.system,
  );

  AppEventBusState copyWith({
    bool? pinging,
    bool? downloading,
    AppUpdateSessionState? appUpdateSession,
    bool clearAppUpdateSession = false,
    ThemeCode? themeCode,
    LanguageCode? languageCode,
    ServerSortOrder? serverSort,
    AppDesign? design,
    AccentCode? accent,
    bool? systemAccent,
    int? deviceAccent,
    bool? decorations,
    AppLook? look,
    Map<int, PingBatchResult>? pingFailures,
  }) {
    return AppEventBusState(
      pinging: pinging ?? this.pinging,
      downloading: downloading ?? this.downloading,
      appUpdateSession: clearAppUpdateSession
          ? null
          : appUpdateSession ?? this.appUpdateSession,
      themeCode: themeCode ?? this.themeCode,
      languageCode: languageCode ?? this.languageCode,
      serverSort: serverSort ?? this.serverSort,
      design: design ?? this.design,
      accent: accent ?? this.accent,
      systemAccent: systemAccent ?? this.systemAccent,
      deviceAccent: deviceAccent ?? this.deviceAccent,
      decorations: decorations ?? this.decorations,
      look: look ?? this.look,
      pingFailures: pingFailures ?? this.pingFailures,
    );
  }
}
