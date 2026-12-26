import 'package:onexray/service/advanced/platform_policy.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:onexray/service/connect/runtime.dart';

/// Whether Romath's own requests use the VPN. The Android app filter may leave
/// the app itself out, and then nothing can be checked from here.
bool appUsesVpn(ConnectionConfiguration configuration) {
  if (connectionPlatform != ConnectionPlatform.android) return true;
  const self = 'app.romath.client';
  final android =
      configuration.policy.toJson()['android'] as Map<String, dynamic>;
  return switch (android['appScope']) {
    'included' => (android['includedAppPackageNames'] as List).contains(self),
    'excluded' => !(android['excludedAppPackageNames'] as List).contains(self),
    _ => true,
  };
}
