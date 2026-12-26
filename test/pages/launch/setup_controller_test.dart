import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/constants/preferences.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/pages/connect/controller.dart';
import 'package:onexray/pages/connect/mode_card.dart';
import 'package:onexray/pages/launch/setup/controller.dart';
import 'package:onexray/service/advanced/platform_policy.dart';
import 'package:onexray/service/connect/runtime.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:onexray/service/launch/setup.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  setUp(() async {
    await SharedPreferencesAsync().clear();
    ConnectController.connectWhenReady = false;
  });

  test('nothing is prepared before the person acts', () async {
    final service = _SetupService();
    final controller = SetupController(service: service);
    addTearDown(controller.close);
    await _idle(controller);
    expect(service.preparations, 0);
    expect(service.step, SetupStep.welcome);

    expect(await controller.prepare(), isTrue);
    await pumpEventQueue();
    expect(service.step, SetupStep.configuration);
    expect(service.preparations, 1);
    expect(controller.state.regions, ['RU']);
    expect(await controller.prepare(), isTrue);
    expect(service.preparations, 1);
    expect(service.finishes, 0);
  });

  test('the real service saves the chosen mode and asks to connect', () async {
    final preferences = PreferencesKey();
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final service = _LocalSetupService(database);
    final controller = SetupController(service: service);
    addTearDown(controller.close);
    await _idle(controller);
    await controller.prepare();
    await pumpEventQueue();
    await controller.finish(connect: true);
    expect(controller.state.failure, isNull);
    expect(controller.state.complete, isTrue);
    expect(ConnectController.connectWhenReady, isTrue);
    expect(await preferences.readFirstRun(), isFalse);
    expect(await service.currentStep(), SetupStep.complete);
    final saved = await service.configuration();
    expect(saved.connection.smart.directRegions, ['RU']);
    expect(saved.connection.trafficMode, TrafficMode.smart);
    expect((saved.policy.toJson()['android'] as Map)['appScope'], 'all');
  });

  testWidgets('chosen apps limit the VPN; an empty choice changes nothing', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      Builder(
        builder: (value) {
          context = value;
          return const SizedBox();
        },
      ),
    );
    await tester.runAsync(() async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      final service = _LocalSetupService(
        database,
        platform: ConnectionPlatform.android,
      );
      List<String>? answer = const [];
      final controller = SetupController(
        service: service,
        chooseApps: (_, _) async => answer,
      );
      await _idle(controller);
      await controller.prepare();
      if (!context.mounted) return;
      await controller.selectMode(context, HomeMode.apps);
      expect(controller.state.mode, HomeMode.direct);
      answer = const ['org.telegram.messenger'];
      if (!context.mounted) return;
      await controller.selectMode(context, HomeMode.apps);
      expect(controller.modeState.appCount, 1);
      await controller.finish(connect: false);
      expect(ConnectController.connectWhenReady, isFalse);
      final saved = await service.configuration();
      expect(saved.connection.trafficMode, TrafficMode.allVpn);
      final android = saved.policy.toJson()['android'] as Map;
      expect(android['appScope'], 'included');
      expect(android['includedAppPackageNames'], ['org.telegram.messenger']);
      await controller.close();
      await database.close();
    });
  });

  test('a foreign address does not hide a Russian phone', () async {
    for (final (locale, expected) in const [
      (Locale('ru', 'RU'), 'RU'),
      (Locale('ru'), 'RU'),
      (Locale('en', 'US'), 'US'),
    ]) {
      final service = _SetupService()..suggestedRegion = 'US';
      final controller = SetupController(service: service, locale: locale);
      addTearDown(controller.close);
      await _idle(controller);
      await controller.prepare();
      await pumpEventQueue();
      expect(controller.state.regions, [expected]);
    }
  });

  test('leaving without a key still opens Russian sites directly', () async {
    final service = _SetupService()..slowRegions = true;
    final controller = SetupController(
      service: service,
      locale: const Locale('ru', 'RU'),
    );
    addTearDown(controller.close);
    await _idle(controller);
    // The first tap on the screen: nothing was prepared before.
    await controller.finish(connect: false);
    expect(service.savedRegions, ['RU']);
    expect(controller.state.complete, isTrue);
  });

  test('an unknown region is never guessed', () async {
    final service = _SetupService()
      ..step = SetupStep.configuration
      ..suggestedRegion = 'UNKNOWN';
    final controller = SetupController(service: service);
    addTearDown(controller.close);
    await _idle(controller);
    await pumpEventQueue();
    expect(controller.state.regions, isNull);
    await controller.finish(connect: false);
    expect(service.savedRegions, isNull);
    expect(controller.state.complete, isTrue);
  });

  test('a storage failure stops the import and can be retried', () async {
    final service = _SetupService()..localFailure = true;
    final controller = SetupController(service: service);
    addTearDown(controller.close);
    await _idle(controller);
    expect(await controller.prepare(), isFalse);
    expect(controller.state.failure?.component, 'local');
    await controller.finish(connect: true);
    expect(service.finishes, 0);
    expect(ConnectController.connectWhenReady, isFalse);

    service.localFailure = false;
    await controller.retry();
    expect(controller.state.failure, isNull);
    expect(await controller.prepare(), isTrue);
  });

  test('a failed save keeps the first run open', () async {
    final service = _SetupService()
      ..step = SetupStep.configuration
      ..saveFailure = true;
    final controller = SetupController(service: service);
    addTearDown(controller.close);
    await _idle(controller);
    await controller.finish(connect: true);
    expect(controller.state.complete, isFalse);
    expect(controller.state.busy, isFalse);
    expect(controller.state.failure, isNotNull);
    expect(ConnectController.connectWhenReady, isFalse);
    service.saveFailure = false;
    await controller.finish(connect: true);
    expect(controller.state.complete, isTrue);
  });
}

