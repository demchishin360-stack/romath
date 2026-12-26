import 'dart:convert';
import 'dart:io';

import 'package:onexray/core/network/client.dart';

/// A popular service whose site is opened through the VPN.
enum CheckedService {
  youtube('YouTube', 25, 'https://www.youtube.com/generate_204'),
  telegram('Telegram', 235, 'https://web.telegram.org/'),
  instagram('Instagram', 350, 'https://www.instagram.com/robots.txt'),
  // Answers in every country, and names the ones it does not serve.
  chatGpt(
    'ChatGPT',
    165,
    'https://api.openai.com/compliance/cookie_requirements',
  ),
  discord('Discord', 280, 'https://discord.com/api/v9/gateway'),
  netflix('Netflix', 20, 'https://www.netflix.com/robots.txt');

  const CheckedService(this.label, this.hue, this.url);

  final String label;
  final double hue;
  final String url;
}

abstract final class ServicesCheck {
  static const _limit = Duration(seconds: 8);

  /// Milliseconds until the answer, or null when the service does not open.
  static Future<int?> open(CheckedService service) async {
    final client = NetClient().createHttpClient(connectionTimeout: _limit);
    final watch = Stopwatch()..start();
    try {
      final request = await client
          .getUrl(Uri.parse(service.url))
          .timeout(_limit);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
      final response = await request.close().timeout(_limit);
      final elapsed = watch.elapsedMilliseconds;
      final bytes = <int>[];
      await for (final chunk in response.timeout(_limit)) {
        if (bytes.length < 16384) bytes.addAll(chunk);
      }
      return accepts(
            service,
            response.statusCode,
            utf8.decode(bytes, allowMalformed: true),
          )
          ? elapsed
          : null;
    } on Exception {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static bool accepts(CheckedService service, int status, String body) =>
      status < 500 &&
      status != HttpStatus.unavailableForLegalReasons &&
      !(service == CheckedService.chatGpt &&
          body.contains('unsupported_country'));
}
