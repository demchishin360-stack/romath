import 'dart:io';

import 'package:onexray/core/ffi/windows/default_route.dart';
import 'package:onexray/core/tools/json.dart';
import 'package:onexray/core/tools/logger.dart';
import 'package:onexray/service/advanced/platform_policy.dart';

/// Names the physical adapter that probes must use while a tunnel is up, or
/// null when ordinary routing already leaves the computer directly.
///
/// A probe sent into the tunnel reaches the server through itself. REALITY then
/// fails: the tunnel reads the camouflage name and opens the real site instead.
Future<String?> readProbeUplink() async {
  if (!Platform.isWindows) return null;
  try {
    final adapters = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    );
    final tunnelled = adapters.any(
      (adapter) => adapter.addresses.any(
        (address) => address.address == PlatformPolicy.tunIpv4Address,
      ),
    );
    if (!tunnelled) return null;
    final index = uplinkInterfaceIndex(
      readWindowsIpv4Routes(),
      localAddresses: {
        for (final adapter in adapters)
          for (final address in adapter.addresses)
            ipv4RouteAddress(address.rawAddress),
      },
    );
    return adapters
        .where((adapter) => adapter.index == index)
        .firstOrNull
        ?.name;
  } on Object catch (error) {
    ygLogger('read probe uplink failed: $error');
    return null;
  }
}

/// Binds every outbound that dials by itself. Chained outbounds follow the one
/// they dial through, and an explicit interface stays as configured.
String bindOutbounds(String xrayJson, String interface) {
  final root = JsonTool.decoder.convert(xrayJson);
  if (root is! Map<String, dynamic>) return xrayJson;
  final outbounds = root['outbounds'];
  if (outbounds is! List) return xrayJson;
  Map<String, dynamic> child(Map<String, dynamic> parent, String key) {
    final value = parent[key];
    return parent[key] = value is Map<String, dynamic>
        ? value
        : <String, dynamic>{};
  }

  for (final outbound in outbounds.whereType<Map<String, dynamic>>()) {
    final sockopt = child(child(outbound, 'streamSettings'), 'sockopt');
    final dialer = sockopt['dialerProxy'];
    if (dialer is String && dialer.isNotEmpty) continue;
    final existing = sockopt['interface'];
    if (existing is String && existing.isNotEmpty) continue;
    sockopt['interface'] = interface;
  }
  return JsonTool.encoder.convert(root);
}
