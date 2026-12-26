import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:onexray/pages/settings/appearance/desktop_art.dart';
import 'package:onexray/pages/settings/appearance/launcher_icon.dart';
import 'package:onexray/pages/settings/appearance/looks.dart';
import 'package:onexray/service/shared/event_bus/state.dart';

/// `ROMATH_WRITE_ART=1` rewrites the bundled classic icons.
void main() {
  Future<ui.Image> decode(String path) async =>
      (await (await ui.instantiateImageCodec(
        File(path).readAsBytesSync(),
      )).getNextFrame()).image;

  testWidgets('every look draws tray and window icons', (tester) async {
    await tester.runAsync(() async {
      final root = await Directory.systemTemp.createTemp('romath-desktop');
      addTearDown(() => root.delete(recursive: true));
      final art = DesktopArt(directory: () async => root);
      final initial = AppEventBusState.initial();
      final seen = <String>{};
      final paths = <String>{};
      for (final preset in LookPreset.values) {
        final files = await art.write(
          initial.copyWith(
            design: preset.design,
            accent: preset.accent,
            systemAccent: false,
            look: preset.applyTo(initial.look),
          ),
        );
        // Windows locks the picture it shows.
        expect(paths.add(files.on) && paths.add(files.off), isTrue);
        expect((await decode(files.on)).width, inInclusiveRange(16, 64));
        final on = File(files.on).readAsBytesSync();
        expect(on, isNot(File(files.off).readAsBytesSync()));
        expect(seen.add(on.toString()), isTrue, reason: preset.name);
        expect(
          (await decode(files.window)).width,
          isIn(DesktopArt.windowSizes),
        );
      }
    });
  });

  testWidgets('bundled icons hold every size', (tester) async {
    await tester.runAsync(() async {
      const sizes = DesktopArt.windowSizes;
      final style = LookPreset.classic.style;
      if (Platform.environment['ROMATH_WRITE_ART'] == '1') {
        for (final (name, on) in [('running', true), ('not_running', false)]) {
          File('assets/icon/tray_$name.ico').writeAsBytesSync(
            await DesktopArt.iconFile(
              sizes,
              (canvas, size) =>
                  DesktopArt.paintTray(canvas, size, style, on: on),
            ),
          );
          File(
            'assets/icon/tray_$name.png',
          ).writeAsBytesSync(await DesktopArt.trayPicture(style, 64, on: on));
        }
        File('windows/runner/resources/app_icon.ico').writeAsBytesSync(
          await DesktopArt.iconFile(
            sizes,
            (canvas, size) => DesktopArt.paintAppIcon(
              canvas,
              size,
              LauncherArt(LookPreset.classic),
            ),
          ),
        );
      }
      for (final path in [
        'assets/icon/tray_running.ico',
        'assets/icon/tray_not_running.ico',
        'windows/runner/resources/app_icon.ico',
      ]) {
        expect(File(path).readAsBytesSync()[4], sizes.length, reason: path);
      }
    });
  });
}
