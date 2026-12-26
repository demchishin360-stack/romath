import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/controller.dart';
import 'package:onexray/pages/launch/setup/page.dart';
import 'package:onexray/pages/servers/key/controller.dart';
import 'package:onexray/pages/theme/theme.dart';
import 'package:onexray/service/connect/runtime.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:onexray/service/advanced/platform_policy.dart';
import 'package:onexray/service/launch/setup.dart';
import 'package:onexray/service/servers/key.dart';
import 'package:onexray/service/servers/subscription/model.dart';
import 'package:onexray/service/settings/language/locale.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show ShadTheme;
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  late _Setup setup;
  late _Keys keys;
  late GoRouter router;

  Future<AppLocalizations> pump(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double scale = 1,
    String? clipboard = 'vless://key',
    bool desktop = false,
  }) async {
    final bus = AppEventBus();
    addTearDown(bus.close);
    ConnectController.connectWhenReady = false;
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = SetupController(service: setup);
    final keyController = KeyController(
      service: keys,
      prepare: controller.prepare,
      readClipboard: () async => clipboard,
      minimumStep: Duration.zero,
    );
    router = GoRouter(
      initialLocation: '/setup',
      routes: [
        GoRoute(
          path: '/setup',
          builder: (_, _) => SetupPage(
            setup: controller,
            keys: keyController,
            desktop: desktop,
          ),
        ),
        GoRoute(path: '/connect', builder: (_, _) => const Text('home')),
        GoRoute(
          path: '/setup/privacy',
          builder: (_, _) => const SetupPrivacyPage(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.light,
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalePolicy.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: TextScaler.linear(scale),
          ),
          child: ShadTheme(
            data: AppTheme.shad(Brightness.light),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return AppLocalizations.of(tester.element(find.byType(SetupPage)))!;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    setup = _Setup();
    keys = _Keys();
  });

  for (final (locale, size, scale) in const [
    (Locale('ru'), Size(390, 844), 1.0),
    (Locale('fa'), Size(360, 640), 1.5),
    (Locale('en'), Size(1160, 688), 1.0),
    (Locale('zh'), Size(844, 390), 1.0),
  ]) {
    testWidgets('paste to connected home in $locale at $size', (tester) async {
      final l = await pump(tester, locale: locale, size: size, scale: scale);
      expect(find.text(l.keyPasteHint), findsOneWidget);
      expect(setup.accepted, isFalse);
      await tap(tester, 'key-paste');
      expect(setup.accepted, isTrue);
      expect(keys.added, ['vless://key']);
      expect(find.text(l.keyReadyTitle), findsOneWidget);
      expect(find.text('Netherlands'), findsOneWidget);
      expect(find.text(l.modeRussianDirect), findsOneWidget);
      await tap(tester, 'home-mode-all');
      await tap(tester, 'setup-connect');
      expect(find.text('home'), findsOneWidget);
      expect(setup.mode, TrafficMode.allVpn);
      expect(ConnectController.connectWhenReady, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('wrong text explains itself and allows another try', (
    tester,
  ) async {
    keys.error = const NotAKeyException();
    final l = await pump(tester);
    await tap(tester, 'key-paste');
    expect(find.text(l.keyWrongTitle), findsOneWidget);
    expect(find.text(l.keyWrongHint), findsOneWidget);
    keys.error = const KeyFailedException();
    await tap(tester, 'key-paste');
    expect(find.text(l.keyFailedTitle), findsOneWidget);
    keys.error = null;
    await tap(tester, 'key-paste');
    expect(find.text(l.keyReadyTitle), findsOneWidget);
  });

  testWidgets('no key: help, privacy and a way into the app', (tester) async {
    final l = await pump(tester);
    await tap(tester, 'setup-privacy');
    expect(find.byType(SetupPrivacyPage), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await tap(tester, 'key-none');
    expect(find.text(l.keyHelpTitle), findsOneWidget);
    await tap(tester, 'key-help-done');
    expect(find.text(l.keyPasteTitle), findsOneWidget);
    await tap(tester, 'key-none');
    await tap(tester, 'key-skip');
    expect(find.text('home'), findsOneWidget);
    expect(keys.added, isEmpty);
    expect(ConnectController.connectWhenReady, isFalse);
  });

  testWidgets('a desktop storage failure offers recovery', (tester) async {
    setup.failure = const SetupFailure('database');
    final l = await pump(tester, desktop: true, size: const Size(1160, 688));
    await tap(tester, 'key-paste');
    expect(keys.added, isEmpty);
    expect(find.text(l.setupOpenDataFolder), findsOneWidget);
    expect(find.text(l.menuBarQuitApp), findsOneWidget);
    await tester.tap(find.text(l.setupOpenDataFolder));
    expect(setup.folders, 1);
    setup.failure = null;
    await tap(tester, 'setup-retry');
    expect(find.text(l.setupOpenDataFolder), findsNothing);
    await tap(tester, 'key-paste');
    expect(find.text(l.keyReadyTitle), findsOneWidget);
  });
}

class _Keys extends KeyImportService {
  Object? error;
  final added = <String>[];

  @override
  Future<KeyImport> add(
    String text, {
    SubscriptionFormatConfirmation? confirmOrdinary,
  }) async {
    if (error != null) throw error!;
    added.add(text);
    return const KeyImport(count: 3, serverIds: [1, 2, 3]);
  }

  @override
  Future<({String name, int latency})?> fastest(KeyImport key) async =>
      (name: 'Netherlands', latency: 38);
}

class _Setup extends SetupService {
  _Setup() : super(platform: ConnectionPlatform.android);

  SetupFailure? failure;
  bool accepted = false;
  int folders = 0;
  TrafficMode? mode;

  @override
  Future<SetupStep> currentStep() async =>
      accepted ? SetupStep.configuration : SetupStep.welcome;

  @override
  Future<void> acceptPrivacy() async => accepted = true;

  @override
  Future<void> prepareLocal() async {
    if (failure != null) throw failure!;
  }

  @override
  Future<ConnectionConfiguration> configuration() async =>
      ConnectionConfiguration();

  @override
  Future<List<String>> regionCodes() async => ['RU'];

  @override
  Future<String?> suggestRegion() async => 'RU';

  @override
  Future<void> openDataFolder() async => folders++;

  @override
  Future<void> finish({
    List<String>? regions,
    CaptureMode? captureMode,
    TrafficMode? trafficMode,
    List<String>? includedApps,
  }) async => mode = trafficMode;
}
