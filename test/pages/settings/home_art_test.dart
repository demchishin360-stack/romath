import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:onexray/pages/settings/appearance/home_art.dart';
import 'package:onexray/pages/settings/appearance/launcher_icon.dart';
import 'package:onexray/pages/settings/appearance/looks.dart';
import 'package:onexray/service/shared/event_bus/enum.dart';
import 'package:onexray/service/shared/event_bus/look.dart';
import 'package:onexray/service/shared/event_bus/state.dart';

void main() {
  final initial = AppEventBusState.initial();

  AppEventBusState wearing(LookPreset preset, {LauncherIcon? icon}) =>
      initial.copyWith(
        design: preset.design,
        accent: preset.accent,
        systemAccent: false,
        look: preset.applyTo(initial.look).copyWith(icon: icon),
      );

  test('every ready look has its own nearest icon', () {
    for (final preset in LookPreset.values) {
      final state = wearing(preset, icon: LauncherIcon.look);
      expect(launcherPreset(state), preset);
      // The icon never moves on its own.
      expect(launcherPreset(wearing(preset)), LookPreset.classic);
    }
    expect(
      launcherPreset(wearing(LookPreset.ocean, icon: LauncherIcon.love)),
      LookPreset.love,
    );
  });

  test('the icon choice survives a restart', () {
    const look = AppLook(icon: LauncherIcon.sunset);
    expect(AppLook.decode(look.encode()), look);
    expect(AppLook.decode('{"pet":false}').icon, LauncherIcon.classic);
  });

  testWidgets('writes one complete set and drops the previous one', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final root = await Directory.systemTemp.createTemp('romath-art');
      addTearDown(() => root.delete(recursive: true));
      final art = HomeArt(directory: () async => root);
      for (final preset in LookPreset.values) {
        final state = wearing(preset);
        expect(await art.write(state), isTrue);
        expect(await art.write(state), isFalse);
        final folder = Directory('${root.path}/${HomeArt.folder}');
        final json = jsonDecode(
          File('${folder.path}/look.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        expect(json['material'], preset.style.material);
        expect((json['dark'] as Map).keys, {
          'back',
          'ink',
          'dim',
          'on',
          'off',
          'alarm',
        });
        expect(json['dots'], hasLength(120));
        final pictures = folder
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.png'))
            .toList();
        expect(pictures, hasLength(8));
        for (final kind in ['off', 'wait', 'on', 'back']) {
          for (final side in ['light', 'dark']) {
            final file = File('${folder.path}/${json['name']}-$kind-$side.png');
            final codec = await ui.instantiateImageCodec(
              file.readAsBytesSync(),
            );
            final image = (await codec.getNextFrame()).image;
            expect(image.width, kind == 'back' ? 540 : 324);
          }
        }
      }
    });
  });

  test('a forced theme draws both sides the same', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final root = await Directory.systemTemp.createTemp('romath-art');
    addTearDown(() => root.delete(recursive: true));
    final art = HomeArt(directory: () async => root);
    await art.write(initial.copyWith(themeCode: ThemeCode.dark));
    final json = jsonDecode(
      File('${root.path}/${HomeArt.folder}/look.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(json['light'], json['dark']);
  });
}
