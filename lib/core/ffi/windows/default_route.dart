import 'dart:ffi';

import 'package:ffi/ffi.dart';

typedef _GetTableNative = Uint32 Function(
  Pointer<Uint8>,
  Pointer<Uint32>,
  Int32,
);
typedef _GetTable = int Function(Pointer<Uint8>, Pointer<Uint32>, int);

/// The parts of an IPv4 route that decide where ordinary traffic leaves.
/// Addresses keep network byte order in a little-endian number, as in Windows.
typedef Ipv4Route = ({
  int destination,
  int mask,
  int gateway,
  int interfaceIndex,
  int metric,
});

/// Returns the interface index of the best default route through a gateway.
///
/// Tunnels attach their default route to the adapter itself or split it into
/// narrower routes, so neither is taken for the real uplink. This Windows table
/// writes such an attached route with one of [localAddresses] as its gateway.
int? uplinkInterfaceIndex(
  Iterable<Ipv4Route> routes, {
  Set<int> localAddresses = const {},
}) {
  Ipv4Route? best;
  for (final route in routes) {
    if (route.destination != 0 ||
        route.mask != 0 ||
        route.gateway == 0 ||
        localAddresses.contains(route.gateway)) {
      continue;
    }
    if (best == null || route.metric < best.metric) best = route;
  }
  return best?.interfaceIndex;
}

/// Converts four address bytes to the form used by [Ipv4Route].
int ipv4RouteAddress(List<int> bytes) =>
    bytes[0] | bytes[1] << 8 | bytes[2] << 16 | bytes[3] << 24;

/// Reads the system's IPv4 routes; empty when Windows refuses.
List<Ipv4Route> readWindowsIpv4Routes() => using((arena) {
  const success = 0, insufficientBuffer = 122;
  // MIB_IPFORWARDROW is fourteen DWORDs after a DWORD count.
  const rowWords = 14;
  final read = DynamicLibrary.open('iphlpapi.dll')
      .lookupFunction<_GetTableNative, _GetTable>('GetIpForwardTable');
  final size = arena<Uint32>()..value = 16384;
  // The table can grow between two calls.
  for (var attempt = 0; attempt < 4; attempt++) {
    final buffer = arena<Uint8>(size.value);
    final result = read(buffer, size, 0);
    if (result == insufficientBuffer) continue;
    if (result != success) return const [];
    final words = buffer.cast<Uint32>();
    return [
      for (var row = 0; row < words[0]; row++)
        (
          destination: words[1 + row * rowWords],
          mask: words[2 + row * rowWords],
          gateway: words[4 + row * rowWords],
          interfaceIndex: words[5 + row * rowWords],
          metric: words[10 + row * rowWords],
        ),
    ];
  }
  return const [];
});
