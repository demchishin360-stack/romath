import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:onexray/core/errors/failure.dart';

import 'package:onexray/core/db/database/constants.dart';
import 'package:onexray/core/pigeon/host_api.dart';
import 'package:onexray/core/pigeon/model.dart';
import 'package:onexray/service/shared/ping/state.dart';
import 'package:onexray/service/shared/ping/uplink.dart';

class PingBatchSource {
  final String xrayJson;
  final String? outboundTag;

  const PingBatchSource(this.xrayJson, {this.outboundTag});
}

class PingBatchResult {
  final bool success;
  final int delay;
  final String error;

  const PingBatchResult(this.success, this.delay, this.error);

  factory PingBatchResult.failed([String error = ""]) =>
      PingBatchResult(false, PingDelayConstants.error, error);

  factory PingBatchResult.fromResponse(PingBatchItemResponse response) {
    if (response.delay == null) {
      return PingBatchResult.failed(response.error ?? "");
    }

    return PingBatchResult(
      response.success ?? false,
      response.delay!,
      response.error ?? "",
    );
  }
}

class PingBatchRunner {
  static const maxBatchSize = 5;

  /// Set once by the running app. Reads the adapter that bypasses a tunnel.
  static Future<String?> Function()? readUplink;

  static Future<List<PingBatchResult>> run(
    List<PingBatchSource> sources,
    PingState pingState, {
    bool warm = false,
    @visibleForTesting
    Future<PingBatchResponse?> Function(PingBatchRequest)? send,
  }) async {
    final uplink = sources.isEmpty ? null : await readUplink?.call();
    if (uplink == null) return _run(sources, pingState, warm: warm, send: send);
    final results = await _run(
      [
        for (final source in sources)
          PingBatchSource(
            bindOutbounds(source.xrayJson, uplink),
            outboundTag: source.outboundTag,
          ),
      ],
      pingState,
      warm: warm,
      send: send,
    );
    // A server name can resolve to an address that only the tunnel knows.
    final failed = [
      for (var index = 0; index < results.length; index++)
        if (!results[index].success) index,
    ];
    if (failed.isEmpty) return results;
    final retried = await _run(
      [for (final index in failed) sources[index]],
      pingState,
      warm: warm,
      send: send,
    );
    final merged = [...results];
    for (final (position, index) in failed.indexed) {
      // Keep the direct error: it describes the server, not the tunnel.
      if (retried[position].success) merged[index] = retried[position];
    }
    return merged;
  }

  static Future<List<PingBatchResult>> _run(
    List<PingBatchSource> sources,
    PingState pingState, {
    required bool warm,
    Future<PingBatchResponse?> Function(PingBatchRequest)? send,
  }) async {
    if (sources.isEmpty) {
      return const [];
    }
    if (sources.length > maxBatchSize) {
      throw ArgumentError.value(
        sources.length,
        "sources.length",
        "Ping batch supports at most $maxBatchSize configs",
      );
    }

    final request = PingBatchRequest(
      sources
          .map(
            (source) => PingBatchItemRequest(
              source.xrayJson,
              outboundTag: source.outboundTag,
            ),
          )
          .toList(growable: false),
      pingState.timeout.toInt(),
      pingState.realUrl,
      warm: warm ? true : null,
    );
    final PingBatchResponse? response;
    try {
      response = await (send ?? AppHostApi().pingBatch)(request);
    } catch (error) {
      return [
        for (final _ in sources) PingBatchResult.failed(failureDetails(error)),
      ];
    }
    final responseResults = response?.results;
    if (responseResults == null || responseResults.length != sources.length) {
      return List.generate(
        sources.length,
        (_) => PingBatchResult.failed(
          'Invalid pingBatch response: result count does not match the request',
        ),
        growable: false,
      );
    }

    return responseResults
        .map(PingBatchResult.fromResponse)
        .toList(growable: false);
  }
}
