import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/core/network/client.dart';
import 'package:onexray/core/tools/logger.dart';
import 'package:onexray/service/advanced/xray/geodata/model.dart';
import 'package:onexray/service/advanced/xray/geodata/service.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/connect/routing/custom/editor.dart';
import 'package:onexray/service/connect/routing/custom/service.dart';
import 'package:onexray/service/connect/routing/link/profile.dart';
import 'package:onexray/service/shared/share/configuration_source.dart';
import 'package:onexray/service/shared/share/configuration_transfer.dart';

typedef RoutingLinkResult = ({int id, bool activate});

/// Turns a pasted routing link into a stored custom route with its own data.
class RoutingLinkImporter {
  RoutingLinkImporter({
    AppDatabase? database,
    ConnectionCoordinator? coordinator,
    CustomRoutingEditorService? editor,
    Future<String> Function(Uri url)? download,
    Future<GeoDataImport> Function(List<GeoDataInput>)? prepareAssets,
    Future<void> Function(GeoDataData)? refreshAsset,
    Future<void> Function(GeoDataData)? deleteAsset,
  }) : _db = database ?? AppDatabase(),
       _editor =
           editor ??
           CustomRoutingEditorService(
             database: database,
             coordinator: coordinator,
           ),
       _download = download ?? _downloadText,
       _prepareAssets = prepareAssets ?? GeoDataService().prepareImports,
       _refreshAsset = refreshAsset ?? GeoDataService().updateCustom,
       _deleteAsset = deleteAsset ?? GeoDataService().deleteGeoDat;

  final AppDatabase _db;
  final CustomRoutingEditorService _editor;
  final Future<String> Function(Uri url) _download;
  final Future<GeoDataImport> Function(List<GeoDataInput>) _prepareAssets;
  final Future<void> Function(GeoDataData) _refreshAsset, _deleteAsset;

  static Future<String> _downloadText(Uri url) async =>
      (await NetClient().getText('$url', httpsOnly: true)) ?? '';

  /// Null means that the person declined to reconnect. A profile with the same
  /// name is updated in place, as its link does in the apps it comes from.
  Future<RoutingLinkResult?> add(
    String text, {
    required Future<bool> Function() confirmReconnect,
  }) async {
    final link = RoutingLink.parse(text);
    final json =
        link.json ?? RoutingLink.readDocument(await _download(link.url!));
    final profile = LinkedRoutingProfile.fromJson(json);
    final original = (await _db.routingProfileDao.allRows).firstWhereOrNull(
      (row) =>
          !row.advanced &&
          row.name.trim().toLowerCase() == profile.state.name.toLowerCase(),
    );
    final state = profile.state.copyWith(id: original?.id);
    // Report a full list or an occupied name before downloading megabytes.
    await CustomRoutingService(_db).checkSave(state, original: original);

    final missing = <GeoDataInput>[];
    for (final asset in profile.assets) {
      final row = await _db.geoDataDao.searchRowByName(asset.name);
      if (row == null) {
        missing.add(asset);
        continue;
      }
      try {
        await _refreshAsset(row);
      } on Object catch (error) {
        // Installed data keeps working without its latest version.
        if (!row.installed) rethrow;
        ygLogger('refresh routing link data failed: ${error.runtimeType}');
      }
    }
    final draft = ConfigurationImportDraft(
      ConfigurationContent(
        kind: ConfigurationKind.custom,
        source: ConfigurationSource.parse(state.encode()),
        name: state.name,
        assets: missing,
        routing: state,
      ),
      missing.isEmpty ? null : await _prepareAssets(missing),
    );
    final int? id;
    try {
      id = await _editor.save(
        CustomRoutingEditorDraft(original: original, state: state),
        confirmReconnect: confirmReconnect,
        imported: draft,
      );
    } finally {
      await draft.dispose();
    }
    if (id == null) return null;
    await removeUnusedData();
    return (id: id, activate: link.activate);
  }

  /// Deletes data files that no remaining route mentions.
  Future<void> removeUnusedData() async {
    try {
      final rows = await _db.geoDataDao.allSources;
      final documents = [
        for (final profile in await _db.routingProfileDao.allRows)
          utf8.decode(base64Decode(profile.data)),
        for (final row in await _db.coreConfigDao.allRawRowsWithData)
          if (row.data case final data?) _plain(data),
      ];
      for (final row in rows) {
        if (row.id > 0 &&
            row.name.startsWith(LinkedRoutingProfile.filePrefix) &&
            !documents.any((text) => text.contains('${row.name}.dat'))) {
          await _deleteAsset(row);
        }
      }
    } on Object catch (error) {
      // Leftover files take space but never change routing.
      ygLogger('clean routing link data failed: ${error.runtimeType}');
    }
  }

  static String _plain(String data) {
    try {
      return utf8.decode(base64Decode(data));
    } on FormatException {
      return data;
    }
  }
}
