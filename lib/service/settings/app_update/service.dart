import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:onexray/core/app_update/android_updater.dart';
import 'package:onexray/core/app_update/appcast.dart';
import 'package:onexray/core/app_update/ed25519.dart';
import 'package:onexray/core/app_update/macos_updater_api.dart';
import 'package:onexray/core/app_update/windows_installer.dart';
import 'package:onexray/core/constants/preferences.dart';
import 'package:onexray/core/network/client.dart';
import 'package:onexray/core/pigeon/host_api.dart';
import 'package:onexray/core/pigeon/messages.g.dart';
import 'package:onexray/core/tools/logger.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/manager.dart';
import 'package:onexray/service/settings/language/service.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:onexray/service/shared/notification/service.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:url_launcher/url_launcher.dart';

enum AppUpdateCheckStatus { available, upToDate, failed }

enum AppUpdateDestination { githubRelease, inAppUpdate }

enum AppUpdateStage {
  available,
  downloading,
  extracting,
  readyToRestart,
  installing,
  failed,
}

class AppUpdateInfo {
  final String currentVersion;
  final String latestVersion;
  final String releaseNotes;
  final Uri releaseUri;
  final Uri updateUri;
  final AppUpdateDestination destination;
  final Uri? appcastUri;
  final String? packageSha256;

  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.releaseNotes,
    required this.releaseUri,
    required this.updateUri,
    required this.destination,
    this.appcastUri,
    this.packageSha256,
  });

  bool get supportsInAppUpdate =>
      destination == AppUpdateDestination.inAppUpdate;
}

class AppUpdateSessionState {
  final AppUpdateInfo info;
  final AppUpdateStage stage;
  final double? progress;
  final Object? error;
  final String? downloadedInstallerPath;

  const AppUpdateSessionState({
    required this.info,
    this.stage = AppUpdateStage.available,
    this.progress,
    this.error,
    this.downloadedInstallerPath,
  });

  bool get supportsInAppUpdate => info.supportsInAppUpdate;

  bool get isBusy =>
      stage == AppUpdateStage.downloading ||
      stage == AppUpdateStage.extracting ||
      stage == AppUpdateStage.installing;

  bool get isReadyToRestart => stage == AppUpdateStage.readyToRestart;

  AppUpdateSessionState copyWith({
    AppUpdateInfo? info,
    AppUpdateStage? stage,
    double? progress,
    bool clearProgress = false,
    Object? error,
    bool clearError = false,
    String? downloadedInstallerPath,
    bool clearDownloadedInstallerPath = false,
  }) {
    return AppUpdateSessionState(
      info: info ?? this.info,
      stage: stage ?? this.stage,
      progress: clearProgress ? null : progress ?? this.progress,
      error: clearError ? null : error ?? this.error,
      downloadedInstallerPath: clearDownloadedInstallerPath
          ? null
          : downloadedInstallerPath ?? this.downloadedInstallerPath,
    );
  }
}

class AppUpdateCheckResult {
  final AppUpdateCheckStatus status;
  final AppUpdateInfo? updateInfo;
  final Object? error;

  const AppUpdateCheckResult._(this.status, this.updateInfo, [this.error]);

  const AppUpdateCheckResult.available(AppUpdateInfo updateInfo)
    : this._(AppUpdateCheckStatus.available, updateInfo);

  const AppUpdateCheckResult.upToDate()
    : this._(AppUpdateCheckStatus.upToDate, null);

  const AppUpdateCheckResult.failed([Object? error])
    : this._(AppUpdateCheckStatus.failed, null, error);
}

typedef UpdatePackageVerifier = Future<bool> Function(
  String filePath, {
  required String signatureBase64,
  required String publicKeyBase64,
  int? expectedLength,
  String? expectedSha256Hex,
});

class AppUpdateService {
  /// Checks use Romath's own releases and signing key, never upstream OneXray.
  static bool enabled = true;

  static final AppUpdateService _singleton = AppUpdateService._internal();

  factory AppUpdateService() => _singleton;

  AppUpdateService._internal()
    : _client = NetClient(),
      _operatingSystem = Platform.operatingSystem,
      _useSystemExtension = AppHostApi().useSystemExtension,
      _macosUpdater = MacOSAppUpdaterApi(),
      _windowsInstaller = WindowsInstallerEnvironment(),
      _androidUpdater = AndroidAppUpdaterApi(),
      _installAndroidPackage = AndroidAppUpdaterApi().install,
      _ed25519PublicKey = appUpdateEd25519PublicKey,
      _verifyPackage = Ed25519Verifier.verifyFile,
      _updatesDirectoryProvider = _defaultUpdatesDirectory,
      _disconnectBeforeInstall = _defaultDisconnectBeforeInstall,
      _isDisconnectedBeforeInstall = _defaultIsDisconnectedBeforeInstall,
      _launchWindowsInstaller =
          WindowsInstallerEnvironment.launchSilentInstaller,
      _exitForUpdate = _defaultExitForUpdate,
      _notifyReady = _defaultNotifyReady,
      _restrictAppcastHost = true,
      _requiresEnabled = true;

