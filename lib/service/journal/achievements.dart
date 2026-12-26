import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:onexray/core/constants/preferences.dart';

/// Names are persisted.
enum Achievement {
  firstStart(1),
  nightOwl(1),
  master(1),
  fashion(5),
  catLover(50),
  world(5),
  hours500(500),
  friend(1);

  const Achievement(this.goal);

  final int goal;
}

@immutable
class AchievementsState {
  const AchievementsState({this.progress = const {}, this.got = const {}});

  final Map<Achievement, int> progress;

  /// Kept separately: a count may shrink later, an award never does.
  final Set<Achievement> got;

  int value(Achievement item) => (progress[item] ?? 0).clamp(0, item.goal);
}

class Achievements {
  Achievements({
    Future<String?> Function()? read,
    Future<void> Function(String)? write,
  }) : _read = read ?? (() => PreferencesKey().readAchievements()),
       _write = write ?? ((value) => PreferencesKey().saveAchievements(value));

  static final instance = Achievements();

  final Future<String?> Function() _read;
  final Future<void> Function(String) _write;

  final state = ValueNotifier(const AchievementsState());

  /// The newest award until its card is closed.
  final fresh = ValueNotifier<Achievement?>(null);
  Future<void>? _loading;

  Future<void> load() => _loading ??= () async {
    try {
      final source = await _read();
      if (source == null) return;
      final json = jsonDecode(source) as Map<String, dynamic>;
      final names = {for (final item in Achievement.values) item.name: item};
      state.value = AchievementsState(
        progress: {
          for (final row in (json['progress'] as Map).entries)
            ?names[row.key]: row.value as int,
        },
        got: {for (final name in json['got'] as List) ?names[name]},
      );
    } catch (_) {
      // Damaged progress starts over; it holds nothing important.
    }
  }();

  Future<void> count(Achievement item) => _set(item, (current) => current + 1);

  Future<void> reach(Achievement item, int value) =>
      _set(item, (current) => value > current ? value : current);

  Future<void> connected(DateTime at) async {
    await reach(Achievement.firstStart, 1);
    if (at.hour < 5) await reach(Achievement.nightOwl, 1);
  }

  Future<void> _set(Achievement item, int Function(int current) change) async {
    await load();
    final old = state.value;
    if (old.got.contains(item)) return;
    final current = old.progress[item] ?? 0;
    final next = change(current);
    if (next == current) return;
    final won = next >= item.goal;
    state.value = AchievementsState(
      progress: {...old.progress, item: next},
      got: {...old.got, if (won) item},
    );
    if (won) fresh.value = item;
    await _save();
  }

  Future<void> _save() => _write(
    jsonEncode({
      'progress': {
        for (final row in state.value.progress.entries) row.key.name: row.value,
      },
      'got': [for (final item in state.value.got) item.name],
    }),
  );

  Future<void> clear() async {
    state.value = const AchievementsState();
    fresh.value = null;
    await _save();
  }
}
