import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:onexray/core/model/geo_data_type.dart';
import 'package:onexray/service/advanced/xray/geodata/model.dart';
import 'package:onexray/service/connect/routing/custom/state.dart';
import 'package:onexray/service/connect/routing/options.dart';

/// What a pasted text asks for: a profile document, or where to download one.
final class RoutingLink {
  const RoutingLink._({this.json, this.url, required this.activate});

  final Map<String, dynamic>? json;
  final Uri? url;

  /// `add` stores a profile, everything else also switches to it.
  final bool activate;

  static const maximumLength = 1024 * 1024;

  static final _link = RegExp(
    r'^(?:[a-z][a-z0-9+.-]*)?://(?:auto)?routing/(on)?add/(.+)$',
    caseSensitive: false,
    dotAll: true,
  );

  /// Accepts Happ and INCY links, a profile URL, Base64 and plain JSON.
  factory RoutingLink.parse(String input) {
    final text = input.trim();
    if (text.isEmpty || text.length > maximumLength) throw _invalid;
    final match = _link.firstMatch(text);
    final activate = match == null || match.group(1) != null;
    final payload = match?.group(2)!.trim() ?? text;
    final decoded = RegExp('^https?%3a', caseSensitive: false).hasMatch(payload)
        ? Uri.decodeComponent(payload)
        : payload;
    if (RegExp('^https?://', caseSensitive: false).hasMatch(decoded)) {
      return RoutingLink._(url: _download(decoded), activate: activate);
    }
    return RoutingLink._(json: _document(payload), activate: activate);
  }

  /// Reads a downloaded file: a nested link, JSON or Base64.
  static Map<String, dynamic> readDocument(String input) {
    final link = RoutingLink.parse(input);
    // One download may not lead to another.
    return link.json ?? (throw _invalid);
  }

  static const _invalid = FormatException('Not a routing profile link');

  static Uri _download(String value) {
    final uri = GeoDataInput.httpsUri(value);
    final path = uri.pathSegments;
    return uri.host == 'github.com' && path.length > 4 && path[2] == 'blob'
        ? uri.replace(
            host: 'raw.githubusercontent.com',
            pathSegments: [...path.take(2), ...path.skip(3)],
          )
        : uri;
  }

  static Map<String, dynamic> _document(String payload) {
    var text = payload;
    if (!text.startsWith('{')) {
      try {
        final compact = Uri.decodeComponent(text)
            .replaceAll(RegExp(r'\s'), '')
            .replaceAll('-', '+')
            .replaceAll('_', '/')
            .replaceAll('=', '');
        text = utf8.decode(
          base64Decode(compact.padRight((compact.length + 3) ~/ 4 * 4, '=')),
        );
      } on Object {
        throw _invalid;
      }
    }
    final Object? value;
    try {
      value = jsonDecode(text);
    } on FormatException {
      throw _invalid;
    }
    if (value is! Map<String, dynamic> ||
        !value.keys.any(
          const {
            'GlobalProxy',
            'DirectSites',
            'DirectIp',
            'ProxySites',
            'ProxyIp',
            'BlockSites',
            'BlockIp',
          }.contains,
        )) {
      throw _invalid;
    }
    return value;
  }
}

/// A Happ/INCY routing profile expressed as an ordinary custom route.
final class LinkedRoutingProfile {
  const LinkedRoutingProfile({required this.state, required this.assets});

  final RoutingProfileState state;

  /// The profile's own category files. Their names depend only on their URL, so
  /// the same source is shared and never replaces the built-in data.
  final List<GeoDataInput> assets;

  /// Rules under this tag work only while ad blocking is switched on.
  static const adsRuleTag = 'link-ads';
  static const filePrefix = 'link-';
  static const _maximumName = 32;

