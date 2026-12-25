import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/core/pigeon/messages.g.dart';
import 'package:onexray/service/advanced/xray/geodata/model.dart';
import 'package:onexray/service/connect/compiler.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/connect/routing/custom/configuration.dart';
import 'package:onexray/service/connect/routing/custom/editor.dart';
import 'package:onexray/service/connect/routing/custom/service.dart';
import 'package:onexray/service/connect/routing/custom/state.dart';
import 'package:onexray/service/connect/routing/link/importer.dart';
import 'package:onexray/service/connect/routing/region_catalog.dart';
import 'package:onexray/service/connect/runtime_host.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:onexray/service/shared/event_bus/service.dart';

import '../../../../support/fake_geodata_import.dart';

String _link(String name, {String sites = 'a', bool global = true}) =>
    'happ://routing/onadd/${base64Encode(utf8.encode(jsonEncode({
      'Name': name,
      'GlobalProxy': '$global',
      'Geositeurl': 'https://example.test/$sites.dat',
      'DirectSites': ['geosite:home'],
      'DirectIp': ['10.0.0.0/8'],
      'BlockSites': ['geosite:category-ads', 'geosite:torrent'],
    })))}';

void main() {
  late AppDatabase db;
  late RoutingLinkImporter importer;
  late List<String> downloads, refreshed;

  setUp(() async {
    final bus = AppEventBus();
    addTearDown(bus.close);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final coordinator = ConnectionCoordinator(
      database: db,
      readRuntime: () async => null,
      inspect: (_, {observedStatus}) async =>
          const HostConnection(VpnStatus.disconnected),
      prepare: (_, _) async => throw StateError('An import must not connect'),
      start: (_) async => throw StateError('An import must not connect'),
      stop: () async => throw StateError('An import must not disconnect'),
    );
    addTearDown(coordinator.dispose);
    await coordinator.initialize(observe: false, registerReferences: false);
    downloads = [];
    refreshed = [];
    importer = RoutingLinkImporter(
      database: db,
      coordinator: coordinator,
      editor: CustomRoutingEditorService(
        database: db,
        coordinator: coordinator,
        testXray: (_) async => '',
      ),
      download: (url) async => _link('Downloaded'),
      prepareAssets: (inputs) async {
        downloads.addAll(inputs.map((input) => input.url));
        return FakeGeoDataImport(
          writeMetadata: () async {
            for (final GeoDataInput input in inputs) {
              await db.geoDataDao.insertRow(
                GeoDataCompanion.insert(
                  name: input.name,
                  type: input.type.name,
                  url: input.url,
                  timestamp: DateTime(2026),
                  categoryCount: 1,
                  ruleCount: 1,
                ),
              );
            }
          },
        );
      },
      refreshAsset: (row) async => refreshed.add(row.url),
      deleteAsset: (row) async => db.geoDataDao.deleteRow(row.id),
    );
  });

  Future<int> add(String text) async =>
      (await importer.add(text, confirmReconnect: () async => true))!.id;
  Future<List<String>> files() async => [
    for (final row in await db.geoDataDao.allSources)
      if (row.id > 0) row.url,
  ];

  test(
    'the same name updates one route and drops data it left behind',
    () async {
      final first = await add(_link('Mine'));
      expect(downloads, ['https://example.test/a.dat']);
      expect(await add(_link(' MINE ', sites: 'b')), first);
      expect(await files(), ['https://example.test/b.dat']);
      expect(await db.routingProfileDao.allRows, hasLength(1));
      // A shared source is refreshed instead of being stored twice.
      await add(_link('Other', sites: 'b'));
      expect(downloads, hasLength(2));
      expect(refreshed, ['https://example.test/b.dat']);
      await db.routingProfileDao.deleteRow(first);
      await importer.removeUnusedData();
      expect(await files(), ['https://example.test/b.dat']);
    },
  );

  test(
    'a profile address is downloaded once and a full list stays intact',
    () async {
      await add('https://example.test/profile.json');
      expect((await db.routingProfileDao.allRows).single.name, 'Downloaded');
      await add(_link('Two'));
      await add(_link('Three'));
      downloads.clear();
      await expectLater(
        add(_link('Four', sites: 'c')),
        throwsA(
          isA<CustomRoutingEditorException>().having(
            (error) => error.reason,
            'reason',
            'limit',
          ),
        ),
      );
      expect(downloads, isEmpty);
      expect(await db.routingProfileDao.allRows, hasLength(3));
    },
  );

  test(
    'ad rules follow the switch and a direct default ends the list',
    () async {
      Map<String, dynamic> compile(
        RoutingProfileState state, {
        bool ads = false,
      }) => ConnectionCompiler.compile(
        settings: ConnectionSettings(
          trafficMode: TrafficMode.custom,
          smart: SmartRoutingSettings(blockAds: ads),
        ),
        custom: state,
        entries: [
          ResolvedServer(
            id: 1,
            sourceId: 0,
            outbound: const {'protocol': 'freedom', 'tag': 'Server'},
          ),
        ],
        regions: const RegionCatalog.empty(),
        options: RuntimeOptions(
          platform: ConnectionPlatform.android,
          sessionDirectory: '/tmp',
          socksPort: 10808,
          metricsPort: 10809,
        ),
      ).config;
      List<Map<String, dynamic>> rules(Map<String, dynamic> config) =>
          (config['routing']['rules'] as List).cast();
      int blocked(Map<String, dynamic> config) =>
          rules(config).where((rule) => rule['outboundTag'] == 'block').length;

      final row = await db.routingProfileDao.searchRow(
        await add(_link('Mine')),
      );
      final linked = CustomRoutingService.read(row!);
      expect(blocked(compile(linked)), 1);
      expect(blocked(compile(linked, ads: true)), 2);
      expect(compile(linked)['routing']['domainStrategy'], 'IPIfNonMatch');

      final own = RoutingProfileState(name: 'Own');
      expect(blocked(compile(own)), 0);
      expect(rules(compile(own, ads: true)).last['domain'], [
        'geosite:CATEGORY-ADS-ALL',
      ]);

      final direct = compile(
        CustomRoutingService.read(
          (await db.routingProfileDao.searchRow(
            await add(_link('Direct', global: false)),
          ))!,
        ),
      );
      expect(direct['routing']['domainStrategy'], 'IPOnDemand');
      expect(rules(direct).last['network'], 'tcp,udp');
      expect(rules(direct).last['outboundTag'], 'direct');
      final servers = (direct['dns']['servers'] as List).cast<Map>();
      expect(
        servers.lastWhere((server) => server['domains'] != null)['domains'],
        ['regexp:.+'],
      );
    },
  );
}
