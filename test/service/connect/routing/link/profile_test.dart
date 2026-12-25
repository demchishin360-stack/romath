import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:onexray/core/model/geo_data_type.dart';
import 'package:onexray/service/connect/routing/custom/state.dart';
import 'package:onexray/service/connect/routing/link/profile.dart';

const _sites = 'https://example.test/geosite.dat';
const _ips = 'https://example.test/geoip.dat';

Map<String, dynamic> _profile([Map<String, dynamic> changes = const {}]) => {
  'Name': 'Example',
  'GlobalProxy': 'true',
  'RemoteDNSType': 'DoH',
  'RemoteDNSDomain': 'https://dns.example/dns-query',
  'RemoteDNSIP': '1.1.1.1',
  'DomesticDNSType': 'DoU',
  'DomesticDNSIP': '9.9.9.9',
  'Geoipurl': _ips,
  'Geositeurl': _sites,
  'DnsHosts': {'dns.example': '1.1.1.1'},
  'RouteOrder': 'block-direct-proxy',
  'DirectSites': ['geosite:home', 'domain:example.org'],
  'DirectIp': ['geoip:home', '10.0.0.0/8'],
  'ProxySites': ['geosite:video@cn'],
  'ProxyIp': <String>[],
  'BlockSites': ['geosite:category-ads', 'geosite:torrent', 'geosite:win-spy'],
  'BlockIp': <String>[],
  'DomainStrategy': 'IPIfNonMatch',
  'FakeDNS': 'false',
  ...changes,
};

String _base64([Map<String, dynamic> changes = const {}]) =>
    base64Encode(utf8.encode(jsonEncode(_profile(changes))));

void main() {
  test('every known link form reaches the same profile', () {
    final encoded = _base64({'Name': 'Профиль ???>>>'});
    for (final text in [
      'happ://routing/onadd/$encoded',
      'INCY://routing/onadd/$encoded',
      '://routing/onadd/$encoded',
      '  happ://routing/onadd/${encoded.replaceAll('=', '')}\n',
      'happ://routing/onadd/${encoded.replaceAll('+', '-').replaceAll('/', '_')}',
      'happ://routing/onadd/${Uri.encodeComponent(encoded)}',
      encoded,
      jsonEncode(_profile({'Name': 'Профиль ???>>>'})),
    ]) {
      final link = RoutingLink.parse(text);
      expect(link.json?['Name'], 'Профиль ???>>>', reason: text);
      expect(link.activate, isTrue);
    }
    expect(RoutingLink.parse('happ://routing/add/$encoded').activate, isFalse);
  });

  test('download addresses must be HTTPS and unwrap GitHub pages', () {
    for (final text in [
      'https://github.com/user/repo/blob/main/a/profile.json',
      'incy://autorouting/onadd/https://github.com/user/repo/blob/main/a/profile.json',
      'happ://routing/onadd/https%3A%2F%2Fgithub.com%2Fuser%2Frepo%2Fblob%2Fmain%2Fa%2Fprofile.json',
    ]) {
      expect(
        '${RoutingLink.parse(text).url}',
        'https://raw.githubusercontent.com/user/repo/main/a/profile.json',
      );
    }
    for (final text in [
      '',
      'hello',
      'vless://id@example.test:443',
      'http://example.test/profile.json',
      'happ://routing/off',
      'happ://routing/onadd/%%%',
      '{"outbounds":[]}',
      '[]',
    ]) {
      expect(
        () => RoutingLink.parse(text),
        throwsFormatException,
        reason: text,
      );
    }
    expect(
      () => RoutingLink.readDocument('https://example.test/next.json'),
      throwsFormatException,
    );
  });

  test('categories use the files of the profile and keep the rule order', () {
    final profile = LinkedRoutingProfile.fromJson(_profile());
    final [ip, site] = profile.assets.map((asset) => asset.fileName).toList()
      ..sort((a, b) => a.endsWith('ip.dat') ? -1 : 1);
    expect(profile.assets.map((asset) => (asset.type, asset.url)).toSet(), {
      (GeoDataType.domain, _sites),
      (GeoDataType.ip, _ips),
    });
    final state = profile.state;
    expect(
      [
        for (final rule in state.rules)
          (rule.action, rule.ruleTag, rule.domain, rule.ip),
      ].map((rule) => '$rule'),
      [
        (
          RoutingRuleAction.block,
          LinkedRoutingProfile.adsRuleTag,
          ['ext:$site:category-ads', 'ext:$site:win-spy'],
          <String>[],
        ),
        (RoutingRuleAction.block, '', ['ext:$site:torrent'], <String>[]),
        (
          RoutingRuleAction.direct,
          '',
          ['ext:$site:home', 'domain:example.org'],
          <String>[],
        ),
        (
          RoutingRuleAction.direct,
          '',
          <String>[],
          ['ext:$ip:home', '10.0.0.0/8'],
        ),
        (RoutingRuleAction.proxy, '', ['ext:$site:video@cn'], <String>[]),
      ].map((rule) => '$rule'),
    );
    expect(
      state.dns.proxyResolvers.single.address,
      'https://dns.example/dns-query',
    );
    expect(state.dns.directResolvers.single.address, '9.9.9.9');
    expect(state.dns.hosts, {'dns.example': '1.1.1.1'});
    // The stored document keeps everything the link brought.
    final restored = RoutingProfileState.fromXrayJson(
      name: state.name,
      xrayJson: state.xrayJson,
    );
    expect(restored.encode(), state.encode());
    expect(restored.dns.hosts, state.dns.hosts);
  });

  test('defaults and older field names stay usable', () {
    final state = LinkedRoutingProfile.fromJson({
      'Name': 'x' * 40,
      'GlobalProxy': false,
      'RemoteDns': '8.8.4.4',
      'DomesticDNSType': 'DoH',
      'DomesticDNSDomain': 'https://dns.example/dns-query',
      'DomesticDns': '9.9.9.9',
      'ProxySites': ['geosite:youtube'],
    }).state;
    expect(state.name, 'x' * 32);
    expect(state.rules.first.domain, ['geosite:youtube']);
    expect(state.rules.last.isDirectRest, isTrue);
    expect(state.dns.proxyResolvers.single.address, '8.8.4.4');
    expect(state.dns.directResolvers.single.address, 'tcp://9.9.9.9');
  });
}
