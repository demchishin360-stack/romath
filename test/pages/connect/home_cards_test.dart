import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/home_cards.dart';
import 'package:onexray/pages/connect/view.dart';
import 'package:onexray/pages/theme/theme.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:onexray/service/servers/subscription/user_info.dart';
import 'package:onexray/service/settings/language/locale.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

const _gib = 1024 * 1024 * 1024;

void main() {
  const servers = [
    HomeServer(
      selection: ServerSelection.automatic(),
      title: 'Automatic selection',
      selected: true,
    ),
    HomeServer(
      selection: ServerSelection.server(7),
      title: 'Amsterdam',
      detail: 'VLESS | REALITY',
      health: 'Fast · 45 ms',
    ),
  ];

  SubscriptionUserInfo info({int? used, int? total, Duration? expires}) =>
      SubscriptionUserInfo(
        uploadBytes: used == null ? null : 0,
        downloadBytes: used,
        totalBytes: total,
        expireTimestamp: expires == null
            ? 0
            : DateTime.now().add(expires).millisecondsSinceEpoch ~/ 1000,
        updatedAt: DateTime(2026, 12, 25, 12),
      );

  Widget screen({
    ConnectionView view = const ConnectionView(),
    List<HomeServer> homeServers = servers,
    List<HomeSubscription> subscriptions = const [],
    String? pendingChange,
    ValueChanged<ServerSelection>? onSelect,
    VoidCallback? onAll,
    VoidCallback? onConnection,
  }) => ConnectView(
    view: view,
    hasServers: true,
    expert: false,
    raws: const [],
    activeRawId: null,
    pendingChange: pendingChange,
    location: 'Plan target',
    method: 'Smart Routing',
    homeServers: homeServers,
    homeSubscriptions: subscriptions,
    onSelectServer: onSelect ?? (_) {},
    onConnection: onConnection ?? () {},
    onAddServers: () {},
    onServer: onAll ?? () {},
    onMethod: () {},
  );

  Widget app(
    Widget child, {
    Locale locale = const Locale('en'),
    double scale = 1,
  }) => MaterialApp(
    theme: AppTheme.light,
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalePolicy.localizationsDelegates,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: ShadTheme(data: AppTheme.shad(Brightness.light), child: child!),
    ),
    home: Scaffold(body: child),
  );

  testWidgets('servers switch directly and the full picker stays available', (
    tester,
  ) async {
    final chosen = <ServerSelection>[];
    var all = 0;
    await tester.pumpWidget(
      app(screen(onSelect: chosen.add, onAll: () => all++)),
    );
    await tester.ensureVisible(find.text('Amsterdam'));
    await tester.tap(find.text('Amsterdam'));
    expect(chosen.single.kind, SelectionKind.server);
    expect(chosen.single.id, 7);
    // The current target is not a command and never reconnects by accident.
    await tester.ensureVisible(find.text('Automatic selection'));
    await tester.tap(find.text('Automatic selection'));
    expect(chosen, hasLength(1));
    final more = find.byKey(const ValueKey('home-all-servers'));
    await tester.ensureVisible(more);
    await tester.tap(more);
    expect(all, 1);
    expect(find.text('Plan target'), findsNothing);
  });

  testWidgets('servers cannot change while a connection change is running', (
    tester,
  ) async {
    var changes = 0;
    for (final (view, pending) in [
      (const ConnectionView(phase: ConnectionPhase.connecting), null),
      (const ConnectionView(), 'selection'),
    ]) {
      await tester.pumpWidget(
        app(
          screen(
            view: view,
            pendingChange: pending,
            onSelect: (_) => changes++,
            onAll: () => changes++,
          ),
        ),
      );
      await tester.pump();
      await tester.ensureVisible(find.text('Amsterdam'));
      await tester.tap(find.text('Amsterdam'), warnIfMissed: false);
      await tester.ensureVisible(
        find.byKey(const ValueKey('home-all-servers')),
      );
      await tester.tap(
        find.byKey(const ValueKey('home-all-servers')),
        warnIfMissed: false,
      );
    }
    expect(changes, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('measured servers show milliseconds and can be tested again', (
    tester,
  ) async {
    var measured = 0;
    Widget card({required bool measuring}) => app(
      HomeServersCard(
        servers: const [
          HomeServer(
            selection: ServerSelection.server(7),
            title: 'Amsterdam',
            health: 'Fast · 45 ms',
            latency: 45,
          ),
          HomeServer(
            selection: ServerSelection.server(8),
            title: 'Paris',
            health: 'Test failed',
          ),
        ],
        measuring: measuring,
        onMeasure: () => measured++,
        onSelect: (_) {},
        onAll: () {},
      ),
    );
    final button = find.byKey(const ValueKey('home-measure-latency'));
    await tester.pumpWidget(card(measuring: false));
    expect(find.text('45 ms'), findsOneWidget);
    expect(find.text('Fast · 45 ms'), findsNothing);
    expect(find.text('Test failed'), findsOneWidget);
    await tester.tap(button);
    expect(measured, 1);
    await tester.pumpWidget(card(measuring: true));
    await tester.tap(button);
    expect(measured, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('complete configurations keep the plan row without a list', (
    tester,
  ) async {
    await tester.pumpWidget(app(screen(homeServers: const [])));
    expect(find.byType(HomeServersCard), findsNothing);
    expect(find.text('Plan target'), findsOneWidget);
  });

  testWidgets('a plan shows remaining traffic, usage and expiry', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        screen(
          subscriptions: [
            HomeSubscription(
              name: 'My plan',
              info: info(
                used: 25 * _gib,
                total: 100 * _gib,
                expires: const Duration(days: 20, hours: -1),
              ),
            ),
          ],
        ),
      ),
    );
    expect(find.text('My plan'), findsOneWidget);
    expect(find.textContaining('75 GB'), findsOneWidget);
    expect(find.textContaining('25 GB'), findsOneWidget);
    expect(find.text('Expires in 20 days'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      .25,
    );
  });

  testWidgets('unlimited, spent, expired and unreported plans stay truthful', (
    tester,
  ) async {
    Future<AppLocalizations> pump(SubscriptionUserInfo? value) async {
      await tester.pumpWidget(
        app(
          screen(
            subscriptions: [HomeSubscription(name: 'Plan', info: value)],
          ),
        ),
      );
      return AppLocalizations.of(tester.element(find.byType(ConnectView)))!;
    }

    var l = await pump(info(used: _gib, total: 0));
    expect(find.text(l.subscriptionPackageUnlimited), findsOneWidget);
    expect(find.text(l.subscriptionPackageNoExpiry), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    l = await pump(
      info(used: 2 * _gib, total: _gib, expires: const Duration(days: -1)),
    );
    expect(find.text(l.subscriptionPackageExhausted), findsOneWidget);
    expect(find.text(l.subscriptionPackageExpired), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      1,
    );

    l = await pump(null);
    expect(find.text(l.homeSubscriptionNoData), findsOneWidget);
    expect(find.text(l.subscriptionPackageUnlimited), findsNothing);
  });

  testWidgets('layout fits phones, desktops, long names and large text', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final long = 'Very long provider name ' * 6;
    for (final locale in AppLocalizations.supportedLocales) {
      for (final (width, scale) in [
        (320.0, 1.0),
        (390.0, 2.0),
        (900.0, 1.0),
        (1160.0, 1.3),
      ]) {
        await tester.binding.setSurfaceSize(Size(width, 900));
        await tester.pumpWidget(
          app(
            screen(
              homeServers: [
                ...servers,
                HomeServer(
                  selection: const ServerSelection.server(8),
                  title: long,
                  detail: long,
                  health: 'Available · 1200 ms',
                ),
              ],
              subscriptions: [
                HomeSubscription(
                  name: long,
                  info: info(
                    used: 95 * _gib,
                    total: 100 * _gib,
                    expires: const Duration(days: 2),
                  ),
                ),
              ],
            ),
            locale: locale,
            scale: scale,
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$locale $width $scale');
        final status = tester.getRect(
          find.byKey(const ValueKey('connection-status')),
        );
        final list = tester.getRect(find.byType(HomeServersCard));
        if (width == 900) {
          expect(list.overlaps(status), isFalse);
          expect(list.top, lessThan(status.bottom + 200));
          expect(list.width, lessThan(width * .7));
        } else if (width < 640) {
          expect(list.top, greaterThan(status.bottom));
          expect(list.width, closeTo(status.width, .01));
        }
      }
    }
  });
}
