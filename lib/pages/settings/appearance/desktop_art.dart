import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/tools/logger.dart';
import 'package:onexray/pages/settings/appearance/launcher_icon.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/shapes.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/shared/event_bus/state.dart';
import 'package:onexray/service/shared/menu/tray/service.dart';
import 'package:onexray/service/shared/menu/window/service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// The current look beside the Windows clock and on the taskbar. Windows takes
/// both from files; the bundled classic ones serve until the first change.
class DesktopArt {
  DesktopArt({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationSupportDirectory;

  static final instance = DesktopArt();

  static const folder = 'desktop_look';
  static const windowSizes = [16, 20, 24, 32, 48, 64, 128, 256];

  /// Bump when the drawing changes.
  static const _version = 1;

  final Future<Directory> Function() _directory;
  Future<void> _tail = Future.value();

  /// Draws and shows the look of [state]; calls run one after another.
  Future<void> sync(AppEventBusState state) => _tail = _tail.then((_) async {
    try {
      final files = await write(state);
      await TrayService().useIcons(on: files.on, off: files.off);
      WindowService().setIcon(files.window);
    } catch (error, stackTrace) {
      ygLogger('Desktop icons failed: $error\n$stackTrace');
    }
  });

  @visibleForTesting
  Future<({String on, String off, String window})> write(
    AppEventBusState state,
  ) async {
    final target = Directory(p.join((await _directory()).path, folder));
    await target.create(recursive: true);
    final style = AppStyle.of(state);
    // The size of a small icon at this display scale, so dots stay sharp.
    final scale = ui.PlatformDispatcher.instance.views.firstOrNull;
    final size = (16 * (scale?.devicePixelRatio ?? 1)).round().clamp(16, 64);
    // Windows keeps the shown picture open, so a look never reuses the file
    // name of another one.
    final name = [
      _version,
      style.design.name,
      if (style.material) style.seed.toARGB32().toRadixString(16),
      style.tint?.name,
      style.shape.name,
      size,
    ].nonNulls.join('-');
    Future<String> tray(bool on) async {
      final file = File(p.join(target.path, '$name-${on ? 'on' : 'off'}.png'));
      if (await file.exists()) return file.path;
      final draft = File('${file.path}.new');
      await draft.writeAsBytes(
        await trayPicture(style, size, on: on),
        flush: true,
      );
      await draft.rename(file.path);
      return file.path;
    }

    final window = File(p.join(target.path, 'window.ico'));
    await window.writeAsBytes(
      await iconFile(
        windowSizes,
        (canvas, size) =>
            paintAppIcon(canvas, size, LauncherArt(launcherPreset(state))),
      ),
      flush: true,
    );
    final result = (
      on: await tray(true),
      off: await tray(false),
      window: window.path,
    );
    await for (final file in target.list()) {
      final base = p.basename(file.path);
      if (!base.endsWith('.png') || base.startsWith('$name-')) continue;
      try {
        await file.delete();
      } on FileSystemException {
        // Still shown; the next change removes it.
      }
    }
    return result;
  }

  static Future<Uint8List> trayPicture(
    AppStyle style,
    int size, {
    required bool on,
  }) async {
    final image = await _draw(
      size,
      (canvas, size) => paintTray(canvas, size, style, on: on),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  /// The app icon without its letter: too small a place for one.
  static void paintTray(
    Canvas canvas,
    double size,
    AppStyle style, {
    required bool on,
  }) {
    final palette = AppPalette.of(style, Brightness.dark);
    Color tone(Color color) => on ? color : _faded(color);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & Size.square(size),
        Radius.circular(size * .28),
      ),
      Paint()
        ..color = tone(
          style.material ? palette.selectedSurface : palette.background,
        ),
    );
    canvas
      ..save()
      ..translate(size / 2, size / 2)
      ..scale(size / ShapeGeometry.extent * .88);
    final geometry = ShapeGeometry.of(style.shape);
    final paint = Paint()..color = tone(palette.primary);
    if (style.material) {
      canvas.drawPath(geometry.path(), paint);
    } else {
      for (final (index, dot) in geometry.dots.indexed) {
        if (index.isEven) canvas.drawCircle(dot, 13, paint);
      }
      // A lit middle tells the states apart even without color.
      if (on) {
        canvas.drawPath(geometry.path(scale: .42), paint);
      }
    }
    canvas.restore();
  }

  static Color _faded(Color color) {
    final light = .3 * color.r + .59 * color.g + .11 * color.b;
    return Color.from(
      alpha: 1,
      red: light,
      green: light,
      blue: light,
    ).withValues(alpha: light < .1 ? .9 : .55);
  }

  static void paintAppIcon(Canvas canvas, double size, LauncherArt art) {
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Offset.zero & Size.square(size),
          Radius.circular(size * .24),
        ),
        Paint()..color = art.background,
      )
      ..save()
      ..translate(size / 2, size / 2)
      ..scale(size / LauncherArt.visible * 1.08);
    art.paint(canvas);
    canvas.restore();
  }

  static Future<ui.Image> _draw(
    int size,
    void Function(Canvas canvas, double size) paint,
  ) async {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder), size.toDouble());
    final picture = recorder.endRecording();
    final image = await picture.toImage(size, size);
    picture.dispose();
    return image;
  }

  /// An .ico of uncompressed pictures, which every icon loader reads.
  static Future<Uint8List> iconFile(
    List<int> sizes,
    void Function(Canvas canvas, double size) paint,
  ) async {
    final pictures = <Uint8List>[];
    for (final size in sizes) {
      final image = await _draw(size, paint);
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      image.dispose();
      final mask = ((size + 31) ~/ 32) * 4 * size;
      final out = ByteData(40 + size * size * 4 + mask)
        ..setUint32(0, 40, Endian.little)
        ..setInt32(4, size, Endian.little)
        // Covers the picture and its unused transparency mask.
        ..setInt32(8, size * 2, Endian.little)
        ..setUint16(12, 1, Endian.little)
        ..setUint16(14, 32, Endian.little)
        ..setUint32(20, size * size * 4 + mask, Endian.little);
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          final from = (y * size + x) * 4;
          final to = 40 + ((size - 1 - y) * size + x) * 4;
          out
            ..setUint8(to, data!.getUint8(from + 2))
            ..setUint8(to + 1, data.getUint8(from + 1))
            ..setUint8(to + 2, data.getUint8(from))
            ..setUint8(to + 3, data.getUint8(from + 3));
        }
      }
      pictures.add(out.buffer.asUint8List());
    }
    final head = ByteData(6 + 16 * sizes.length)
      ..setUint16(2, 1, Endian.little)
      ..setUint16(4, sizes.length, Endian.little);
    var offset = head.lengthInBytes;
    for (final (index, size) in sizes.indexed) {
      final at = 6 + 16 * index;
      head
        ..setUint8(at, math.min(size, 256) % 256)
        ..setUint8(at + 1, math.min(size, 256) % 256)
        ..setUint16(at + 4, 1, Endian.little)
        ..setUint16(at + 6, 32, Endian.little)
        ..setUint32(at + 8, pictures[index].length, Endian.little)
        ..setUint32(at + 12, offset, Endian.little);
      offset += pictures[index].length;
    }
    final result = BytesBuilder(copy: false)..add(head.buffer.asUint8List());
    pictures.forEach(result.add);
    return result.takeBytes();
  }
}
