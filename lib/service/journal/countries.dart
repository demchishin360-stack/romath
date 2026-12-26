import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:onexray/core/constants/preferences.dart';
import 'package:onexray/core/network/client.dart';

/// Longitude and latitude of roughly the middle of the populated part.
typedef MapPoint = (double, double);

abstract final class Countries {
  static const _table = <String, (MapPoint, String)>{
    'AE': ((54, 24), 'emirates|uae|dubai|эмират|оаэ|дубай'),
    'AL': ((20, 41), 'albania|албани'),
    'AM': ((45, 40), 'armenia|yerevan|армени|ереван'),
    'AR': ((-60, -35), 'argentina|аргентин'),
    'AT': ((15, 48), 'austria|vienna|австри|вена'),
    'AU': ((149, -34), 'australia|sydney|melbourne|австрали|сидней'),
    'AZ': ((49, 40), 'azerbaijan|baku|азербайджан|баку'),
    'BA': ((18, 44), 'bosnia|босни'),
    'BE': ((4, 51), 'belgium|brussels|бельги|брюссел'),
    'BG': ((24, 43), 'bulgaria|sofia|болгари|софия'),
    'BR': ((-47, -22), 'brazil|sao paulo|бразили'),
    'BY': ((28, 54), 'belarus|minsk|беларус|белорус|минск'),
    'CA': ((-79, 44), 'canada|toronto|montreal|канад|торонто|монреал'),
    'CH': ((8, 47), 'switzerland|zurich|швейцари|цюрих'),
    'CL': ((-71, -33), 'chile|чили'),
    'CN': ((116, 35), 'china|китай'),
    'CO': ((-74, 5), 'colombia|колумби'),
    'CY': ((33, 35), 'cyprus|кипр'),
    'CZ': ((14, 50), 'czech|prague|чехи|чешск|прага'),
    'DE': (
      (9, 50),
      'germany|deutschland|frankfurt|berlin|falkenstein|nuremberg|германи|франкфурт|берлин|нюрнберг',
    ),
    'DK': ((12, 56), 'denmark|copenhagen|дани|копенгаген'),
    'EE': ((25, 59), 'estonia|tallinn|эстони|таллин'),
    'EG': ((31, 30), 'egypt|египет|египт'),
    'ES': ((-4, 40), 'spain|madrid|испани|мадрид'),
    'FI': ((25, 61), 'finland|helsinki|финлянд|хельсинки'),
    'FR': ((2, 48), 'france|paris|marseille|франци|париж|марсель'),
    'GB': (
      (-1, 52),
      'united kingdom|britain|england|london|британи|англи|лондон',
    ),
    'GE': ((45, 42), 'tbilisi|грузи|тбилиси'),
    'GR': ((23, 39), 'greece|athens|греци|афины'),
    'HK': ((114, 22), 'hong kong|hongkong|гонконг'),
    'HR': ((16, 45), 'croatia|хорвати'),
    'HU': ((19, 47), 'hungary|budapest|венгри|будапешт'),
    'ID': ((107, -6), 'indonesia|jakarta|индонези|джакарт'),
    'IE': ((-6, 53), 'ireland|dublin|ирланди|дублин'),
    'IL': ((35, 32), 'israel|tel aviv|израил|тель-авив'),
    'IN': ((77, 23), 'mumbai|delhi|bangalore|мумбаи|дели'),
    'IS': ((-20, 64), 'iceland|reykjavik|исланди|рейкьявик'),
    'IT': ((12, 43), 'italy|milan|итали|милан'),
    'JP': ((139, 36), 'japan|tokyo|osaka|япони|токио|осака'),
    'KG': ((74, 42), 'kyrgyz|bishkek|киргиз|кыргыз|бишкек'),
    'KR': ((127, 37), 'korea|seoul|коре|сеул'),
    'KZ': ((72, 48), 'kazakhstan|almaty|astana|казахстан|алматы|астана'),
    'LT': ((24, 55), 'lithuania|vilnius|литв|вильнюс'),
    'LU': ((6, 50), 'luxembourg|люксембург'),
    'LV': ((25, 57), 'latvia|riga|латви|рига'),
    'MD': ((29, 47), 'moldova|chisinau|молдов|молдав|кишин'),
    'ME': ((19, 43), 'montenegro|черногори'),
    'MK': ((22, 42), 'macedonia|македони'),
    'MX': ((-99, 20), 'mexico|мексик'),
    'MY': ((102, 4), 'malaysia|малайзи'),
    'NG': ((7, 9), 'nigeria|нигери'),
    'NL': (
      (5, 52),
      'netherlands|holland|amsterdam|нидерланд|голланди|амстердам',
    ),
    'NO': ((10, 60), 'norway|oslo|норвеги|осло'),
    'NZ': ((175, -38), 'new zealand|новая зеланди'),
    'PH': ((121, 15), 'philippines|manila|филиппин|манила'),
    'PL': ((20, 52), 'poland|warsaw|польш|варшав'),
    'PT': ((-8, 39), 'portugal|lisbon|португали|лиссабон'),
    'RO': ((26, 45), 'romania|bucharest|румыни|бухарест'),
    'RS': ((21, 44), 'serbia|belgrade|серби|белград'),
    'RU': ((37.5, 55.7), 'russia|moscow|petersburg|росси|москва|петербург'),
    'SA': ((46, 24), 'saudi|саудов'),
    'SE': ((16, 60), 'sweden|stockholm|швеци|стокгольм'),
    'SG': ((104, 1), 'singapore|сингапур'),
    'SI': ((15, 46), 'slovenia|словени'),
    'SK': ((18, 48.5), 'slovakia|bratislava|словаки|братислав'),
    'TH': ((101, 14), 'thailand|bangkok|таиланд|тайланд|бангкок'),
    'TR': ((32, 40), 'turkey|turkiye|istanbul|турци|стамбул'),
    'TW': ((121, 24), 'taiwan|taipei|тайван|тайбэй'),
    'UA': ((31, 50), 'ukraine|kyiv|kiev|украин|киев'),
    'US': (
      (-77, 39),
      'united states|usa|america|new york|los angeles|miami|dallas|chicago|seattle|сша|америк|нью-йорк|майами|даллас|чикаго',
    ),
    'UZ': ((66, 41), 'uzbekistan|tashkent|узбекистан|ташкент'),
    'VN': ((106, 16), 'vietnam|hanoi|вьетнам|ханой'),
    'ZA': ((28, -27), 'south africa|юар'),
  };