  @visibleForTesting
  AppUpdateService.forTesting({
    required this._client,
    required this._operatingSystem,
    Future<bool> Function()? useSystemExtension,
    MacOSAppUpdaterApi? macosUpdater,
    Future<bool> Function()? macosUpdaterSupported,
    Future<void> Function()? macosStartUpdate,
    Future<void> Function()? macosInstallAndRelaunch,
    Future<void> Function()? macosCancelPendingUpdate,
    Stream<NativeAppUpdateState>? macosStateStream,
    WindowsInstallerEnvironment? windowsInstaller,
    AndroidAppUpdaterApi? androidUpdater,
    Future<bool> Function(String path)? installAndroidPackage,
    String? ed25519PublicKey,
    UpdatePackageVerifier? verifyPackage,
    Future<Directory> Function()? updatesDirectoryProvider,
    Future<void> Function()? disconnectBeforeInstall,
    Future<bool> Function()? isDisconnectedBeforeInstall,
    Future<void> Function(String installerPath)? launchWindowsInstaller,
    Future<void> Function()? exitForUpdate,
    Future<void> Function(String version)? notifyReady,
    this._restrictAppcastHost = true,
  }) : _useSystemExtension =
           useSystemExtension ?? AppHostApi().useSystemExtension,
       _macosUpdater = macosUpdater ?? MacOSAppUpdaterApi(),
       _macosUpdaterSupportedOverride = macosUpdaterSupported,
       _macosStartUpdateOverride = macosStartUpdate,
       _macosInstallAndRelaunchOverride = macosInstallAndRelaunch,
       _macosCancelPendingUpdateOverride = macosCancelPendingUpdate,
       _macosStateStreamOverride = macosStateStream,
       _windowsInstaller = windowsInstaller ?? WindowsInstallerEnvironment(),
       _androidUpdater = androidUpdater ?? AndroidAppUpdaterApi(),
       _installAndroidPackage =
           installAndroidPackage ?? AndroidAppUpdaterApi().install,
       _ed25519PublicKey = ed25519PublicKey ?? appUpdateEd25519PublicKey,
       _verifyPackage = verifyPackage ?? Ed25519Verifier.verifyFile,
       _updatesDirectoryProvider =
           updatesDirectoryProvider ?? _defaultUpdatesDirectory,
       _disconnectBeforeInstall =
           disconnectBeforeInstall ?? _defaultDisconnectBeforeInstall,
       _isDisconnectedBeforeInstall =
           isDisconnectedBeforeInstall ?? _defaultIsDisconnectedBeforeInstall,
       _launchWindowsInstaller =
           launchWindowsInstaller ??
           WindowsInstallerEnvironment.launchSilentInstaller,
       _exitForUpdate = exitForUpdate ?? _defaultExitForUpdate,
       _notifyReady = notifyReady ?? _defaultNotifyReady,
       _requiresEnabled = false;

  final NetClient _client;
  final String _operatingSystem;
  final Future<bool> Function() _useSystemExtension;
  final MacOSAppUpdaterApi _macosUpdater;
  Future<bool> Function()? _macosUpdaterSupportedOverride;
  Future<void> Function()? _macosStartUpdateOverride;
  Future<void> Function()? _macosInstallAndRelaunchOverride;
  Future<void> Function()? _macosCancelPendingUpdateOverride;
  Stream<NativeAppUpdateState>? _macosStateStreamOverride;
  final WindowsInstallerEnvironment _windowsInstaller;
  final AndroidAppUpdaterApi _androidUpdater;
  final Future<bool> Function(String path) _installAndroidPackage;
  final String _ed25519PublicKey;
  final UpdatePackageVerifier _verifyPackage;
  final Future<Directory> Function() _updatesDirectoryProvider;
  final Future<void> Function() _disconnectBeforeInstall;
  final Future<bool> Function() _isDisconnectedBeforeInstall;
  final Future<void> Function(String installerPath) _launchWindowsInstaller;
  final Future<void> Function() _exitForUpdate;
  final Future<void> Function(String version) _notifyReady;
  final bool _restrictAppcastHost;
  final bool _requiresEnabled;

  StreamSubscription<NativeAppUpdateState>? _macosStateSubscription;
  CancelToken? _packageCancelToken;
  Future<void>? _activePackageDownload;
  String? _activePackageVersion;
  AppcastEnclosure? _verifiedEnclosure;
  String? _verifiedPackagePath;
  String? _verifiedPackageSha256;
  String? _notifiedReadyVersion;
  DateTime? _lastProgressEmit;
  double _lastProgressValue = -1;

