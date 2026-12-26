import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/connect/connect_button.dart';
import 'package:onexray/pages/connect/dot_widgets.dart';
import 'package:onexray/pages/theme/theme.dart';

void main() {
  Widget app(Widget child, {bool active = true}) => MaterialApp(
    theme: AppTheme.dark,
    home: Scaffold(
      body: Center(
        child: TickerMode(enabled: active, child: child),
      ),
    ),
  );

  test('chart levels keep the newest samples and stay truthful when idle', () {
    expect(DotChart.levels(const []), List.filled(DotChart.columns, 0));
    final quiet = DotChart.levels(const [0, 100]);
    expect(quiet.sublist(DotChart.columns - 2), [0, 1]);
    final levels = DotChart.levels([
      999999999,
      for (var index = 1; index <= DotChart.columns; index++) index * 1000000,
    ]);
    expect(levels, hasLength(DotChart.columns));
    expect(levels.last, DotChart.rows);
    expect(levels.first, 1, reason: 'a sample outside the window is ignored');
  });

  testWidgets('the clock counts only for a session on a visible page', (
    tester,
  ) async {
    SessionClock clock(DateTime? startedAt) => SessionClock(
      startedAt: startedAt,
      semanticsLabel: 'Duration',
      fontSize: 56,
    );
    await tester.pumpWidget(app(clock(null)));
    expect(find.text('00:00:00'), findsOneWidget);
    final started = DateTime.now().subtract(
      const Duration(hours: 27, minutes: 3, seconds: 9),
    );
    await tester.pumpWidget(app(clock(started)));
    expect(find.textContaining(RegExp(r'^27:03:(09|10)$')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(app(clock(started), active: false));
    // A paused page leaves no periodic timer; the test would fail otherwise.
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  test('the ring turns red a dot a second and starts over each minute', () {
    expect(
      [0, 1, 30, 59, 60, 61, 120, 121].map(ConnectMark.redDots),
      [0, 1, 30, 59, 60, 1, 60, 1],
    );
  });

  testWidgets('the ring settles after connecting and reacts to taps', (
    tester,
  ) async {
    var taps = 0;
    HomeConnectButton button({bool busy = false, bool connected = false}) =>
        HomeConnectButton(
          label: 'Action',
          connected: connected,
          failed: false,
          busy: busy,
          onPressed: () => taps++,
        );
    await tester.pumpWidget(app(button(busy: true)));
    await tester.pump(const Duration(seconds: 3));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.tap(find.text('Action'));
    await tester.pumpWidget(app(button(connected: true)));
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    await tester.tap(find.text('Action'));
    await tester.pumpAndSettle();
    expect(taps, 2);
  });
}