Future<void> _idle(SetupController controller) async {
  if (controller.state.busy) {
    await controller.stream.firstWhere((state) => !state.busy);
  }
}

// Only external preparation and region lookup are replaced. Step decisions,
// completion and database persistence use the production SetupService.
class _LocalSetupService extends SetupService {
  _LocalSetupService(
    AppDatabase database, {
    super.platform = ConnectionPlatform.macos,
  }) : super(
         database: database,
         prepareLocal: () async {},
         readRegionCodes: () async => ['CN', 'RU'],
       );

  @override
  Future<String?> suggestRegion() async => 'RU';
}

class _SetupService extends SetupService {
  _SetupService() : super(platform: ConnectionPlatform.ios);
  SetupStep step = SetupStep.welcome;
  bool localFailure = false;
  bool saveFailure = false;
  bool slowRegions = false;
  String? suggestedRegion = 'RU';
  List<String>? savedRegions;
  int preparations = 0;
  int finishes = 0;

  @override
  Future<SetupStep> currentStep() async => step;

  @override
  Future<void> acceptPrivacy() async => step = SetupStep.configuration;

  @override
  Future<void> prepareLocal() async {
    preparations++;
    if (localFailure) throw const SetupFailure('local');
  }

  @override
  Future<ConnectionConfiguration> configuration() async =>
      ConnectionConfiguration();

  @override
  Future<List<String>> regionCodes() async {
    if (slowRegions) await Future<void>.delayed(const Duration(seconds: 1));
    return ['CN', 'RU', 'US'];
  }

  @override
  Future<String?> suggestRegion() async => suggestedRegion;

  @override
  Future<void> finish({
    List<String>? regions,
    CaptureMode? captureMode,
    TrafficMode? trafficMode,
    List<String>? includedApps,
  }) async {
    if (saveFailure) throw StateError('Cannot save');
    savedRegions = regions;
    finishes++;
    step = SetupStep.complete;
  }
}
