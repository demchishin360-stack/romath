import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/service/servers/import.dart';
import 'package:onexray/service/servers/key.dart';
import 'package:onexray/service/servers/outbound/state_db.dart';
import 'package:onexray/service/servers/subscription/model.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

CoreConfigCompanion _node(String name) =>
    outboundCompanion({'tag': name, 'protocol': 'socks'});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late KeyImportService keys;
  late Map<String, int> delays;
  var subscribed = const SubscriptionInsertResult(
    status: SubscriptionUpdateResult.downloadFailed,
  );

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final bus = AppEventBus();
    addTearDown(bus.close);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    delays = {};
    keys = KeyImportService(
      database: db,
      import: ServerImportService(
        database: db,
        parse: (text) async => text.startsWith('vless://')
            ? [for (final line in text.split('\n')) _node(line.split('#').last)]
            : throw const FormatException('unknown'),
        validate: (_) async => '',
        schedule: (_) {},
        subscribe: (_) async => subscribed,
      ),
      measure: (ids) async {
        for (final row in await db.select(db.coreConfig).get()) {
          final delay = delays[row.name];
          if (!ids.contains(row.id) || delay == null) continue;
          await (db.update(db.coreConfig)
                ..where((table) => table.id.equals(row.id)))
              .write(CoreConfigCompanion(delay: Value(delay)));
        }
      },
    );
  });

  test('ordinary text is not a key and writes nothing', () async {
    for (final text in ['', '  ', 'hello there', 'купить хлеб']) {
      await expectLater(keys.add(text), throwsA(isA<NotAKeyException>()));
    }
    expect(await db.select(db.coreConfig).get(), isEmpty);
  });

  test('server links are saved once and the fastest one is named', () async {
    delays = {'NL': 90, 'DE': 40};
    const text = 'vless://a#NL\nvless://b#DE\nvless://c#FI';
    final first = await keys.add(text);
    expect(first.count, 3);
    expect(first.duplicate, isFalse);
    expect(first.serverIds, hasLength(3));
    expect(await keys.fastest(first), (name: 'DE', latency: 40));

    final again = await keys.add('  $text  ');
    expect(again.duplicate, isTrue);
    expect(again.count, 3);
    expect(await db.select(db.coreConfig).get(), hasLength(3));
  });

  test('silent servers leave the speed unknown', () async {
    expect(await keys.fastest(await keys.add('vless://a#NL')), isNull);
  });

  test('a subscription without servers reports why', () async {
    await expectLater(
      keys.add('https://example.com/sub'),
      throwsA(
        isA<KeyFailedException>().having(
          (error) => error.result?.status,
          'status',
          SubscriptionUpdateResult.downloadFailed,
        ),
      ),
    );
  });

  test('notes around a subscription link do not spoil it', () async {
    subscribed = const SubscriptionInsertResult(
      status: SubscriptionUpdateResult.success,
      subId: 9,
      count: 4,
    );
    final key = await keys.add('Вот твой ключ:\nhttps://example.com/sub');
    expect(key.count, 4);
    expect(key.duplicate, isFalse);
  });
}
