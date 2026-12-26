import 'package:onexray/core/db/database/constants.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/service/servers/catalog.dart';
import 'package:onexray/service/servers/import.dart';
import 'package:onexray/service/servers/subscription/model.dart';
import 'package:onexray/service/shared/ping/service.dart';

/// The text holds nothing Romath can use.
class NotAKeyException implements Exception {
  const NotAKeyException();
}

/// It looked like a key, but no server came out of it.
class KeyFailedException implements Exception {
  const KeyFailedException([this.result]);

  final SubscriptionInsertResult? result;
}

class KeyImport {
  const KeyImport({
    required this.count,
    this.serverIds = const [],
    this.duplicate = false,
  });

  /// Servers and complete configurations the key brought.
  final int count;

  /// Servers whose speed can be measured.
  final List<int> serverIds;

  /// Everything was already in the app.
  final bool duplicate;
}

/// One pasted text in, working servers out. A key is a subscription link, one
/// or more server links or a configuration; people need not know which.
class KeyImportService {
  KeyImportService({
    AppDatabase? database,
    ServerImportService? import,
    Future<void> Function(List<int>)? measure,
  }) : _database = database,
       _import = import ?? ServerImportService(database: database),
       _measure = measure ?? _ping;

  static const _measured = 15;

  final AppDatabase? _database;
  final ServerImportService _import;
  final Future<void> Function(List<int>) _measure;

  AppDatabase get _db => _database ?? AppDatabase();

  static Future<void> _ping(List<int> ids) => PingService().pingConfigIds(ids);

  Future<ServerCatalog> _catalog() => ServerCatalog.read(_db);

  Future<KeyImport> add(
    String text, {
    SubscriptionFormatConfirmation? confirmOrdinary,
  }) async {
    if (text.trim().isEmpty) throw const NotAKeyException();
    final ServerImportDetection detection;
    try {
      detection = _import.detect(text.trim());
    } on FormatException {
      throw const NotAKeyException();
    }
    final hasLocal = detection.localText.trim().isNotEmpty;
    ServerImportPreview? preview;
    if (hasLocal) {
      try {
        preview = await _import.previewDetected(detection);
      } catch (_) {
        // Notes around a subscription link do not spoil the link itself.
      }
      if (preview?.hasItems == false) preview = null;
      if (preview == null && detection.subscriptions.isEmpty) {
        throw const NotAKeyException();
      }
    }

    final before = await _catalog();
    final knownUrls = {for (final source in before.sources) source.url};
    final knownServers = {for (final row in before.servers) row.data};
    final knownIds = {for (final row in before.servers) row.id};
    var duplicate = detection.subscriptions.every(
      (link) => knownUrls.contains(link.url),
    );

    final sourceIds = <int>{};
    var count = 0;
    SubscriptionInsertResult? failure;
    for (final item in await _import.importSubscriptions(
      detection.subscriptions,
      confirmOrdinary: confirmOrdinary,
    )) {
      if (item.result.success) {
        sourceIds.add(item.result.subId);
        count += item.result.count;
      } else {
        failure = item.result;
      }
    }

    if (preview != null) {
      final repeated =
          preview.raw.isEmpty &&
          preview.customRoutes.isEmpty &&
          preview.geoData.isEmpty &&
          preview.rows.every((row) => knownServers.contains(row.data.value));
      if (repeated) {
        count += preview.count;
        await preview.dispose();
      } else {
        duplicate = false;
        final result = await _import.commit(preview);
        count += result.count + result.rawCount + result.customCount;
      }
    }
    if (count == 0) throw KeyFailedException(failure);

    final after = await _catalog();
    return KeyImport(
      count: count,
      duplicate: duplicate,
      serverIds: [
        for (final row in after.servers)
          if (after.outboundEligible(row) &&
              (sourceIds.contains(row.subId) || !knownIds.contains(row.id)))
            row.id,
      ],
    );
  }

  /// Null while no server answered.
  Future<({String name, int latency})?> fastest(KeyImport key) async {
    final ids = key.serverIds.take(_measured).toList();
    if (ids.isEmpty) return null;
    await _measure(ids);
    final catalog = await _catalog();
    CoreConfigData? best;
    for (final row in catalog.servers) {
      if (ids.contains(row.id) &&
          PingDelayConstants.isSuccessful(row.delay) &&
          (best == null || row.delay < best.delay)) {
        best = row;
      }
    }
    return best == null
        ? null
        : (name: catalog.display(best).name, latency: best.delay);
  }
}
