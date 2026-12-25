import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:onexray/core/ffi/windows/default_route.dart';
import 'package:onexray/core/pigeon/model.dart';
import 'package:onexray/service/shared/ping/batch.dart';
import 'package:onexray/service/shared/ping/state.dart';
import 'package:onexray/service/shared/ping/uplink.dart';

Ipv4Route _route(
  int interfaceIndex, {
  int destination = 0,
  int mask = 0,
  int gateway = 1,
  int metric = 0,
}) => (
  destination: destination,
  mask: mask,
  gateway: gateway,
  interfaceIndex: interfaceIndex,
  metric: metric,
);

void main() {
  test('the uplink is the cheapest default route that has a gateway', () {
    expect(uplinkInterfaceIndex(const []), isNull);
    expect(
      uplinkInterfaceIndex([
        _route(27, gateway: 0), // A tunnel's own default route.
        _route(28, mask: 0x80), // One half of a split default route.
        _route(4, metric: 9257),
        _route(18, metric: 25),
        _route(31, destination: 0x0012AC10, mask: 0xF0FFFF),
      ]),
      18,
    );
    expect(uplinkInterfaceIndex([_route(27, gateway: 0)]), isNull);
    // Windows may report the tunnel's own address as its gateway.
    final tunnel = ipv4RouteAddress([198, 18, 0, 1]);
    expect(tunnel, 0x010012C6);
    expect(
      uplinkInterfaceIndex(
        [_route(27, gateway: tunnel), _route(18, metric: 25)],
        localAddresses: {tunnel},
      ),
      18,
    );
  });

  test('binding covers dialing outbounds and keeps explicit choices', () {
    final bound = jsonDecode(
      bindOutbounds(
        jsonEncode({
          'outbounds': [
            {'tag': 'plain', 'protocol': 'vless'},
            {
              'tag': 'reality',
              'streamSettings': {'security': 'reality'},
            },
            {
              'tag': 'chained',
              'streamSettings': {
                'sockopt': {'dialerProxy': 'plain'},
              },
            },
            {
              'tag': 'chosen',
              'streamSettings': {
                'sockopt': {'interface': 'Wi-Fi'},
              },
            },
          ],
        }),
        'Ethernet',
      ),
    );
    final outbounds = (bound['outbounds'] as List).cast<Map>();
    expect(outbounds.map((outbound) => outbound['streamSettings']), [
      {
        'sockopt': {'interface': 'Ethernet'},
      },
      {
        'security': 'reality',
        'sockopt': {'interface': 'Ethernet'},
      },
      {
        'sockopt': {'dialerProxy': 'plain'},
      },
      {
        'sockopt': {'interface': 'Wi-Fi'},
      },
    ]);
  });

  test('a failed direct probe is retried with ordinary routing', () async {
    final sent = <List<String>>[];
    PingBatchRunner.readUplink = () async => 'Ethernet';
    addTearDown(() => PingBatchRunner.readUplink = null);
    final results = await PingBatchRunner.run(
      [
        for (final tag in ['direct', 'tunnel', 'dead'])
          PingBatchSource('{"outbounds":[{"tag":"$tag"}]}'),
      ],
      PingState(),
      send: (request) async {
        final probes = [
          for (final config in request.configs!)
            (
              tag:
                  jsonDecode(config.xrayJson!)['outbounds'][0]['tag'] as String,
              bound: config.xrayJson!.contains('Ethernet'),
            ),
        ];
        sent.add([for (final probe in probes) '${probe.tag}:${probe.bound}']);
        return PingBatchResponse([
          for (final probe in probes)
            probe.tag == (probe.bound ? 'direct' : 'tunnel')
                ? PingBatchItemResponse(true, 40, null)
                : PingBatchItemResponse(
                    false,
                    10000,
                    probe.bound ? 'direct error' : 'tunnel error',
                  ),
        ]);
      },
    );
    expect(sent, [
      ['direct:true', 'tunnel:true', 'dead:true'],
      ['tunnel:false', 'dead:false'],
    ]);
    expect(results.map((result) => result.success), [true, true, false]);
    expect(results.last.error, 'direct error');
  });
}