  factory LinkedRoutingProfile.fromJson(Map<String, dynamic> json) {
    String text(String key) => switch (json[key]) {
      final String value => value.trim(),
      _ => '',
    };
    bool flag(String key, {required bool fallback}) => switch (json[key]) {
      final bool value => value,
      final String value when value.trim().isNotEmpty =>
        value.trim().toLowerCase() == 'true',
      _ => fallback,
    };
    List<String> entries(String key) => switch (json[key]) {
      null => const [],
      final List<dynamic> values => [
        for (final value in values)
          if (value is String)
            if (value.trim().isNotEmpty) value.trim(),
      ],
      _ => throw FormatException('$key must be a list'),
    };

    final assets = <GeoDataInput>[];
    List<String> references(List<String> values, GeoDataType type) {
      final prefix = type == GeoDataType.domain ? 'geosite:' : 'geoip:';
      final url = text(type == GeoDataType.domain ? 'Geositeurl' : 'Geoipurl');
      return [
        for (final value in values)
          if (url.isNotEmpty && _category(value, prefix) != null)
            '${value.startsWith('!') ? '!' : ''}'
                'ext:${_asset(assets, url, type)}:${_category(value, prefix)}'
          else
            value,
      ];
    }

    RoutingRuleState? rule(
      RoutingRuleAction action, {
      List<String> domain = const [],
      List<String> ip = const [],
      String tag = '',
    }) => domain.isEmpty && ip.isEmpty
        ? null
        : RoutingRuleState(
            ruleTag: tag,
            domain: references(domain, GeoDataType.domain),
            ip: references(ip, GeoDataType.ip),
            action: action,
          );

    List<RoutingRuleState> group(RoutingRuleAction action, String name) {
      final sites = entries('${name}Sites');
      final ads = action == RoutingRuleAction.block
          ? sites.where(isAdvertising).toList()
          : const <String>[];
      return [
        // Conditions of one rule must all match, so names and addresses need
        // separate rules.
        ?rule(action, domain: ads, tag: adsRuleTag),
        ?rule(
          action,
          domain: sites.where((site) => !ads.contains(site)).toList(),
        ),
        ?rule(action, ip: entries('${name}Ip')),
      ];
    }

    final groups = {
      'block': group(RoutingRuleAction.block, 'Block'),
      'proxy': group(RoutingRuleAction.proxy, 'Proxy'),
      'direct': group(RoutingRuleAction.direct, 'Direct'),
    };
    final order = text('RouteOrder').toLowerCase().split('-');
    final valid =
        order.length == groups.length && order.toSet().containsAll(groups.keys);
    final fakeDns = flag('FakeDNS', fallback: false);
    final name = text('Name').isEmpty ? 'Default' : text('Name');
    final state = RoutingProfileState(
      name: String.fromCharCodes(name.runes.take(_maximumName)).trim(),
      dns: RoutingDnsSettings(
        proxyResolvers: [
          RoutingDnsResolver(address: _resolver(text, 'Remote', '1.1.1.1')),
        ],
        directResolvers: [
          RoutingDnsResolver(address: _resolver(text, 'Domestic', '8.8.8.8')),
        ],
        hosts: _hosts(json['DnsHosts']),
      ),
      fakeDns: fakeDns,
      rules: [
        for (final key in valid ? order : groups.keys) ...groups[key]!,
        if (!flag('GlobalProxy', fallback: true)) RoutingRuleState.directRest(),
      ],
    )..validate();
    return LinkedRoutingProfile(
      state: state,
      assets: List.unmodifiable(assets),
    );
  }

  /// Categories that profiles use for advertising and trackers.
  static bool isAdvertising(String site) => RegExp(
    r'^geosite:(?:.*-)?(?:ads?|adblock|trackers?|tracking|spy)(?:-.*)?(?:@.*)?$',
    caseSensitive: false,
  ).hasMatch(site);

  static String? _category(String value, String prefix) {
    final plain = value.startsWith('!') ? value.substring(1) : value;
    return plain.toLowerCase().startsWith(prefix) &&
            plain.length > prefix.length
        ? plain.substring(prefix.length)
        : null;
  }

  static String _asset(
    List<GeoDataInput> assets,
    String url,
    GeoDataType type,
  ) {
    GeoDataInput.httpsUri(url);
    final digest = sha256.convert(utf8.encode(url)).toString().substring(0, 12);
    final file =
        '$filePrefix$digest-${type == GeoDataType.domain ? 'site' : 'ip'}.dat';
    if (!assets.any((asset) => asset.fileName == file)) {
      assets.add(GeoDataInput(fileName: file, type: type, url: url));
    }
    return file;
  }

  static String _resolver(
    String Function(String) text,
    String role,
    String fallback,
  ) {
    final address = [
      text('${role}DNSIP'),
      text('${role}Dns'),
      fallback,
    ].firstWhere((value) => value.isNotEmpty);
    final url = Uri.tryParse(text('${role}DNSDomain'));
    if (text('${role}DNSType').toLowerCase() != 'doh' ||
        url == null ||
        url.scheme != 'https' ||
        url.host.isEmpty) {
      return address;
    }
    // The proxy resolves the name of a remote server. A direct one would need
    // this very resolver for its own name, so use its address over TCP.
    return role == 'Remote' || InternetAddress.tryParse(url.host) != null
        ? url.toString()
        : 'tcp://$address';
  }

  static Map<String, String> _hosts(Object? value) => value is Map
      ? {
          for (final MapEntry(:key, :value) in value.entries)
            if (key is String && value is String)
              if (key.trim().isNotEmpty && value.trim().isNotEmpty)
                key.trim(): value.trim(),
        }
      : const {};
}
