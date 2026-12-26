/// Calendar of the New Year decorations. Every value uses the device's own
/// clock and time zone.
abstract final class NewYear {
  /// Replaced by tests that need a fixed date.
  static DateTime Function() now = DateTime.now;

  /// December 15 through January 14.
  static bool inSeason(DateTime date) =>
      date.month == 12 && date.day >= 15 || date.month == 1 && date.day <= 14;

  /// Time left until local midnight on January 1, rounded up to a second, or
  /// null once the new year has begun.
  static Duration? remaining(DateTime date) {
    if (date.month == 1) return null;
    final left = DateTime(date.year + 1).difference(date);
    return Duration(seconds: (left.inMicroseconds / 1000000).ceil());
  }
}
