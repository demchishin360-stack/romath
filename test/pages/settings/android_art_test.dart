import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/settings/appearance/launcher_icon.dart';
import 'package:onexray/pages/settings/appearance/looks.dart';
import 'package:onexray/pages/theme/shapes.dart';
import 'package:onexray/service/shared/event_bus/look.dart';

/// The launcher icons and the first widget pictures are Android resources, but
/// their drawing belongs to the app. After changing it, rewrite them with
/// `ROMATH_WRITE_ART=1 flutter test test/pages/settings/android_art_test.dart`.
void main() {
  const root = 'android/app/src/main/res';
  const header = '<?xml version="1.0" encoding="utf-8"?>\n';

  String n(double value) {
    final text = value.toStringAsFixed(2);
    return text.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  String hex(Color color) =>
      '#${color.toARGB32().toRadixString(16).toUpperCase().padLeft(8, '0')}';

  String circles(Iterable<Offset> dots, double radius) => [
    for (final dot in dots)
      'M${n(dot.dx - radius)},${n(dot.dy)}'
          'a${n(radius)},${n(radius)} 0 1 0 ${n(radius * 2)},0'
          'a${n(radius)},${n(radius)} 0 1 0 ${n(-radius * 2)},0z',
  ].join();

  String fill(String data, String color) =>
      '    <path android:fillColor="$color" android:pathData="$data" />\n';

  String stroke(String data, String color, double width) =>
      '    <path android:pathData="$data" android:strokeColor="$color" '
      'android:strokeLineCap="round" android:strokeLineJoin="round" '
      'android:strokeWidth="${n(width)}" />\n';

  String vector(
    double width,
    double height,
    String body, {
    bool center = true,
  }) {
    final size =
        'xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    android:width="${n(width)}dp"\n'
        '    android:height="${n(height)}dp"\n'
        '    android:viewportWidth="${n(width)}"\n'
        '    android:viewportHeight="${n(height)}"';
    if (!center) return '$header<vector $size>\n$body</vector>\n';
    return '$header<vector $size>\n'
        '  <group android:translateX="${n(width / 2)}" '
        'android:translateY="${n(height / 2)}">\n$body  </group>\n</vector>\n';
  }

  Map<String, String> icon(LookPreset preset) {
    final art = LauncherArt(preset);
    final suffix = preset == LookPreset.classic ? '' : '_${preset.name}';
    final outline =
        'M${art.outline.map((p) => '${n(p.dx)},${n(p.dy)}').join('L')}z';
    String letter(String color) => art.material
        ? stroke(LauncherArt.letterPath, color, LauncherArt.letterStroke)
        : fill(circles(art.letterDots, art.letterDot), color);
    final adaptive =
        '$header<adaptive-icon '
        'xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_look_back$suffix" />\n'
        '    <foreground android:drawable="@drawable/ic_look$suffix" />\n'
        '    <monochrome android:drawable="@drawable/ic_look${suffix}_mono" />\n'
        '</adaptive-icon>\n';
    return {
      'drawable/ic_look$suffix.xml': vector(
        LauncherArt.canvas,
        LauncherArt.canvas,
        (art.material
                ? fill(outline, hex(art.ring))
                : fill(
                    circles(art.ringDots, LauncherArt.ringDot),
                    hex(art.ring),
                  )) +
            letter(hex(art.letter)),
      ),
      // Themed icons keep only the opacity, so the shape becomes an outline.
      'drawable/ic_look${suffix}_mono.xml': vector(
        LauncherArt.canvas,
        LauncherArt.canvas,
        (art.material
                ? stroke(outline, '#FFFFFFFF', 2.6)
                : fill(
                    circles(art.ringDots, LauncherArt.ringDot),
                    '#FFFFFFFF',
                  )) +
            letter('#FFFFFFFF'),
      ),
      'mipmap-anydpi-v26/ic_launcher$suffix.xml': adaptive,
      if (suffix.isEmpty) 'drawable/ic_launcher.xml': adaptive,
    };
  }

  Map<String, String> widgets() {
    const extent = ShapeGeometry.extent;
    final dots = ShapeGeometry.of(ButtonShape.circle).secondDots;
    // Lucide's power sign, 24 units wide, drawn 64 wide around the middle.
    const power =
        '    <group android:scaleX="2.667" android:scaleY="2.667" '
        'android:translateX="-32" android:translateY="-32">\n'
        '    <path android:pathData="M12,2v10M18.4,6.6a9,9 0 1 1 -12.77,0.04" '
        'android:strokeColor="@color/widget_ink" android:strokeLineCap="round" '
        'android:strokeLineJoin="round" android:strokeWidth="2" />\n'
        '    </group>\n';
    String ring(bool Function(int index) lit, String color) {
      final all = dots.indexed;
      final rest = [
        for (final (i, dot) in all)
          if (!lit(i)) dot,
      ];
      final on = [
        for (final (i, dot) in all)
          if (lit(i)) dot,
      ];
      return vector(
        extent,
        extent,
        (rest.isEmpty ? '' : fill(circles(rest, 3.6), '@color/widget_off')) +
            (on.isEmpty ? '' : fill(circles(on, 3.6), color)) +
            power,
      );
    }

    const width = 360.0, height = 172.0, step = 14.0;
    return {
      'drawable/widget_ring_off.xml': ring((_) => false, ''),
      'drawable/widget_ring_wait.xml': ring(
        (i) => i > 11 && i <= 20,
        '@color/widget_alarm',
      ),
      'drawable/widget_ring_on.xml': ring((_) => true, '@color/widget_ink'),
      'drawable/widget_back.xml': vector(
        width,
        height,
        fill('M0,0h360v172h-360z', '@color/widget_back') +
            fill(
              circles([
                for (var y = step / 2; y < height; y += step)
                  for (var x = step / 2; x < width; x += step) Offset(x, y),
              ], 1),
              '@color/widget_dot',
            ),
        center: false,
      ),
    };
  }

  test('Android resources match the drawing of the app', () {
    final files = {
      for (final preset in LookPreset.values) ...icon(preset),
      ...widgets(),
      'values/ic_look_colors.xml':
          '<resources>\n${[for (final preset in LookPreset.values) '    <color name="ic_look_back${preset == LookPreset.classic ? '' : '_${preset.name}'}">'
                '${hex(LauncherArt(preset).background)}</color>\n'].join()}</resources>\n',
    };
    final write = Platform.environment['ROMATH_WRITE_ART'] == '1';
    for (final MapEntry(key: name, value: text) in files.entries) {
      final file = File('$root/$name');
      if (write) file.writeAsStringSync(text);
      expect(
        file.readAsStringSync().replaceAll('\r\n', '\n'),
        text,
        reason: name,
      );
    }
  });

  test('icons stay inside the circle every launcher shows', () {
    for (final preset in LookPreset.values) {
      final art = LauncherArt(preset);
      final reach = art.material
          ? art.outline.map((p) => p.distance)
          : art.ringDots.map((p) => p.distance + LauncherArt.ringDot);
      expect(
        reach.reduce(math.max),
        lessThanOrEqualTo(36),
        reason: preset.name,
      );
    }
  });
}