  static MapPoint? point(String code) => _table[code]?.$1;

  /// Reads a flag, a country, a well-known city or a lone two-letter code.
  static String? fromName(String name) {
    final runes = name.runes.toList();
    for (var i = 0; i + 1 < runes.length; i++) {
      int? letter(int rune) =>
          rune >= 0x1F1E6 && rune <= 0x1F1FF ? rune - 0x1F1E6 + 0x41 : null;
      final a = letter(runes[i]), b = letter(runes[i + 1]);
      if (a != null && b != null) return String.fromCharCodes([a, b]);
    }
    final lower = name.toLowerCase();
    for (final entry in _table.entries) {
      for (final word in entry.value.$2.split('|')) {
        final at = lower.indexOf(word);
        // Words start at a boundary: "Riga" is not inside "Brigada".
        if (at >= 0 &&
            (at == 0 || !RegExp(r'[a-zа-яё]').hasMatch(lower[at - 1]))) {
          return entry.key;
        }
      }
    }
    for (final token in name.split(RegExp(r'[^A-Za-z]+'))) {
      if (token.length != 2 || token != token.toUpperCase()) continue;
      if (token == 'UK') return 'GB';
      if (_table.containsKey(token)) return token;
    }
    return null;
  }

  /// Where the person roughly is, from the clock alone.
  static MapPoint home({
    required Duration offset,
    String? language,
    String? country,
  }) {
    final hours = offset.inMinutes / 60;
    if (country != 'RU' && country != null) {
      final own = point(country);
      // Trust the region only while the clock agrees with it.
      if (own != null && (own.$1 / 15 - hours).abs() < 3.5) return own;
    }
    if (country == 'RU' || language == 'ru') {
      final city = const <int, MapPoint>{
        2: (20.5, 54.7),
        3: (37.5, 55.7),
        4: (50, 53),
        5: (60.6, 56.8),
        6: (73, 55),
        7: (83, 55),
        8: (104, 52),
        9: (129.7, 62),
        10: (132, 43),
        11: (150.8, 59.5),
        12: (158.6, 53),
      }[hours.round()];
      if (city != null) return city;
    }
    return ((hours * 15).clamp(-170.0, 170.0), 45);
  }
}

/// Countries of servers whose names say nothing, learned once per server by
/// asking through the VPN itself.
class ServerCountries {
  ServerCountries({
    Future<String?> Function()? lookup,
    Future<String?> Function()? read,
    Future<void> Function(String)? write,
  }) : _lookup = lookup ?? _askThroughVpn,
       _read = read ?? (() => PreferencesKey().readServerCountries()),
       _write =
           write ?? ((value) => PreferencesKey().saveServerCountries(value));

  static final instance = ServerCountries();

  final Future<String?> Function() _lookup;
  final Future<String?> Function() _read;
  final Future<void> Function(String) _write;

  final known = ValueNotifier<Map<String, String>>(const {});
  Future<void>? _loading;

  Future<void> load() => _loading ??= () async {
    try {
      final source = await _read();
      if (source == null) return;
      known.value = (jsonDecode(source) as Map).cast<String, String>();
    } catch (_) {
      // Learned again on the next connection.
    }
  }();

  String? of(String server) =>
      Countries.fromName(server) ?? known.value[server];

  /// Call only while connected through [server].
  Future<String?> learn(
    String server, {
    bool Function()? stillConnected,
  }) async {
    await load();
    final existing = of(server);
    if (existing != null) return existing;
    final code = await _lookup();
    if (code == null || stillConnected?.call() == false) return null;
    known.value = {...known.value, server: code};
    await _write(jsonEncode(known.value));
    return code;
  }

  Future<void> clear() async {
    known.value = const {};
    await _write('{}');
  }

  static Future<String?> _askThroughVpn() async {
    const limit = Duration(seconds: 8);
    final client = NetClient().createHttpClient(connectionTimeout: limit);
    try {
      final request = await client
          .getUrl(Uri.https('ip-check-perf.radar.cloudflare.com', '/'))
          .timeout(limit);
      final response = await request.close().timeout(limit);
      if (response.statusCode != 200) return null;
      final bytes = <int>[];
      await for (final chunk in response.timeout(limit)) {
        bytes.addAll(chunk);
        if (bytes.length > 65536) return null;
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      final code = decoded is Map ? decoded['country'] : null;
      return code is String && RegExp(r'^[A-Za-z]{2}$').hasMatch(code)
          ? code.toUpperCase()
          : null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
