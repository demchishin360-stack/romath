import 'package:flutter_test/flutter_test.dart';
import 'package:onexray/core/tools/new_year.dart';

void main() {
  test('decorations run from December 15 through January 14', () {
    for (final (date, expected) in [
      (DateTime(2026, 12, 14, 23, 59, 59), false),
      (DateTime(2026, 12, 15), true),
      (DateTime(2027, 1, 14, 23, 59, 59), true),
      (DateTime(2027, 1, 15), false),
      (DateTime(2027, 7, 1), false),
    ]) {
      expect(NewYear.inSeason(date), expected, reason: '$date');
    }
  });

  test('the countdown ends at midnight on the local clock', () {
    expect(
      NewYear.remaining(DateTime(2026, 12, 26, 0, 44, 58)),
      const Duration(days: 5, hours: 23, minutes: 15, seconds: 2),
    );
    expect(
      NewYear.remaining(DateTime(2026, 12, 31, 23, 59, 59, 1)),
      const Duration(seconds: 1),
    );
    expect(NewYear.remaining(DateTime(2027)), isNull);
  });
}
