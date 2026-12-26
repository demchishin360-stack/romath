import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/servers/controller.dart';
import 'package:onexray/pages/servers/details.dart';
import 'package:onexray/pages/servers/page.dart';
import 'package:onexray/pages/servers/simple_view.dart';
import 'package:onexray/pages/servers/view.dart';
import 'package:onexray/pages/theme/theme.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:onexray/service/servers/outbound/state_db.dart';
import 'package:onexray/service/settings/language/locale.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show ShadTheme, ShadToaster;
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'fixtures/server_test_router.dart';

void main() {
  late AppDatabase db;
  late ConnectionCoordinator coordinator;
  late _Controller controller;
  GoRouter? router;

  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final bus = AppEventBus();
    addTearDown(bus.close);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    coordinator = ConnectionCoordinator(database: db);
    controller = _Controller(database: db, coordinator: coordinator);
  });

  tearDown(() async {
    router?.dispose();
    router = null;
    await controller.close();
    coordinator.dispose();
    await db.close();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
    }
    await tester.pumpAndSettle();
  }

  Future<AppLocalizations> pump(
    WidgetTester tester, {
    required List<(String, int)> servers,
    int favorites = 0,
    Size size = const Size(390, 844),
    double scale = 1,
    Locale locale = const Locale('en'),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final source = await db.subscriptionDao.insertRow(
        SubscriptionCompanion.insert(
          name: 'My key',
          url: 'https://example.com/sub',
          timestamp: DateTime(2026),
        ),
      );
      for (final (index, (name, delay)) in servers.indexed) {
        await db.coreConfigDao.insertAssetRow(
          outboundCompanion({'tag': name, 'protocol': 'socks'}).copyWith(
            delay: Value(delay),
            subId: Value(index.isEven ? source : 0),
            favorite: Value(index < favorites),
          ),
        );
      }
    });
    router = serverTestRouter(
      home: (_) => ServersPage(controller: controller),
      extraRoutes: [
        GoRoute(
          path: 'server-browser',
          builder: (_, state) =>
              ServerBrowserPage(params: state.extra! as ServerBrowserParams),
        ),
        GoRoute(path: 'add-key', builder: (_, _) => const Text('add key')),
      ],
    );
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.material(Brightness.light, mobile: size.width < 720),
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
      ),
    );
    await settle(tester);
    return AppLocalizations.of(tester.element(find.byType(ServersPage)))!;
  }

  Future<void> menu(WidgetTester tester, String item) async {
    await tester.tap(find.byKey(const ValueKey('servers-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('servers-menu-$item')));
    await settle(tester);
  }

  const mixed = [('NL', 90), ('DE', 700), ('US', 1500), ('FI', 10000)];

  testWidgets('servers show plain speed words and no protocol', (tester) async {
    final l = await pump(tester, servers: mixed);
    expect(find.text(l.prototypeAutomaticSelection), findsOneWidget);
    expect(find.text(l.serverFast), findsOneWidget);
    expect(find.text(l.serverMedium), findsOneWidget);
    expect(find.text(l.serverSlow), findsOneWidget);
    expect(find.text(l.serverNoAnswer), findsOneWidget);
    expect(find.textContaining('SOCKS', findRichText: true), findsNothing);
    expect(find.text('My key'), findsOneWidget);
    expect(find.text(l.prototypeManualAdditions), findsOneWidget);
    expect(find.byKey(const ValueKey('servers-search')), findsNothing);
  });

  testWidgets('a tap selects, the dots open details, a header folds', (
    tester,
  ) async {
    final l = await pump(tester, servers: mixed);
    await tester.tap(find.text('NL'));
    await settle(tester);
    expect(controller.chosenKinds, [SelectionKind.server]);
    // Automatic selection is already active, so its card does nothing.
    await tester.tap(find.byKey(const ValueKey('servers-automatic')));
    await settle(tester);
    expect(controller.chosenKinds, [SelectionKind.server]);
    await tester.tap(find.byTooltip('${l.prototypeMoreActions}: NL'));
    await settle(tester);
    expect(find.byType(ServerResourcePage), findsOneWidget);
    // The key stays off the screen until it is asked for.
    const json = ValueKey('server-resource-json-text');
    final reveal = find.byKey(const ValueKey('secret-reveal'));
    expect(find.byKey(json), findsNothing);
    await tester.ensureVisible(reveal);
    await tester.tap(reveal);
    await settle(tester);
    expect(find.byKey(json), findsOneWidget);
    await tester.ensureVisible(reveal);
    await tester.tap(reveal);
    await settle(tester);
    expect(find.byKey(json), findsNothing);
    final source = find.text(l.prototypeSource);
    await tester.ensureVisible(source);
    await settle(tester);
    await tester.tap(source);
    await settle(tester);
    expect(find.text('example.com/•••'), findsOneWidget);
    expect(find.text('https://example.com/sub'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('secret-link-reveal')));
    await settle(tester);
    expect(find.text('https://example.com/sub'), findsOneWidget);
    router!.pop();
    await settle(tester);
    router!.pop();
    await settle(tester);
    await tester.tap(find.text('My key'));
    await settle(tester);
    expect(find.text('NL'), findsNothing);
    expect(find.text('DE'), findsOneWidget);
  });

  testWidgets('the menu holds search, favorites and the full tools', (
    tester,
  ) async {
    final l = await pump(tester, servers: mixed, favorites: 1);
    await menu(tester, 'favorites');
    expect(find.text('NL'), findsOneWidget);
    expect(find.text('DE'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('servers-only-favorites')));
    await settle(tester);
    expect(find.text('DE'), findsOneWidget);

    await menu(tester, 'search');
    await tester.enterText(find.byKey(const ValueKey('servers-search')), 'zz');
    await settle(tester);
    expect(find.text(l.serverNoMatchingResources), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('servers-reset')));
    await settle(tester);
    expect(find.byKey(const ValueKey('servers-search')), findsNothing);
    expect(find.text('NL'), findsOneWidget);

    await menu(tester, 'subscriptions');
    expect(
      tester.widget<ServerBrowser>(find.byType(ServerBrowser)).initialTab,
      ServerBrowserTab.subscriptions,
    );
    router!.pop();
    await settle(tester);
    await menu(tester, 'groups');
    expect(find.byType(ServerManualGroupsPage), findsOneWidget);
    router!.pop();
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('servers-add-key')));
    await tester.tap(find.byKey(const ValueKey('servers-add-key')));
    await settle(tester);
    expect(find.text('add key'), findsOneWidget);
  });

  for (final (locale, size, scale) in const [
    (Locale('ru'), Size(360, 640), 1.6),
    (Locale('fa'), Size(1160, 720), 1.0),
  ]) {
    testWidgets('long lists keep the search visible in $locale', (
      tester,
    ) async {
      await pump(
        tester,
        servers: [for (var i = 0; i < 12; i++) ('Server $i', 40 + i)],
        size: size,
        scale: scale,
        locale: locale,
      );
      expect(find.byKey(const ValueKey('servers-search')), findsOneWidget);
      expect(find.byType(SimpleServerTile), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}

class _Controller extends ServersController {
  _Controller({super.database, super.coordinator});

  final chosenKinds = <SelectionKind>[];

  @override
  Future<void> choose(BuildContext context, ServerSelection selection) async =>
      chosenKinds.add(selection.kind);
}
