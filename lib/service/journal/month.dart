import 'package:flutter/foundation.dart';
import 'package:onexray/service/journal/usage.dart';

/// One calendar month out of the [UsageBook].
@immutable
class MonthSummary {
  const MonthSummary._({
    required this.month,
    required this.dayBytes,
    required this.total,
    required this.activeDays,
    this.bestDay,
    this.favorite,
    this.favoriteShare = 0,
    this.countries = const {},
  });

  factory MonthSummary.of(
    UsageBook book,
    DateTime date, {
    String? Function(String server)? country,
  }) {
    final length = DateTime(date.year, date.month + 1, 0).day;
    final dayBytes = List.filled(length, 0);
    final perServer = <String, UsageEntry>{};
    var total = const UsageEntry();
    var activeDays = 0;
    for (var day = 1; day <= length; day++) {
      final rows =
          book.days[UsageBook.dayKey(DateTime(date.year, date.month, day))];
      if (rows == null) continue;
      var sum = const UsageEntry();
      for (final row in rows.entries) {
        sum += row.value;
        perServer[row.key] =
            (perServer[row.key] ?? const UsageEntry()) + row.value;
      }
      if (sum.seconds > 0 || sum.bytes > 0) activeDays++;
      dayBytes[day - 1] = sum.bytes;
      total += sum;
    }
    int? best;
    for (var i = 0; i < length; i++) {
      if (dayBytes[i] > 0 && (best == null || dayBytes[i] > dayBytes[best])) {
        best = i;
      }
    }
    final favorite = perServer.entries.fold<MapEntry<String, UsageEntry>?>(
      null,
      (top, row) =>
          top == null || row.value.seconds > top.value.seconds ? row : top,
    );
    return MonthSummary._(
      month: DateTime(date.year, date.month),
      dayBytes: List.unmodifiable(dayBytes),
      total: total,
      activeDays: activeDays,
      bestDay: best == null ? null : best + 1,
      favorite: favorite?.key,
      favoriteShare: total.seconds == 0
          ? 0
          : (favorite?.value.seconds ?? 0) / total.seconds,
      countries: {for (final name in perServer.keys) ?country?.call(name)},
    );
  }

  final DateTime month;
  final List<int> dayBytes;
  final UsageEntry total;
  final int activeDays;

  /// Day of the month with the most traffic.
  final int? bestDay;
  final String? favorite;

  /// Part of the time spent on [favorite].
  final double favoriteShare;
  final Set<String> countries;

  bool get empty => activeDays == 0;
}
