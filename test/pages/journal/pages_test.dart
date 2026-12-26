import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/journal/awards.dart';
import 'package:onexray/pages/journal/frame.dart';
import 'package:onexray/pages/journal/friend.dart';
import 'package:onexray/pages/journal/map.dart';
import 'package:onexray/pages/journal/month.dart';
import 'package:onexray/pages/journal/reminders.dart';
import 'package:onexray/pages/journal/services.dart';
import 'package:onexray/pages/journal/tiles.dart';
import 'package:onexray/pages/main/navigation.dart';
import 'package:onexray/pages/servers/controller.dart';
import 'package:onexray/pages/shared/share/controller.dart';
import 'package:onexray/pages/shared/share/params.dart';
import 'package:onexray/pages/theme/theme.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/connect/repair.dart';
import 'package:onexray/service/journal/achievements.dart';
import 'package:onexray/service/journal/countries.dart';
import 'package:onexray/service/journal/reminders.dart';
import 'package:onexray/service/journal/services_check.dart';
import 'package:onexray/service/journal/usage.dart';
import 'package:onexray/service/servers/outbound/state_db.dart';
import 'package:onexray/service/settings/language/locale.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show ShadTheme, ShadToaster;
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  late AppDatabase db;
  late ConnectionCoordinator coordinator;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    coordinator = ConnectionCoordinator(database: db);
  });
  tearDown(() async {
    coordinator.dispose();
    await db.close();
  });

  Future<AppLocalizations> pump(
    WidgetTester tester,
    Widget page, {
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    final bus = AppEventBus();
    addTearDown(bus.close);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.light,
        locale: locale,
        localizationsDelegates: AppLocalePolicy.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: TextScaler.linear(scale),
          ),
          child: ShadTheme(
            data: AppTheme.shad(Brightness.light),
            child: ShadToaster(child: child!),
          ),
        ),
        home: page,
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 30));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
    }
    return AppLocalizations.of(tester.element(find.byType(Scaffold).first))!;
  }

  Achievements awards() =>
      Achievements(read: () async => null, write: (_) async {});

  testWidgets('services: off, partly open, another server, all open', (
    tester,
  ) async {
    final host = _Host();
    var closed = {CheckedService.chatGpt};
    final page = ServicesPage(
      coordinator: coordinator,
      host: host,
      usesVpn: () async => true,
      open: (service) async => closed.contains(service) ? null : 80,
    );
    final l = await pump(tester, page);
    expect(find.text(l.servicesOff), findsOneWidget);
    expect(find.byKey(const ValueKey('services-connect')), findsOneWidget);

    coordinator.state.value = const ConnectionView(
      phase: ConnectionPhase.connected,
    );
    await tester.pumpAndSettle();
    expect(find.text(l.servicesSome(5, 6)), findsOneWidget);
    expect(find.text(l.servicesClosed), findsOneWidget);
    final other = find.byKey(const ValueKey('services-other'));
    await tester.ensureVisible(other);
    await tester.tap(other);
    await tester.pumpAndSettle();
    // The fastest answering server, never the current one.
    expect(host.picked, [3]);

    closed = {};
    final again = find.byKey(const ValueKey('services-again'));
    await tester.ensureVisible(again);
    await tester.tap(again);
    await tester.pumpAndSettle();
    expect(find.text(l.servicesAll), findsOneWidget);
    expect(other, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('services admit that nothing can be checked from outside', (
    tester,
  ) async {
    coordinator.state.value = const ConnectionView(
      phase: ConnectionPhase.connected,
    );
    var opened = 0;
    final l = await pump(
      tester,
      ServicesPage(
        coordinator: coordinator,
        usesVpn: () async => false,
        open: (_) async => opened++,
      ),
    );
    expect(find.text(l.servicesOutside), findsOneWidget);
    expect(opened, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a friend gets a code only after a tap', (tester) async {
    final state = awards();
    final params = SharePageParams(ShareType.subscription, 1);
    await tester.runAsync(
      () => db.subscriptionDao.insertRow(
        SubscriptionCompanion.insert(
          name: 'Family',
          url: 'https://example.com/sub',
          timestamp: DateTime(2026),
        ),
      ),
    );
    String? encoded;
    final png = img.encodePng(img.Image(width: 2, height: 2));
    final l = await pump(
      tester,
      FriendPage(
        awards: state,
        loadKeys: () async => [(params: params, name: 'Family')],
        share: (params) => ShareController(
          params,
          database: db,
          qrEncoder: (link) async {
            encoded = link;
            return png;
          },
        ),
      ),
    );
    expect(find.byKey(const ValueKey('friend-code')), findsNothing);
    expect(state.state.value.got, isEmpty);
    await tester.tap(find.byKey(const ValueKey('friend-show')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 30));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
    }
    expect(encoded, startsWith('https://example.com/sub'));
    expect(find.byKey(const ValueKey('friend-code')), findsOneWidget);
    expect(find.text(l.friendKey('Family')), findsOneWidget);
    expect(state.state.value.got, {Achievement.friend});
    final hide = find.byKey(const ValueKey('friend-hide'));
    await tester.ensureVisible(hide);
    await tester.tap(hide);
    await tester.pump();
    expect(find.byKey(const ValueKey('friend-code')), findsNothing);
  });

  testWidgets('the month turns pages and becomes a picture', (tester) async {
    final book = const UsageBook()
        .add(
          DateTime(2026, 11, 3),
          'DE',
          const UsageEntry(seconds: 7200, download: 1 << 30),
        )
        .add(
          DateTime(2026, 12, 8),
          'NL',
          const UsageEntry(seconds: 3600, download: 2 << 30),
        );
    Uint8List? picture;
    final l = await pump(
      tester,
      MonthPage(
        read: () async => book,
        now: () => DateTime(2026, 12, 26),
        country: Countries.fromName,
        export: (png, _) async => picture = png,
      ),
    );
    expect(find.text('NL'), findsOneWidget);
    expect(find.text(l.monthHours(1)), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('month-share')));
      for (var i = 0; i < 100 && picture == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    expect(img.decodePng(picture!)!.width, greaterThan(900));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('month-previous')));
    await tester.pump();
    expect(find.text('DE'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('month-next')));
    await tester.pump();
    expect(find.text('NL'), findsOneWidget);

    await pump(
      tester,
      MonthPage(
        read: () async => const UsageBook(),
        country: Countries.fromName,
      ),
    );
    expect(find.text(l.monthEmpty), findsOneWidget);
    expect(find.byKey(const ValueKey('month-share')), findsNothing);
  });

  testWidgets('the map offers countries and is honest about unknown ones', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final name in ['NL one', 'NL two', 'Berlin', 'Mystery']) {
        await db.coreConfigDao.insertAssetRow(
          outboundCompanion({'tag': name, 'protocol': 'socks'}),
        );
      }
    });
    final controller = ServersController(
      database: db,
      coordinator: coordinator,
    );
    final l = await pump(
      tester,
      ServerMapPage(
        controller: controller,
        countries: ServerCountries(
          lookup: () async => null,
          read: () async => null,
          write: (_) async {},
        ),
        home: const (37.5, 55.7),
      ),
    );
    expect(find.byKey(const ValueKey('map-NL')), findsOneWidget);
    expect(find.byKey(const ValueKey('map-DE')), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNWidgets(2));
    expect(find.text(l.mapHome), findsOneWidget);
    coordinator.state.value = const ConnectionView(
      phase: ConnectionPhase.connected,
    );
    await tester.pump();
    expect(find.text(l.mapUnknown), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(controller.close);
  });

  testWidgets('a new award shows up, can be closed and leaves by itself', (
    tester,
  ) async {
    final state = awards();
    final l = await pump(
      tester,
      AwardNotice(
        awards: state,
        child: const Scaffold(body: SizedBox()),
      ),
    );
    expect(find.byKey(const ValueKey('award-notice')), findsNothing);
    await state.reach(Achievement.firstStart, 1);
    await tester.pump();
    expect(find.text(l.awardFirstStart), findsOneWidget);
    await tester.tap(find.byTooltip(l.prototypeClose));
    await tester.pump();
    expect(find.byKey(const ValueKey('award-notice')), findsNothing);
    await state.reach(Achievement.friend, 1);
    await tester.pump();
    expect(find.text(l.awardFriend), findsOneWidget);
    await tester.pump(AwardNotice.visible);
    await tester.pump();
    expect(find.byKey(const ValueKey('award-notice')), findsNothing);
  });

  testWidgets('the plan note appears in time and stays hidden once closed', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 26);
    String source(int days) => RemindersState(
      plans: [
        RemindedPlan(
          id: 7,
          name: 'Family',
          expire: now.add(Duration(days: days)).millisecondsSinceEpoch ~/ 1000,
        ),
      ],
    ).encode();
    final reminders = Reminders(
      read: () async => source(2),
      write: (_) async {},
    );
    await reminders.load();
    final l = await pump(
      tester,
      Scaffold(
        body: HomePlanBanner(reminders: reminders, now: () => now),
      ),
    );
    expect(find.text(l.reminderEnds(2)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-plan-note-hide')));
    await tester.pump();
    expect(find.text(l.reminderEnds(2)), findsNothing);
  });

  testWidgets('reminder switches save the choice', (tester) async {
    String? saved;
    final reminders = Reminders(
      read: () async => null,
      write: (value) async => saved = value,
    );
    await pump(tester, RemindersPage(reminders: reminders, notifies: true));
    await tester.tap(find.byKey(const ValueKey('reminder-month')));
    await tester.pumpAndSettle();
    expect(RemindersState.decode(saved).enabled, contains(Reminder.month));
    await pump(tester, RemindersPage(reminders: reminders, notifies: false));
    expect(find.byKey(const ValueKey('reminder-month')), findsNothing);
  });

  testWidgets('tiles open their pages; every page fits every language', (
    tester,
  ) async {
    final opened = <AppPageDestination>[];
    final state = awards();
    final book = const UsageBook().add(
      DateTime(2026, 12, 8),
      'A very long server name that needs several lines',
      const UsageEntry(seconds: 720000, download: 987654321987),
    );
    for (final locale in AppLocalizations.supportedLocales) {
      for (final (size, scale) in const [
        (Size(360, 700), 1.4),
        (Size(1200, 760), 1.0),
      ]) {
        for (final page in <Widget>[
          JournalFrame(
            title: '',
            children: [HomeTiles(onOpen: opened.add)],
          ),
          AwardsPage(awards: state),
          MonthPage(
            read: () async => book,
            now: () => DateTime(2026, 12, 26),
            country: Countries.fromName,
          ),
          RemindersPage(reminders: Reminders.instance, notifies: true),
          ServicesPage(coordinator: coordinator),
          FriendPage(
            loadKeys: () async => [
              for (var i = 0; i < 4; i++)
                (
                  params: SharePageParams(ShareType.subscription, i),
                  name: 'Key number $i',
                ),
            ],
          ),
        ]) {
          await pump(tester, page, locale: locale, size: size, scale: scale);
          expect(
            tester.takeException(),
            isNull,
            reason: '$locale $size ${page.runtimeType}',
          );
          if (page is JournalFrame && opened.length < 5) {
            for (final name in [
              'services',
              'server-map',
              'month',
              'friend',
              'awards',
            ]) {
              final tile = find.byKey(ValueKey('home-tile-$name'));
              await tester.ensureVisible(tile);
              await tester.tap(tile);
            }
          }
        }
      }
    }
    expect(opened.take(5), [
      AppPageDestination.services,
      AppPageDestination.serverMap,
      AppPageDestination.month,
      AppPageDestination.friend,
      AppPageDestination.awards,
    ]);
  });
}

class _Host implements RepairHost {
  final _picked = <int>[];
  List<int> get picked => _picked;

  @override
  bool get connected => true;

  @override
  Future<List<RepairServer>> current() async => const [
    RepairServer(id: 1, name: 'One'),
  ];

  @override
  Future<List<RepairServer>> alternatives(Set<int> excluded) async => [
    for (final (id, name) in const [(1, 'One'), (2, 'Two'), (3, 'Three')])
      if (!excluded.contains(id)) RepairServer(id: id, name: name),
  ];

  @override
  Future<Map<int, int>> measure(List<int> ids) async => {
    for (final id in ids) id: id == 3 ? 40 : 90,
  };

  @override
  Future<String?> connect({RepairServer? server}) async {
    _picked.add(server!.id);
    return server.name;
  }

  @override
  Future<RepairPlan?> plan(int sourceId, {bool refresh = false}) async => null;

  @override
  Future<bool> online() async => true;

  @override
  Future<bool?> sitesOpen() async => true;
}
