import 'dart:async';
import 'dart:ffi';

import 'package:flutter/services.dart';
import 'package:onexray/core/tools/platform.dart';

/// Android side of app updates: the daily background check, taps on its
/// notification, and handing a verified APK to the system installer.
final class AndroidAppUpdaterApi {
  AndroidAppUpdaterApi({Abi? abi}) : _abi = abi ?? Abi.current();

  static const channel = MethodChannel('romath/app_update');
  static final _openRequests = StreamController<void>.broadcast();

  final Abi _abi;

  /// The signed feed entry and release asset for this device.
  ({String os, String asset})? get package => switch (_abi) {
    Abi.androidArm64 => (
      os: 'android-arm64',
      asset: 'Romath-android-arm64.apk',
    ),
    Abi.androidX64 => (os: 'android-x64', asset: 'Romath-android-x64.apk'),
    _ => null,
  };

  /// Fires when the user taps the update notification while the app runs.
  static Stream<void> get openRequests {
    if (AppPlatform.isAndroid) {
      channel.setMethodCallHandler((call) async {
        if (call.method == 'openUpdate') _openRequests.add(null);
      });
    }
    return _openRequests.stream;
  }

  /// Whether the notification launched the app. Reading clears the request.
  static Future<bool> takeOpenRequest() async {
    if (!AppPlatform.isAndroid) return false;
    return await channel.invokeMethod<bool>('takeOpenRequest') ?? false;
  }

  /// Asks Android to install [path]. Returns false when the user declines.
  /// On success Android replaces the app and this call never completes.
  Future<bool> install(String path) async =>
      await channel.invokeMethod<bool>('install', path) ?? false;
}
