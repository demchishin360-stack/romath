import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:onexray/core/tools/platform.dart';
import 'package:win32/win32.dart';

/// The accent the user already chose for the device: the Android 12+ wallpaper
/// color or the Windows accent.
abstract final class SystemAccent {
  static const channel = MethodChannel('romath/system_accent');

  /// Opaque ARGB, or null where the system does not offer one.
  static Future<int?> read() async {
    try {
      if (AppPlatform.isAndroid) {
        final value = await channel.invokeMethod<int>('read');
        return value == null ? null : 0xFF000000 | (value & 0xFFFFFF);
      }
      if (AppPlatform.isWindows) return _readWindows();
    } catch (_) {
      // The accent is decorative; a preset is always available.
    }
    return null;
  }

  static int? _readWindows() => using((arena) {
    final data = arena<Uint32>();
    final size = arena<Uint32>()..value = sizeOf<Uint32>();
    final result = RegGetValue(
      HKEY_CURRENT_USER,
      arena.pcwstr(r'Software\Microsoft\Windows\DWM'),
      arena.pcwstr('AccentColor'),
      RRF_RT_REG_DWORD,
      null,
      data,
      size,
    );
    if (result != ERROR_SUCCESS) return null;
    // Stored as ABGR.
    final value = data.value;
    return 0xFF000000 |
        (value & 0xFF) << 16 |
        (value & 0xFF00) |
        (value >> 16 & 0xFF);
  });
}
