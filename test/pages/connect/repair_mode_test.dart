import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/connect_button.dart';
import 'package:onexray/pages/connect/mode_card.dart';
import 'package:onexray/pages/connect/repair/page.dart';
import 'package:onexray/pages/connect/view.dart';
import 'package:onexray/pages/theme/theme.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/connect/repair.dart';
import 'package:onexray/service/settings/language/locale.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show ShadTheme;

Future<AppLocalizations> _pump(
  WidgetTester tester,
  Widget child, {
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
      theme: AppTheme.light,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalePolicy.localizationsDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: TextScaler.linear(scale),
        ),
        child: ShadTheme(data: AppTheme.shad(Brightness.light), child: child!),
      ),
      home: Scaffold(body: child),
    ),
  );
  await tester.pumpAndSettle();
  return AppLocalizations.of(tester.element(find.byType(Scaffold)))!;
}

const _ok = RepairStatus.ok;
const _allOk = {
  RepairCheck.internet: _ok,
  RepairCheck.key: _ok,
  RepairCheck.server: _ok,
  RepairCheck.sites: _ok,
};

void main() {
  Widget repair(RepairProgress progress, List<String> taps) => RepairView(
    progress: progress,
    onAgain: () => taps.add('again'),
    onDone: () => taps.add('done'),
    onKey: () => taps.add('key'),
    onServers: () => taps.add('servers'),
    onCopy: () => taps.add('copy'),
    now: DateTime(2026, 12, 26),
  );

  testWidgets('a switched server is named the right way round', (tester) async {
    final taps = <String>[];
    final l = await _pump(
      tester,
      repair(
        const RepairProgress(
          statuses: _allOk,
          outcome: RepairOutcome.switchedServer,
          previousServer: 'OLD',
          server: 'NEW',
          latency: 44,
        ),
        taps,
      ),
    );
    expect(
      find.text('“OLD” did not answer. You are now connected through “NEW”.'),
      findsOneWidget,
    );
    expect(find.text(l.repairServerOk('NEW', 44)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('repair-done')));
    await tester.tap(find.byKey(const ValueKey('repair-copy')));
    expect(taps, ['done', 'copy']);
  });

  testWidgets('every outcome fits and offers a next step', (tester) async {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final outcome in RepairOutcome.values) {
        final taps = <String>[];
        await _pump(
          tester,
          repair(
            RepairProgress(
              statuses: _allOk,
              outcome: outcome,
              server: 'A very long server name for the narrow screen',
              previousServer: 'Another very long server name',
              latency: 1200,
              plan: RepairPlan(expiresAt: DateTime(2026, 12, 25)),
            ),
            taps,
          ),
          locale: locale,
          size: const Size(340, 600),
          scale: 1.5,
        );
        expect(tester.takeException(), isNull, reason: '$locale $outcome');
        final main = find.byKey(
          ValueKey(outcome.fixed ? 'repair-done' : 'repair-again'),
        );
        await tester.ensureVisible(main);
        await tester.tap(main);
        expect(taps, [outcome.fixed ? 'done' : 'again']);
        final other = find.byKey(const ValueKey('repair-other'));
        expect(other, switch (outcome) {
          RepairOutcome.noServers ||
          RepairOutcome.expired ||
          RepairOutcome.exhausted ||
          RepairOutcome.serversDown ||
          RepairOutcome.sitesBlocked => findsOneWidget,
          _ => findsNothing,
        });
      }
    }
  });

  Widget home({
    ConnectionPhase phase = ConnectionPhase.connected,
    bool trouble = false,
    VoidCallback? onRepair,
  }) => ConnectView(
    view: ConnectionView(phase: phase),
    hasServers: true,
    expert: false,
    raws: const [],
    activeRawId: null,
    location: 'Automatic',
    method: 'Smart',
    onConnection: () {},
    onAddServers: () {},
    onServer: () {},
    onMethod: () {},
    trouble: trouble,
    onRepair: onRepair,
  );

  testWidgets('home offers a repair when sites do not open', (tester) async {
    var opened = 0;
    final l = await _pump(
      tester,
      home(trouble: true, onRepair: () => opened++),
    );
    expect(find.text(l.homeSitesTrouble), findsOneWidget);
    expect(
      tester.widget<HomeConnectButton>(find.byType(HomeConnectButton)).trouble,
      isTrue,
    );
    await tester.tap(find.byKey(const ValueKey('home-repair')));
    expect(opened, 1);

    await _pump(tester, home(onRepair: () => opened++));
    expect(find.text(l.homeSitesTrouble), findsNothing);
    await tester.tap(find.byKey(const ValueKey('home-repair-question')));
    expect(opened, 2);

    await _pump(
      tester,
      home(phase: ConnectionPhase.disconnected, onRepair: () => opened++),
    );
    expect(find.byKey(const ValueKey('home-repair')), findsNothing);
    expect(find.byKey(const ValueKey('home-repair-question')), findsNothing);

    await _pump(tester, home(trouble: true));
    expect(find.byKey(const ValueKey('home-repair')), findsNothing);
  });

  testWidgets('the mode row opens into ready answers', (tester) async {
    final picked = <Object>[];
    Widget card(HomeModeState state) => SingleChildScrollView(
      child: HomeModeCard(
        state: state,
        onSelect: picked.add,
        onChooseApps: () => picked.add('apps'),
        onBlockAds: picked.add,
        onMore: () => picked.add('more'),
      ),
    );
    final l = await _pump(
      tester,
      card(
        const HomeModeState(
          selected: HomeMode.direct,
          regions: ['RU'],
          supportsApps: true,
        ),
      ),
    );
    expect(find.text(l.modeRussianDirect), findsOneWidget);
    expect(find.byKey(const ValueKey('home-mode-all')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('home-mode-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-mode-direct')));
    await tester.tap(find.byKey(const ValueKey('home-mode-all')));
    await tester.tap(find.byKey(const ValueKey('home-mode-apps')));
    await tester.tap(find.byKey(const ValueKey('home-mode-ads')));
    await tester.tap(find.byKey(const ValueKey('home-mode-more')));
    expect(picked, [HomeMode.all, HomeMode.apps, true, 'more']);

    picked.clear();
    await _pump(
      tester,
      card(
        const HomeModeState(
          selected: HomeMode.apps,
          supportsApps: true,
          appCount: 2,
          blockAds: true,
        ),
      ),
    );
    if (find.byKey(const ValueKey('home-mode-ads')).evaluate().isEmpty) {
      await tester.tap(find.byKey(const ValueKey('home-mode-toggle')));
      await tester.pumpAndSettle();
    }
    expect(find.text(l.modeAppsCount(2)), findsOneWidget);
    expect(find.text(l.modeAdsUnavailable), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-mode-ads')));
    await tester.tap(find.byKey(const ValueKey('home-mode-choose-apps')));
    expect(picked, ['apps']);
  });

  test('platforms without an app filter and custom rules', () {
    expect(const HomeModeState(selected: HomeMode.direct).choices, [
      HomeMode.direct,
      HomeMode.all,
    ]);
    expect(
      const HomeModeState(selected: HomeMode.custom).choices,
      contains(HomeMode.custom),
    );
  });
}
