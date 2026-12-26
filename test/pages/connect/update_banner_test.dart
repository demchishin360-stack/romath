import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/update_banner.dart';
import 'package:onexray/pages/theme/theme.dart';
import 'package:onexray/service/settings/app_update/service.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

void main() {
  AppUpdateInfo info(String version) => AppUpdateInfo(
    currentVersion: '26.12.5',
    latestVersion: version,
    releaseNotes: '- Map',
    releaseUri: Uri.parse('https://example.com'),
    updateUri: Uri.parse('https://example.com'),
    destination: AppUpdateDestination.inAppUpdate,
  );

  Future<void> pump(WidgetTester tester, Size size, List<String> opened) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        theme: AppTheme.material(Brightness.dark, mobile: true),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: HomeUpdateBanner(
            onOpen: (_, info) => opened.add(info.latestVersion),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'phones show, open and hide the reminder until the next version',
    (tester) async {
      final bus = AppEventBus();
      addTearDown(bus.close);
      final opened = <String>[];
      const banner = ValueKey('home-update-banner');
      await pump(tester, const Size(390, 800), opened);
      expect(find.byKey(banner), findsNothing);

      bus.updateAppUpdateInfo(info('26.12.6'));
      await tester.pumpAndSettle();
      expect(find.text('Доступно обновление 26.12.6'), findsOneWidget);
      expect(find.text('Посмотреть, что нового'), findsOneWidget);
      await tester.tap(find.byKey(banner));
      expect(opened, ['26.12.6']);

      await tester.tap(find.byIcon(LucideIcons.x));
      await tester.pumpAndSettle();
      expect(find.byKey(banner), findsNothing);

      bus.updateAppUpdateSession(AppUpdateSessionState(info: info('26.12.7')));
      await tester.pumpAndSettle();
      expect(find.text('Доступно обновление 26.12.7'), findsOneWidget);
    },
  );

  testWidgets('wide windows leave the reminder to the sidebar', (tester) async {
    final bus = AppEventBus();
    addTearDown(bus.close);
    bus.updateAppUpdateInfo(info('26.12.8'));
    await pump(tester, const Size(1200, 800), []);
    expect(find.byKey(const ValueKey('home-update-banner')), findsNothing);
  });
}
