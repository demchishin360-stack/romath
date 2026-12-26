import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/service/servers/subscription/user_info.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum Reminder { expiry, traffic, month, update }

/// The file Android's daily job reads while the app is closed.
@immutable
class RemindersState {
  const RemindersState({
    this.enabled = const {Reminder.expiry, Reminder.traffic, Reminder.update},
    this.plans = const [],
  });

  factory RemindersState.decode(String? source) {
    if (source == null) return const RemindersState();
    try {
      final json = jsonDecode(source) as Map<String, dynamic>;
      return RemindersState(
        enabled: {
          for (final item in Reminder.values)
            if (json[item.name] as bool? ??
                const RemindersState().enabled.contains(item))
              item,
        },
        plans: [
          for (final plan in json['plans'] as List? ?? const [])
            RemindedPlan(
              id: plan['id'] as int,
              name: plan['name'] as String,
              expire: plan['expire'] as int?,
              left: (plan['left'] as num?)?.toDouble(),
            ),
        ],
      );
    } catch (_) {
      return const RemindersState();
    }
  }

  final Set<Reminder> enabled;
  final List<RemindedPlan> plans;

  String encode() => jsonEncode({
    for (final item in Reminder.values) item.name: enabled.contains(item),
    'plans': [
      for (final plan in plans)
        {
          'id': plan.id,
          'name': plan.name,
          if (plan.expire != null) 'expire': plan.expire,
          if (plan.left != null) 'left': plan.left,
        },
    ],
  });
}

@immutable
class RemindedPlan {
  const RemindedPlan({
    required this.id,
    required this.name,
    this.expire,
    this.left,
  });

  factory RemindedPlan.from(SubscriptionData row) {
    final info = SubscriptionUserInfo.fromSubscription(row);
    final total = info?.totalBytes;
    final remaining = info?.remainingBytes;
    return RemindedPlan(
      id: row.id,
      name: row.name,
      expire: (info?.expireTimestamp ?? 0) == 0 ? null : info!.expireTimestamp,
      left: total == null || total == 0 || remaining == null
          ? null
          : remaining / total,
    );
  }

  final int id;
  final String name;

  /// Unix seconds.
  final int? expire;

  /// Remaining part of the traffic.
  final double? left;

  /// Started days until the end; zero or less once it has ended.
  int? daysLeft(DateTime now) => expire == null
      ? null
      : ((expire! - now.millisecondsSinceEpoch / 1000) / 86400).ceil();
}

class Reminders {
  Reminders({
    Future<String?> Function()? read,
    Future<void> Function(String)? write,
  }) : _read = read ?? _readFile,
       _write = write ?? _writeFile;

  static final instance = Reminders();

  /// Same limits as the Android job.
  static const warningDays = 3;
  static const warningTraffic = .1;

  final Future<String?> Function() _read;
  final Future<void> Function(String) _write;
  final state = ValueNotifier(const RemindersState());
  Future<void>? _loading;

  Future<void> load() => _loading ??= () async {
    try {
      state.value = RemindersState.decode(await _read());
    } catch (_) {
      // The defaults remind about the important things.
    }
  }();

  Future<void> toggle(Reminder item, {required bool on}) async {
    await load();
    await _store(
      RemindersState(
        enabled: {
          for (final other in state.value.enabled)
            if (other != item) other,
          if (on) item,
        },
        plans: state.value.plans,
      ),
    );
  }

  Future<void> updatePlans(Iterable<SubscriptionData> rows) async {
    await load();
    await _store(
      RemindersState(
        enabled: state.value.enabled,
        plans: [
          for (final row in rows)
            if (RemindedPlan.from(row) case final plan
                when plan.expire != null || plan.left != null)
              plan,
        ],
      ),
    );
  }

  Future<void> _store(RemindersState next) async {
    if (next.encode() == state.value.encode()) return;
    state.value = next;
    await _write(next.encode());
  }

  /// The plan that ends next, for the note on the home screen.
  RemindedPlan? ending(DateTime now) {
    if (!state.value.enabled.contains(Reminder.expiry)) return null;
    RemindedPlan? result;
    for (final plan in state.value.plans) {
      final days = plan.daysLeft(now);
      if (days == null || days <= 0 || days > warningDays) continue;
      if (result == null || plan.expire! < result.expire!) result = plan;
    }
    return result;
  }

  static Future<File> _file() async => File(
    p.join((await getApplicationSupportDirectory()).path, 'reminders.json'),
  );

  static Future<String?> _readFile() async {
    final file = await _file();
    return await file.exists() ? file.readAsString() : null;
  }

  static Future<void> _writeFile(String value) async {
    final file = await _file();
    final next = File('${file.path}.tmp');
    await next.writeAsString(value, flush: true);
    await next.rename(file.path);
  }
}
