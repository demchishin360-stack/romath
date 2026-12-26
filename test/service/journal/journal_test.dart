import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/journal/achievements.dart';
import 'package:onexray/service/journal/countries.dart';
import 'package:onexray/service/journal/month.dart';
import 'package:onexray/service/journal/reminders.dart';
import 'package:onexray/service/journal/services_check.dart';
import 'package:onexray/service/journal/usage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('usage', () {
    test('days add up, survive a round trip and stay bounded', () {
      var book = const UsageBook();
      final day = DateTime(2026, 12, 26);
      book = book
          .add(day, 'NL', const UsageEntry(seconds: 60, upload: 1, download: 9))
          .add(day, 'NL', const UsageEntry(seconds: 60, download: 10))
          .add(day, 'DE', const UsageEntry(seconds: 30));
      final copy = UsageBook.decode(book.encode());
      expect(copy.days['2026-12-26']!['NL']!.seconds, 120);
      expect(copy.days['2026-12-26']!['NL']!.bytes, 20);
      expect(copy.total.seconds, 150);
      expect(copy.servers, {'NL', 'DE'});
      for (var i = 0; i < 450; i++) {
        book = book.add(
          DateTime(2027, 1, 1 + i),
          'NL',
          const UsageEntry(seconds: 1),
        );
      }
      expect(book.days, hasLength(400));
      expect(book.days.containsKey('2026-12-26'), isFalse);
    });

    test('the Android format is read, damage is not fatal', () {
      final book = UsageBook.decode(
        '{"v":1,"days":{"2026-12-01":{"A":[5,6,7]}}}',
      );
      expect(book.total.bytes, 13);
      for (final bad in ['', '{', '[]', '{"days":{"x":{"A":[1]}}}']) {
        expect(UsageBook.decode(bad).days, isEmpty);
      }
    });

    test('the desktop recorder ignores idle time', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final coordinator = ConnectionCoordinator(database: db);
      addTearDown(db.close);
      addTearDown(coordinator.dispose);
      var writes = 0;
      final recorder = UsageRecorder(
        coordinator: coordinator,
        read: () async => const UsageBook(),
        write: (_) async => writes++,
      )..start();
      await recorder.tick();
      recorder.stop();
      expect(writes, 0);
    });
  });

  test('a month picks its best day, favorite and countries', () {
    var book = const UsageBook();
    void add(int month, int day, String server, int hours, int bytes) =>
        book = book.add(
          DateTime(2026, month, day),
          server,
          UsageEntry(seconds: hours * 3600, download: bytes),
        );
    add(11, 30, 'FI', 50, 999);
    add(12, 1, 'NL-1', 3, 100);
    add(12, 5, 'DE-1', 1, 500);
    add(12, 5, 'NL-1', 2, 10);
    final month = MonthSummary.of(
      book,
      DateTime(2026, 12, 26),
      country: Countries.fromName,
    );
    expect(month.total.seconds, 6 * 3600);
    expect(month.total.bytes, 610);
    expect(month.dayBytes, hasLength(31));
    expect(month.bestDay, 5);
    expect(month.favorite, 'NL-1');
    expect(month.favoriteShare, closeTo(5 / 6, .001));
    expect(month.countries, {'NL', 'DE'});
    expect(month.activeDays, 2);
    expect(MonthSummary.of(book, DateTime(2026, 10)).empty, isTrue);
    expect(MonthSummary.of(book, DateTime(2028, 2)).dayBytes, hasLength(29));
  });

  group('countries', () {
    test('names, flags, cities and codes are recognized', () {
      for (final (name, code) in [
        ('🇳🇱 Fast', 'NL'),
        ('Нидерланды 2', 'NL'),
        ('Germany #1', 'DE'),
        ('vless-Frankfurt-3', 'DE'),
        ('Казахстан, Алматы', 'KZ'),
        ('UK London', 'GB'),
        ('[FI] premium', 'FI'),
        ('US-05', 'US'),
        ('MyVPN-Roma-Test', null),
        ('Brigada', null),
        ('my best server in it', null),
        ('Server 12', null),
      ]) {
        expect(Countries.fromName(name), code, reason: name);
      }
    });

    test('the home point follows the clock', () {
      expect(Countries.home(offset: const Duration(hours: 3), language: 'ru'), (
        37.5,
        55.7,
      ));
      expect(
        Countries.home(
          offset: const Duration(hours: 10),
          language: 'ru',
          country: 'RU',
        ),
        (132, 43),
      );
      expect(Countries.home(offset: const Duration(hours: 1), country: 'DE'), (
        9,
        50,
      ));
      // A German phone in Tokyo is not in Germany.
      expect(
        Countries.home(offset: const Duration(hours: 9), country: 'DE').$1,
        135,
      );
    });

    test('an unnamed country is asked once and remembered', () async {
      String? saved;
      var asked = 0;
      ServerCountries make() => ServerCountries(
        lookup: () async {
          asked++;
          return 'SE';
        },
        read: () async => saved,
        write: (value) async => saved = value,
      );
      final countries = make();
      expect(await countries.learn('Finland'), 'FI');
      expect(asked, 0);
      expect(await countries.learn('Box', stillConnected: () => false), isNull);
      expect(await countries.learn('Box'), 'SE');
      final again = make();
      await again.load();
      expect(again.of('Box'), 'SE');
      expect(await again.learn('Box'), 'SE');
      expect(asked, 2);
    });
  });

  test('awards open once, keep progress and survive a restart', () async {
    String? saved;
    Achievements make() => Achievements(
      read: () async => saved,
      write: (value) async => saved = value,
    );
    final awards = make();
    await awards.connected(DateTime(2026, 12, 26, 14));
    expect(awards.state.value.got, {Achievement.firstStart});
    expect(awards.fresh.value, Achievement.firstStart);
    awards.fresh.value = null;
    await awards.connected(DateTime(2026, 12, 27, 14));
    expect(awards.fresh.value, isNull);
    await awards.connected(DateTime(2026, 12, 28, 1));
    expect(awards.fresh.value, Achievement.nightOwl);
    for (var i = 0; i < 49; i++) {
      await awards.count(Achievement.catLover);
    }
    await awards.reach(Achievement.world, 3);
    await awards.reach(Achievement.world, 2);
    final again = make();
    await again.load();
    expect(again.state.value.value(Achievement.catLover), 49);
    expect(again.state.value.value(Achievement.world), 3);
    expect(again.state.value.got, hasLength(2));
    expect(again.fresh.value, isNull);
    await again.count(Achievement.catLover);
    expect(again.fresh.value, Achievement.catLover);
    await again.clear();
    expect(again.state.value.got, isEmpty);
  });

  test('reminders keep choices and name the plan that ends first', () async {
    String? saved;
    final now = DateTime(2026, 12, 26, 12);
    int at(int days) =>
        now.add(Duration(days: days)).millisecondsSinceEpoch ~/ 1000;
    SubscriptionData plan(int id, int? expire, {int? total, int? used}) =>
        SubscriptionData(
          id: id,
          name: 'Plan $id',
          url: 'https://example.com/$id',
          panel: 'generic',
          mode: 'appManaged',
          hwidEnabled: false,
          timestamp: now,
          expireTimestamp: expire,
          totalBytes: total,
          uploadBytes: used == null ? null : 0,
          downloadBytes: used,
          userInfoUpdatedAt: now,
        );
    final reminders = Reminders(
      read: () async => saved,
      write: (value) async => saved = value,
    );
    await reminders.updatePlans([
      plan(1, at(20)),
      plan(2, at(3)),
      plan(3, at(2), total: 100, used: 95),
      plan(4, at(-1)),
      plan(5, null),
    ]);
    expect(reminders.state.value.plans, hasLength(4));
    expect(reminders.ending(now)!.name, 'Plan 3');
    expect(reminders.ending(now)!.daysLeft(now), 2);
    expect(reminders.ending(now)!.left, closeTo(.05, .001));
    expect(saved, isNot(contains('example.com')));
    await reminders.toggle(Reminder.expiry, on: false);
    expect(reminders.ending(now), isNull);
    final again = RemindersState.decode(saved);
    expect(again.enabled, {Reminder.traffic, Reminder.update});
    expect(again.plans, hasLength(4));
    expect(RemindersState.decode('{').enabled, contains(Reminder.expiry));
  });

  test('an answer is not enough where a service refuses the country', () {
    expect(ServicesCheck.accepts(CheckedService.youtube, 204, ''), isTrue);
    expect(ServicesCheck.accepts(CheckedService.discord, 403, ''), isTrue);
    expect(ServicesCheck.accepts(CheckedService.netflix, 503, ''), isFalse);
    expect(ServicesCheck.accepts(CheckedService.netflix, 451, ''), isFalse);
    expect(
      ServicesCheck.accepts(
        CheckedService.chatGpt,
        403,
        '{"error":{"code":"unsupported_country_region_territory"}}',
      ),
      isFalse,
    );
    expect(ServicesCheck.accepts(CheckedService.chatGpt, 401, '{}'), isTrue);
  });
}
