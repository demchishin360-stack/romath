import 'dart:io';

import 'package:onexray/core/tools/logger.dart';
import 'package:onexray/service/advanced/platform_policy.dart';
import 'package:onexray/service/shared/xray/runtime_inbounds.dart';

/// Adapter name to its addresses.
typedef TunnelAdapters = Map<String, List<String>>;

/// Returns another program's adapter that owns the tunnel address.
///
/// Windows refuses the same address on two adapters. The range is reserved for
/// benchmarks, so its owner is another VPN. Taking a different address would
/// not help: that VPN's narrower routes would keep the traffic while this app
/// reports a working connection.
String? conflictingTunnelAdapter(TunnelAdapters adapters) {
  for (final MapEntry(key: name, value: addresses) in adapters.entries) {
    // Xray reuses a leftover adapter of its own.
    if (name != managedTunName &&
        addresses.contains(PlatformPolicy.tunIpv4Address)) {
      return name;
    }
  }
  return null;
}

/// An unreadable list must not block a start that may well succeed.
Future<TunnelAdapters> readTunnelAdapters() async {
  try {
    return {
      for (final adapter in await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      ))
        adapter.name: [
          for (final address in adapter.addresses) address.address,
        ],
    };
  } on Object catch (error) {
    ygLogger('read network adapters failed: $error');
    return const {};
  }
}
