import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/home_look.dart';
import 'package:onexray/core/tools/logger.dart';
import 'package:onexray/pages/connect/connect_button.dart';
import 'package:onexray/pages/settings/appearance/launcher_icon.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/dot_background.dart';
import 'package:onexray/pages/theme/shapes.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/shared/event_bus/enum.dart';
import 'package:onexray/service/shared/event_bus/state.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// Pictures of the current look for Android's home screen widgets, which run
/// without Flutter. `look.json` names the finished set, so a widget never reads
/// a half-written one.
class HomeArt {
  HomeArt({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationSupportDirectory;

  static final instance = HomeArt();

  static const folder = 'widget_look';
  static const ringPixels = 324.0;
  static const backSize = Size(360, 172);
  static const _backScale = 1.5;

  /// Bump when the drawing changes.
  static const _version = 2;

  final Future<Directory> Function() _directory;
  Future<void> _tail = Future.value();

  static bool changes(AppEventBusState a, AppEventBusState b) =>
      AppStyle.of(a) != AppStyle.of(b) ||
      a.themeCode != b.themeCode ||
      a.look.icon != b.look.icon;

  /// Draws and announces the look of [state]; calls run one after another.
  Future<void> sync(AppEventBusState state) => _tail = _tail.then((_) async {
    try {
      await HomeLook.setIcon(launcherPreset(state).name);
      if (await write(state)) await HomeLook.refreshWidgets();
    } catch (error) {
      ygLogger('Widget pictures failed: $error');
    }
  });

  /// Returns false when the stored pictures already match.
  @visibleForTesting
  Future<bool> write(AppEventBusState state) async {
    final style = AppStyle.of(state);
    final name = [
      _version,
      style.design.name,
      style.material ? style.seed.toARGB32().toRadixString(16) : null,
      style.tint?.name,
      style.shape.name,
      style.background.name,
      style.animation.name,
      state.themeCode.name,
    ].nonNulls.join('-');
    final target = Directory(p.join((await _directory()).path, folder));
    final index = File(p.join(target.path, 'look.json'));
    if (await index.exists() &&
        (jsonDecode(await index.readAsString()) as Map)['name'] == name) {
      return false;
    }
    await target.create(recursive: true);
    final sides = <String, Object>{};
    for (final (side, own) in [
      ('light', Brightness.light),
      ('dark', Brightness.dark),
    ]) {
      final brightness = switch (state.themeCode) {
        ThemeCode.light => Brightness.light,
        ThemeCode.dark => Brightness.dark,
        _ => own,
      };
      final palette = AppPalette.of(style, brightness);
      for (final (state, connected, busy) in [
        ('off', false, false),
        ('wait', false, true),
        ('on', true, false),
      ]) {
        await _save(
          p.join(target.path, '$name-$state-$side.png'),
          const Size.square(ringPixels),
          (canvas) => _ring(canvas, style, brightness, connected, busy),
        );
      }
      await _save(
        p.join(target.path, '$name-back-$side.png'),
        backSize * _backScale,
        (canvas) {
          canvas.scale(_backScale);
          paintLookBackdrop(canvas, backSize, style, brightness);
        },
      );
      sides[side] = {
        'back': palette.background.toARGB32(),
        'ink': palette.foreground.toARGB32(),
        'dim': palette.mutedForeground.toARGB32(),
        'on': palette.primary.toARGB32(),
        'off': palette.borderStrong.toARGB32(),
        'alarm': palette.restarting.toARGB32(),
      };
    }
    final draft = File('${index.path}.new');
    await draft.writeAsString(
      jsonEncode({
        'name': name,
        'material': style.material,
        // The widget lights these over the ring, one a second.
        'dots': [
          for (final dot in ShapeGeometry.of(style.shape).secondDots) ...[
            dot.dx + ShapeGeometry.extent / 2,
            dot.dy + ShapeGeometry.extent / 2,
          ],
        ],
        ...sides,
      }),
      flush: true,
    );
    await draft.rename(index.path);
    await for (final file in target.list()) {
      final base = p.basename(file.path);
      if (base.endsWith('.png') && !base.startsWith('$name-')) {
        await file.delete();
      }
    }
    return true;
  }

  static void _ring(
    Canvas canvas,
    AppStyle style,
    Brightness brightness,
    bool connected,
    bool busy,
  ) {
    canvas.scale(ringPixels / ShapeGeometry.extent);
    paintConnectMark(
      canvas,
      const Size.square(ShapeGeometry.extent),
      style,
      brightness,
      connected: connected,
      busy: busy,
    );
    final palette = AppPalette.of(style, brightness);
    const icon = LucideIcons.power;
    final text = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: 64,
          height: 1,
          color: !style.material
              ? palette.foreground
              : connected
              ? palette.primaryForeground
              : palette.accentForeground,
        ),
      ),
    )..layout();
    text.paint(
      canvas,
      const Offset(ShapeGeometry.extent, ShapeGeometry.extent) / 2 -
          text.size.center(Offset.zero),
    );
    text.dispose();
  }

  static Future<void> _save(
    String path,
    Size size,
    void Function(Canvas canvas) draw,
  ) async {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      size.width.round(),
      size.height.round(),
    );
    picture.dispose();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(path).writeAsBytes(data!.buffer.asUint8List(), flush: true);
    } finally {
      image.dispose();
    }
  }
}
