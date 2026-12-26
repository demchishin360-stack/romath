import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:onexray/core/tools/logger.dart';
import 'package:onexray/core/tools/platform.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

@immutable
class UsageEntry {
  const UsageEntry({this.seconds = 0, this.upload = 0, this.download = 0});

  final int seconds, upload, download;

  int get bytes => upload + download;

  UsageEntry operator +(UsageEntry other) => UsageEntry(
    seconds: seconds + other.seconds,
    upload: upload + other.upload,
    download: download + other.download,
  );
}

/// Time and traffic per day and server. Android's VPN service writes the same
/// file, so that nothing is lost while the app is closed.
@immutable
class UsageBook {
  const UsageBook([this.days = const {}]);

  static const _keepDays = 400;

  /// `2026-12-26` to server name to usage.
  final Map<String, Map<String, UsageEntry>> days;

  static String dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// A damaged file starts a new book instead of failing the app.
  factory UsageBook.decode(String? source) {
    if (source == null || source.isEmpty) return const UsageBook();
    try {
      final days = (jsonDecode(source) as Map)['days'] as Map;
      return UsageBook({
        for (final day in days.entries)
          day.key as String: {
            for (final row in (day.value as Map).entries)
              row.key as String: UsageEntry(
                seconds: (row.value as List)[0] as int,
                upload: (row.value as List)[1] as int,
                download: (row.value as List)[2] as int,
              ),
          },
      });
    } catch (_) {
      return const UsageBook();
    }
  }

  String encode() => jsonEncode({
    'v': 1,
    'days': {
      for (final day in days.entries)
        day.key: {
          for (final row in day.value.entries)
            row.key: [row.value.seconds, row.value.upload, row.value.download],
        },
    },
  });

  UsageBook add(DateTime date, String server, UsageEntry entry) {
    final key = dayKey(date);
    final next = {
      ...days,
      key: {
        ...?days[key],
        server: (days[key]?[server] ?? const UsageEntry()) + entry,
      },
    };
    final keys = next.keys.toList()..sort();
    for (final old in keys.take((keys.length - _keepDays).clamp(0, 1 << 30))) {
      next.remove(old);
    }
    return UsageBook(next);
  }

  Iterable<String> get servers => {for (final day in days.values) ...day.keys};

  UsageEntry get total => days.values
      .expand((day) => day.values)
      .fold(const UsageEntry(), (sum, entry) => sum + entry);
}

abstract final class UsageFile {
  static Future<File> _file() async =>
      File(p.join((await getApplicationSupportDirectory()).path, 'usage.json'));

  static Future<UsageBook> read() async {
    try {
      final file = await _file();
      return UsageBook.decode(
        await file.exists() ? await file.readAsString() : null,
      );
    } catch (_) {
      return const UsageBook();
    }
  }

  static Future<void> write(UsageBook book) async {
    final file = await _file();
    final next = File('${file.path}.tmp');
    await next.writeAsString(book.encode(), flush: true);
    await next.rename(file.path);
  }

  static Future<void> delete() async {
    final file = await _file();
    if (await file.exists()) await file.delete();
  }
}

/// Counts on computers, where the app stays open while it is connected.
class UsageRecorder {
  UsageRecorder({
    ConnectionCoordinator? coordinator,
    Future<UsageBook> Function()? read,
    Future<void> Function(UsageBook)? write,
    DateTime Function()? now,
    this.interval = const Duration(minutes: 1),
  }) : _coordinator = coordinator ?? ConnectionCoordinator.instance,
       _read = read ?? UsageFile.read,
       _write = write ?? UsageFile.write,
       _now = now ?? DateTime.now;

  /// The Android service keeps its own count.
  static bool get needed => !AppPlatform.isAndroid;

  final ConnectionCoordinator _coordinator;
  final Future<UsageBook> Function() _read;
  final Future<void> Function(UsageBook) _write;
  final DateTime Function() _now;
  final Duration interval;

  Timer? _timer;
  String? _session;
  String _server = '';
  DateTime? _last;
  int _upload = 0, _download = 0;
  Future<void> _queue = Future.value();

  void start() {
    _coordinator.state.addListener(_changed);
    _changed();
  }

  void stop() {
    _coordinator.state.removeListener(_changed);
    _timer?.cancel();
    _timer = null;
    _session = null;
  }

  void _changed() {
    final view = _coordinator.state.value;
    final runtime = view.phase == ConnectionPhase.connected
        ? view.runtime
        : null;
    if (runtime?.identity == _session) return;
    if (_session != null) unawaited(_store(null));
    _timer?.cancel();
    _session = runtime?.identity;
    if (runtime == null) return;
    _server = usageServerName(view);
    _last = _now();
    _upload = 0;
    _download = 0;
    _timer = Timer.periodic(interval, (_) => unawaited(tick()));
  }

  @visibleForTesting
  Future<void> tick() async {
    final session = _session;
    final runtime = _coordinator.state.value.runtime;
    if (session == null || runtime?.identity != session) return;
    (int, int)? counters;
    try {
      final traffic = await _coordinator.sampleTraffic(runtime!);
      counters = (traffic.uplink, traffic.downlink);
    } catch (_) {
      // Time still counts without a traffic sample.
    }
    if (session == _session) await _store(counters);
  }

  Future<void> _store((int, int)? counters) {
    final now = _now();
    final entry = UsageEntry(
      seconds: now.difference(_last ?? now).inSeconds.clamp(0, 1 << 30),
      upload: counters == null ? 0 : (counters.$1 - _upload).clamp(0, 1 << 60),
      download: counters == null
          ? 0
          : (counters.$2 - _download).clamp(0, 1 << 60),
    );
    final server = _server;
    _last = now;
    if (counters != null) {
      _upload = counters.$1;
      _download = counters.$2;
    }
    return _queue = _queue.then((_) async {
      try {
        await _write((await _read()).add(now, server, entry));
      } catch (error) {
        ygLogger('Usage was not saved (${error.runtimeType})');
      }
    });
  }
}

/// The name the usage is filed under; the Android service uses the same rule.
String usageServerName(ConnectionView view) =>
    view.runtime?.entries.firstOrNull?.name ??
    view.runtime?.profile?.name ??
    view.runtime?.rawName ??
    'VPN';