  static const _githubLatestReleaseApi =
      "https://api.github.com/repos/demchishin360-stack/romath/releases/latest";
  static const _githubLatestReleaseUrl =
      "https://github.com/demchishin360-stack/romath/releases/latest";
  static const _githubLatestAppcastUrl =
      "https://github.com/demchishin360-stack/romath/releases/latest/download/appcast.xml";
  static const _automaticCheckInterval = Duration(days: 1);

  void dispose() {
    _packageCancelToken?.cancel('AppUpdateService disposed');
    _packageCancelToken = null;
    _activePackageDownload = null;
    _activePackageVersion = null;
    unawaited(_macosStateSubscription?.cancel());
    _macosStateSubscription = null;
  }

  Future<AppUpdateCheckResult> checkForUpdate() async {
    if (_requiresEnabled && !enabled) {
      return const AppUpdateCheckResult.upToDate();
    }
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = _parseVersion(packageInfo.version);
      if (currentVersion == null) {
        ygLogger(
          "checkForUpdate invalid current version: ${packageInfo.version}",
        );
        return const AppUpdateCheckResult.failed();
      }

      final releaseJson = await AppEventBus.instance.trackDownload(
        () => _client.getJson(_githubLatestReleaseApi),
      );
      if (releaseJson == null) {
        return const AppUpdateCheckResult.failed();
      }

      final release = _GitHubRelease.fromJson(releaseJson);
      if (release == null) {
        ygLogger("checkForUpdate invalid release json");
        return const AppUpdateCheckResult.failed();
      }

      final latestVersion = _parseVersion(release.tagName);
      if (latestVersion == null) {
        ygLogger("checkForUpdate invalid release tag: ${release.tagName}");
        return const AppUpdateCheckResult.failed();
      }

      if (latestVersion.compareTo(currentVersion) > 0) {
        final target = await _resolveUpdateTarget(release.releaseUri);
        final asset = _package?.asset;
        return AppUpdateCheckResult.available(
          AppUpdateInfo(
            currentVersion: packageInfo.version,
            latestVersion: latestVersion.toString(),
            releaseNotes: release.body,
            releaseUri: release.releaseUri,
            updateUri: target.uri,
            destination: target.destination,
            appcastUri:
                release.assetDownloadUri('appcast.xml') ??
                Uri.parse(_githubLatestAppcastUrl),
            packageSha256: asset == null ? null : release.assetSha256(asset),
          ),
        );
      }
      if (_operatingSystem == 'android') await _deleteInstalledPackages();
      return const AppUpdateCheckResult.upToDate();
    } on DioException catch (error) {
      // GitHub answers 404 until the first release is published.
      if (error.response?.statusCode == 404) {
        return const AppUpdateCheckResult.upToDate();
      }
      ygLogger("checkForUpdate error: $error");
      return AppUpdateCheckResult.failed(error);
    } catch (e) {
      ygLogger("checkForUpdate error: $e");
      return AppUpdateCheckResult.failed(e);
    }
  }

  /// Starts downloading and verifying [updateInfo] in the background when the
  /// channel supports in-app updates (macOS SE or Windows Inno EXE).
  Future<void> prepareUpdateInBackground(AppUpdateInfo updateInfo) async {
    if (!updateInfo.supportsInAppUpdate) {
      AppEventBus.instance.updateAppUpdateSession(
        AppUpdateSessionState(info: updateInfo),
      );
      return;
    }

    final current = AppEventBus.instance.state.appUpdateSession;
    if (current != null &&
        current.info.latestVersion == updateInfo.latestVersion &&
        (current.isReadyToRestart ||
            current.stage == AppUpdateStage.downloading ||
            current.stage == AppUpdateStage.extracting ||
            current.stage == AppUpdateStage.installing)) {
      AppEventBus.instance.updateAppUpdateSession(
        current.copyWith(info: updateInfo),
      );
      if (_activePackageDownload != null) {
        await _activePackageDownload;
      }
      return;
    }

    if (_operatingSystem == 'macos') {
      await _startMacOSUpdate(updateInfo);
      return;
    }

    if (_operatingSystem == 'windows') {
      await _startPackageDownload(updateInfo);
      return;
    }

    AppEventBus.instance.updateAppUpdateSession(
      AppUpdateSessionState(info: updateInfo),
    );
  }

  /// Handles the user's explicit "Update". Android downloads only now, to
  /// save mobile data, and then opens the system installer.
  Future<void> startUpdate(AppUpdateInfo updateInfo) async {
    if (_operatingSystem != 'android' || !updateInfo.supportsInAppUpdate) {
      return prepareUpdateInBackground(updateInfo);
    }
    await _startPackageDownload(updateInfo);
    final session = AppEventBus.instance.state.appUpdateSession;
    if (session != null &&
        session.isReadyToRestart &&
        session.info.latestVersion == updateInfo.latestVersion) {
      await installAndRelaunch();
    }
  }

  /// Installs a downloaded, Ed25519-verified update and restarts Romath.
  Future<void> installAndRelaunch() async {
    final session = AppEventBus.instance.state.appUpdateSession;
    if (session == null || !session.supportsInAppUpdate) {
      throw StateError('No in-app update is available to install');
    }

    if (_operatingSystem == 'macos') {
      AppEventBus.instance.updateAppUpdateSession(
        session.copyWith(
          stage: AppUpdateStage.installing,
          progress: 1.0,
          clearError: true,
        ),
      );
      try {
        await _callMacOSInstallAndRelaunch();
      } catch (error) {
        AppEventBus.instance.updateAppUpdateSession(
          session.copyWith(stage: AppUpdateStage.readyToRestart, error: error),
        );
        rethrow;
      }
      return;
    }

    if (_package != null) {
      await _installPackage(session);
      return;
    }

    throw UnsupportedError('In-app update is not supported on this platform');
  }

  Future<bool> shouldRunAutomaticCheck() async {
    final lastCheck = await PreferencesKey().readAppUpdateLastCheckTimestamp();
    if (lastCheck == null) {
      return true;
    }
    return DateTime.now().difference(lastCheck) >= _automaticCheckInterval;
  }

  Future<void> recordAutomaticCheck() async {
    await PreferencesKey().saveAppUpdateLastCheckTimestamp(DateTime.now());
  }

  Future<bool> shouldShowAutomaticReminder(AppUpdateInfo updateInfo) async {
    final skippedVersion = await PreferencesKey().readAppUpdateSkippedVersion();
    return skippedVersion != updateInfo.latestVersion;
  }

  Future<void> skipVersion(AppUpdateInfo updateInfo) async {
    await PreferencesKey().saveAppUpdateSkippedVersion(
      updateInfo.latestVersion,
    );
    await _cancelPendingUpdate();
    AppEventBus.instance.updateAppUpdateSession(null);
  }

  Future<void> openUpdate(AppUpdateInfo updateInfo) async {
    if (!await launchUrl(updateInfo.updateUri)) {
      throw StateError('Could not open update page');
    }
  }

  Future<void> _cancelPendingUpdate() async {
    if (_operatingSystem == 'macos') {
      try {
        await _callMacOSCancelPendingUpdate();
      } catch (error) {
        ygLogger('cancel macOS pending update failed: $error');
      }
      return;
    }
    if (_package != null) {
      _packageCancelToken?.cancel('Version skipped');
      _packageCancelToken = null;
      _activePackageDownload = null;
      _activePackageVersion = null;
      final installerPath = _verifiedPackagePath;
      _verifiedEnclosure = null;
      _verifiedPackagePath = null;
      _verifiedPackageSha256 = null;
      if (installerPath != null) {
        try {
          final file = File(installerPath);
          if (file.existsSync()) file.deleteSync();
        } catch (_) {}
      }
    }
  }

  // ---------------------------------------------------------------------------
  // macOS SE (Sparkle 2)
  // ---------------------------------------------------------------------------

  void _ensureMacOSListener() {
    if (_macosStateSubscription != null) return;
    final stream = _macosStateStreamOverride ?? _macosUpdater.states;
    _macosStateSubscription = stream.listen(
      _handleMacOSState,
      onError: (Object error) {
        ygLogger('macOS updater state stream error: $error');
      },
    );
  }

  Future<void> _startMacOSUpdate(AppUpdateInfo updateInfo) async {
    _ensureMacOSListener();
    AppEventBus.instance.updateAppUpdateSession(
      AppUpdateSessionState(
        info: updateInfo,
        stage: AppUpdateStage.downloading,
      ),
    );
    try {
      await _callMacOSStartUpdate();
    } catch (error) {
      ygLogger('start macOS Sparkle update failed: $error');
      AppEventBus.instance.updateAppUpdateSession(
        AppUpdateSessionState(
          info: updateInfo,
          stage: AppUpdateStage.failed,
          error: error,
        ),
      );
    }
  }

  void _handleMacOSState(NativeAppUpdateState nativeState) {
    final current = AppEventBus.instance.state.appUpdateSession;
    if (current == null || !current.supportsInAppUpdate) return;

    switch (nativeState.stage) {
      case NativeAppUpdateStage.checking:
        AppEventBus.instance.updateAppUpdateSession(
          current.copyWith(
            stage: AppUpdateStage.downloading,
            clearProgress: true,
            clearError: true,
          ),
        );
      case NativeAppUpdateStage.downloading:
        AppEventBus.instance.updateAppUpdateSession(
          current.copyWith(
            stage: AppUpdateStage.downloading,
            progress: nativeState.progress,
            clearError: true,
          ),
        );
      case NativeAppUpdateStage.extracting:
        AppEventBus.instance.updateAppUpdateSession(
          current.copyWith(
            stage: AppUpdateStage.extracting,
            progress: nativeState.progress,
            clearError: true,
          ),
        );
      case NativeAppUpdateStage.readyToRestart:
        final hasMessage = nativeState.message?.isNotEmpty == true;
        final readyState = current.copyWith(
          stage: AppUpdateStage.readyToRestart,
          progress: 1.0,
          clearError: !hasMessage,
          error: hasMessage ? StateError(nativeState.message!) : null,
        );
        AppEventBus.instance.updateAppUpdateSession(readyState);
        if (!hasMessage) {
          _triggerReadyNotification(readyState.info.latestVersion);
        }
      case NativeAppUpdateStage.installing:
        AppEventBus.instance.updateAppUpdateSession(
          current.copyWith(
            stage: AppUpdateStage.installing,
            progress: 1.0,
            clearError: true,
          ),
        );
      case NativeAppUpdateStage.failed:
        AppEventBus.instance.updateAppUpdateSession(
          current.copyWith(
            stage: AppUpdateStage.failed,
            clearProgress: true,
            error: StateError(
              nativeState.message?.isNotEmpty == true
                  ? nativeState.message!
                  : 'Update download failed',
            ),
          ),
        );
      case NativeAppUpdateStage.upToDate:
        if (!current.isReadyToRestart) {
          AppEventBus.instance.updateAppUpdateSession(
            current.copyWith(
              stage: AppUpdateStage.failed,
              clearProgress: true,
              error: StateError(
                'Update package is not yet published in appcast',
              ),
            ),
          );
        }
      case NativeAppUpdateStage.idle:
        if (current.isBusy) {
          AppEventBus.instance.updateAppUpdateSession(
            current.copyWith(
              stage: AppUpdateStage.available,
              clearProgress: true,
            ),
          );
        }
    }
  }

  Future<bool> _isMacOSUpdaterSupported() async {
    try {
      if (_macosUpdaterSupportedOverride != null) {
        return await _macosUpdaterSupportedOverride!();
      }
      return await _macosUpdater.isSupported();
    } catch (error) {
      ygLogger('probe macOS Sparkle updater support failed: $error');
      return false;
    }
  }

  Future<void> _callMacOSStartUpdate() {
    if (_macosStartUpdateOverride != null) {
      return _macosStartUpdateOverride!();
    }
    return _macosUpdater.startUpdate();
  }

  Future<void> _callMacOSInstallAndRelaunch() {
    if (_macosInstallAndRelaunchOverride != null) {
      return _macosInstallAndRelaunchOverride!();
    }
    return _macosUpdater.installAndRelaunch();
  }

  Future<void> _callMacOSCancelPendingUpdate() {
    if (_macosCancelPendingUpdateOverride != null) {
      return _macosCancelPendingUpdateOverride!();
    }
    return _macosUpdater.cancelPendingUpdate();
  }

  // ---------------------------------------------------------------------------
  // Windows EXE and Android APK (unified Ed25519 appcast verification)
  // ---------------------------------------------------------------------------

  /// The signed package this installation can update from, if any.
  ({String os, String asset})? get _package => switch (_operatingSystem) {
    'windows' => (
      os: _windowsInstaller.appcastOs,
      asset: _windowsInstaller.installerAssetName,
    ),
    'android' => _androidUpdater.package,
    _ => null,
  };

  Future<void> _deleteInstalledPackages() async {
    final directory = await _updatesDirectoryProvider();
    if (await directory.exists()) {
      await _cleanupStalePackages(directory, keepFileName: '');
    }
  }

  Future<void> _startPackageDownload(AppUpdateInfo updateInfo) async {
    if (_activePackageDownload != null &&
        _activePackageVersion == updateInfo.latestVersion) {
      return _activePackageDownload!;
    }
    _packageCancelToken?.cancel('Superseded by newer update check');
    final cancelToken = CancelToken();
    _packageCancelToken = cancelToken;
    _activePackageVersion = updateInfo.latestVersion;

    final task = _runPackageDownload(updateInfo, cancelToken);
    _activePackageDownload = task;
    try {
      await task;
    } finally {
      if (identical(_activePackageDownload, task)) {
        _activePackageDownload = null;
        _activePackageVersion = null;
      }
      if (identical(_packageCancelToken, cancelToken)) {
        _packageCancelToken = null;
      }
    }
  }

  Future<void> _runPackageDownload(
    AppUpdateInfo updateInfo,
    CancelToken cancelToken,
  ) async {
    _lastProgressEmit = null;
    _lastProgressValue = -1;
    AppEventBus.instance.updateAppUpdateSession(
      AppUpdateSessionState(
        info: updateInfo,
        stage: AppUpdateStage.downloading,
        progress: 0.0,
      ),
    );

    try {
      if (!Ed25519Verifier.isValidPublicKeyBase64(_ed25519PublicKey)) {
        throw StateError('Update signature public key is not configured');
      }

      final appcastUrl =
          updateInfo.appcastUri?.toString() ?? _githubLatestAppcastUrl;
      final appcastXml = await _client.getText(appcastUrl, httpsOnly: true);
      if (cancelToken.isCancelled) return;
      if (appcastXml == null || appcastXml.trim().isEmpty) {
        throw StateError('Appcast feed is empty');
      }

      final package = _package!;
      final targetOs = package.os;
      final enclosure = AppcastParser.parseForOs(
        appcastXml,
        targetOs: targetOs,
        restrictToGitHubHost: _restrictAppcastHost,
      );
      if (enclosure == null) {
        throw StateError('No signed appcast enclosure found for $targetOs');
      }

      final enclosureVersion = _parseVersion(enclosure.shortVersion);
      final expectedVersion = _parseVersion(updateInfo.latestVersion);
      if (enclosureVersion == null ||
          expectedVersion == null ||
          enclosureVersion != expectedVersion) {
        throw StateError(
          'Appcast version (${enclosure.shortVersion}) does not match '
          'release version (${updateInfo.latestVersion})',
        );
      }

      final updatesDir = await _updatesDirectoryProvider();
      await updatesDir.create(recursive: true);

      final safeVersion = updateInfo.latestVersion.replaceAll(
        RegExp(r'[^0-9A-Za-z._-]'),
        '_',
      );
      final fileName =
          'Romath-$safeVersion-$targetOs${p.extension(package.asset)}';
      final finalPath = p.join(updatesDir.path, fileName);
      final partPath = '$finalPath.part';

      await _cleanupStalePackages(updatesDir, keepFileName: fileName);
      if (cancelToken.isCancelled) return;

      // Reuse already-downloaded installer only if Ed25519 + length + SHA-256 pass.
      if (File(finalPath).existsSync()) {
        final alreadyValid = await _verifyPackage(
          finalPath,
          signatureBase64: enclosure.edSignature,
          publicKeyBase64: _ed25519PublicKey,
          expectedLength: enclosure.length,
          expectedSha256Hex: updateInfo.packageSha256,
        );
        if (cancelToken.isCancelled) return;
        if (alreadyValid) {
          _markPackageReady(updateInfo, enclosure, finalPath);
          return;
        }
        try {
          File(finalPath).deleteSync();
        } catch (_) {}
      }

      await _client.downloadFile(
        enclosure.downloadUri.toString(),
        partPath,
        cancelToken: cancelToken,
        httpsOnly: true,
        onProgress: (received, total) {
          final denominator = total > 0 ? total : enclosure.length;
          final progress = denominator > 0
              ? (received / denominator).clamp(0.0, 1.0)
              : null;
          _emitPackageProgress(updateInfo, progress);
        },
      );
      if (cancelToken.isCancelled) return;

      AppEventBus.instance.updateAppUpdateSession(
        AppUpdateSessionState(
          info: updateInfo,
          stage: AppUpdateStage.extracting,
          progress: 1.0,
        ),
      );

      final valid = await _verifyPackage(
        partPath,
        signatureBase64: enclosure.edSignature,
        publicKeyBase64: _ed25519PublicKey,
        expectedLength: enclosure.length,
        expectedSha256Hex: updateInfo.packageSha256,
      );
      if (!valid) {
        try {
          final partFile = File(partPath);
          if (partFile.existsSync()) partFile.deleteSync();
        } catch (_) {}
        throw StateError('Downloaded update failed Ed25519 signature check');
      }
      if (cancelToken.isCancelled) return;

      final targetFile = File(finalPath);
      if (targetFile.existsSync()) {
        targetFile.deleteSync();
      }
      await File(partPath).rename(finalPath);

      _markPackageReady(updateInfo, enclosure, finalPath);
    } on DioException catch (error) {
      if (CancelToken.isCancel(error) || cancelToken.isCancelled) {
        return;
      }
      ygLogger('Update download failed: $error');
      AppEventBus.instance.updateAppUpdateSession(
        AppUpdateSessionState(
          info: updateInfo,
          stage: AppUpdateStage.failed,
          error: error,
        ),
      );
    } catch (error) {
      if (cancelToken.isCancelled) return;
      ygLogger('Update preparation failed: $error');
      AppEventBus.instance.updateAppUpdateSession(
        AppUpdateSessionState(
          info: updateInfo,
          stage: AppUpdateStage.failed,
          error: error,
        ),
      );
    }
  }

  void _emitPackageProgress(AppUpdateInfo updateInfo, double? progress) {
    final now = DateTime.now();
    final shouldEmit =
        progress == null ||
        _lastProgressValue < 0 ||
        progress >= 1.0 ||
        (progress - _lastProgressValue).abs() >= 0.02 ||
        _lastProgressEmit == null ||
        now.difference(_lastProgressEmit!) >= const Duration(milliseconds: 250);
    if (!shouldEmit) return;
    _lastProgressEmit = now;
    if (progress != null) _lastProgressValue = progress;
    AppEventBus.instance.updateAppUpdateSession(
      AppUpdateSessionState(
        info: updateInfo,
        stage: AppUpdateStage.downloading,
        progress: progress,
      ),
    );
  }

  void _markPackageReady(
    AppUpdateInfo updateInfo,
    AppcastEnclosure enclosure,
    String installerPath,
  ) {
    _verifiedEnclosure = enclosure;
    _verifiedPackagePath = installerPath;
    _verifiedPackageSha256 = updateInfo.packageSha256;
    AppEventBus.instance.updateAppUpdateSession(
      AppUpdateSessionState(
        info: updateInfo,
        stage: AppUpdateStage.readyToRestart,
        progress: 1.0,
        downloadedInstallerPath: installerPath,
      ),
    );
    // On Android the installer opens at once, so there is nothing to announce.
    if (_operatingSystem != 'android') {
      _triggerReadyNotification(updateInfo.latestVersion);
    }
  }

  Future<void> _installPackage(AppUpdateSessionState session) async {
    final packagePath = session.downloadedInstallerPath ?? _verifiedPackagePath;
    final enclosure = _verifiedEnclosure;
    if (packagePath == null || enclosure == null) {
      throw StateError('No verified update package is ready');
    }

    AppEventBus.instance.updateAppUpdateSession(
      session.copyWith(
        stage: AppUpdateStage.installing,
        progress: 1.0,
        clearError: true,
      ),
    );

    // Re-verify Ed25519 signature right before executing to prevent TOCTOU tampering.
    final bool stillValid;
    try {
      stillValid = await _verifyPackage(
        packagePath,
        signatureBase64: enclosure.edSignature,
        publicKeyBase64: _ed25519PublicKey,
        expectedLength: enclosure.length,
        expectedSha256Hex: _verifiedPackageSha256,
      );
    } catch (error) {
      AppEventBus.instance.updateAppUpdateSession(
        session.copyWith(stage: AppUpdateStage.readyToRestart, error: error),
      );
      rethrow;
    }
    if (!stillValid) {
      try {
        final file = File(packagePath);
        if (file.existsSync()) file.deleteSync();
      } catch (_) {}
      _verifiedEnclosure = null;
      _verifiedPackagePath = null;
      final error = StateError(
        'Downloaded update failed Ed25519 signature verification',
      );
      AppEventBus.instance.updateAppUpdateSession(
        session.copyWith(
          stage: AppUpdateStage.failed,
          clearProgress: true,
          clearDownloadedInstallerPath: true,
          error: error,
        ),
      );
      throw error;
    }

    if (_operatingSystem == 'android') {
      // Android stops the app, and with it the VPN, only when it replaces it.
      try {
        await _installAndroidPackage(packagePath);
        AppEventBus.instance.updateAppUpdateSession(
          session.copyWith(
            stage: AppUpdateStage.readyToRestart,
            clearError: true,
          ),
        );
      } catch (error) {
        AppEventBus.instance.updateAppUpdateSession(
          session.copyWith(stage: AppUpdateStage.readyToRestart, error: error),
        );
        rethrow;
      }
      return;
    }

    // Stop active VPN / elevated core before Inno Setup overwrites files.
    try {
      await _disconnectBeforeInstall();
      if (!await _isDisconnectedBeforeInstall()) {
        throw StateError(
          'Unable to stop the active connection before installing the update',
        );
      }
      await _launchWindowsInstaller(packagePath);
    } catch (error) {
      AppEventBus.instance.updateAppUpdateSession(
        session.copyWith(stage: AppUpdateStage.readyToRestart, error: error),
      );
      rethrow;
    }

    await _exitForUpdate();
  }

  Future<void> _cleanupStalePackages(
    Directory updatesDir, {
    required String keepFileName,
  }) async {
    try {
      await for (final entity in updatesDir.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (name == keepFileName || name == '$keepFileName.part') continue;
        if (const {'.exe', '.apk', '.part'}.contains(p.extension(name))) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  void _triggerReadyNotification(String version) {
    if (_notifiedReadyVersion == version) return;
    _notifiedReadyVersion = version;
    unawaited(
      _notifyReady(version).catchError((Object error) {
        ygLogger('send ready-to-update notification failed: $error');
      }),
    );
  }

  Future<({Uri uri, AppUpdateDestination destination})> _resolveUpdateTarget(
    Uri releaseUri,
  ) async {
    final signed = Ed25519Verifier.isValidPublicKeyBase64(_ed25519PublicKey);
    if (signed &&
        (_operatingSystem == 'android' && _package != null ||
            _operatingSystem == 'windows' &&
                !_windowsInstaller.isMsix &&
                _windowsInstaller.isInnoInstalled())) {
      return (uri: releaseUri, destination: AppUpdateDestination.inAppUpdate);
    }
    if (_operatingSystem == 'macos') {
      final useSystemExtension = await _useSystemExtension();
      if (useSystemExtension && await _isMacOSUpdaterSupported()) {
        return (uri: releaseUri, destination: AppUpdateDestination.inAppUpdate);
      }
    }
    return (uri: releaseUri, destination: AppUpdateDestination.githubRelease);
  }

  Version? _parseVersion(String value) {
    var text = value.trim();
    if (text.startsWith("v") || text.startsWith("V")) {
      text = text.substring(1);
    }
    try {
      return Version.parse(text);
    } catch (_) {
      return null;
    }
  }

  static Future<Directory> _defaultUpdatesDirectory() async {
    final supportDir = await getApplicationSupportDirectory();
    return Directory(p.join(supportDir.path, 'updates'));
  }

  static Future<void> _defaultDisconnectBeforeInstall() async {
    final view = ConnectionCoordinator.instance.state.value;
    if (view.canDisconnect || view.busy) {
      await ConnectionCoordinator.instance.disconnect();
    }
  }

  static Future<bool> _defaultIsDisconnectedBeforeInstall() async {
    return ConnectionCoordinator.instance.state.value.phase ==
        ConnectionPhase.disconnected;
  }

  static Future<void> _defaultExitForUpdate() async {
    ServiceManager.serviceDispose();
    await ServicesBinding.instance.exitApplication(AppExitType.required);
  }

  static Future<void> _defaultNotifyReady(String version) async {
    final message = appLocalizationsNoContext().appUpdateReadyNotification(
      version,
    );
    await NotificationService().pushNotification(message);
  }
}

class _GitHubRelease {
  final String tagName;
  final String body;
  final Uri releaseUri;
  final Map<String, _GitHubReleaseAsset> assets;

  const _GitHubRelease({
    required this.tagName,
    required this.body,
    required this.releaseUri,
    required this.assets,
  });

  Uri? assetDownloadUri(String name) => assets[name]?.downloadUri;

  String? assetSha256(String name) => assets[name]?.sha256Hex;

  static _GitHubRelease? fromJson(Map<String, dynamic> json) {
    final tagName = json["tag_name"];
    if (tagName is! String || tagName.isEmpty) {
      return null;
    }
    final htmlUrl = json["html_url"];
    final releaseUri = htmlUrl is String && htmlUrl.isNotEmpty
        ? Uri.tryParse(htmlUrl)
        : Uri.tryParse(AppUpdateService._githubLatestReleaseUrl);
    if (releaseUri == null) {
      return null;
    }
    final body = json["body"];
    final assets = <String, _GitHubReleaseAsset>{};
    final rawAssets = json["assets"];
    if (rawAssets is List) {
      for (final entry in rawAssets) {
        if (entry is! Map<String, dynamic>) continue;
        final name = entry["name"];
        final url = entry["browser_download_url"];
        if (name is! String || name.isEmpty || url is! String || url.isEmpty) {
          continue;
        }
        final uri = Uri.tryParse(url);
        if (uri == null || !NetClient.isHttpsDownloadUri(uri)) continue;
        String? sha256Hex;
        final digest = entry["digest"];
        if (digest is String && digest.startsWith("sha256:")) {
          final candidate = digest.substring("sha256:".length).trim();
          if (RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(candidate)) {
            sha256Hex = candidate.toLowerCase();
          }
        }
        assets[name] = _GitHubReleaseAsset(
          downloadUri: uri,
          sha256Hex: sha256Hex,
        );
      }
    }
    return _GitHubRelease(
      tagName: tagName,
      body: body is String ? body : "",
      releaseUri: releaseUri,
      assets: assets,
    );
  }
}

class _GitHubReleaseAsset {
  final Uri downloadUri;
  final String? sha256Hex;

  const _GitHubReleaseAsset({required this.downloadUri, this.sha256Hex});
}
