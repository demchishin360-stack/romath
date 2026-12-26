import 'package:flutter/services.dart';
import 'package:onexray/core/tools/logger.dart';

/// Android's home screen: redraws the widgets and picks the launcher icon.
abstract final class HomeLook {
  static const channel = MethodChannel('romath/home_look');

  static Future<void> refreshWidgets() => _call('widgets');

  /// Takes effect when the user leaves the app.
  static Future<void> setIcon(String name) => _call('icon', name);

  static Future<void> _call(String method, [Object? argument]) async {
    try {
      await channel.invokeMethod<void>(method, argument);
    } catch (error) {
      // Decorative: the previous widget or icon stays.
      ygLogger('Home look "$method" failed: $error');
    }
  }
}
