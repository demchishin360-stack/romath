import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/tools/new_year.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/dot_widgets.dart';
import 'package:onexray/pages/connect/new_year.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/pages/theme/theme.dart';
import 'package:onexray/service/settings/language/locale.dart';
import 'package:onexray/service/shared/event_bus/enum.dart';
import 'package:onexray/service/shared/event_bus/service.dart';

void main() {
  tearDown(() {
    NewYear.now = DateTime.now;
    AppStyle.current = const AppStyle();
  });

  Widget app(Widget child, {bool still = false}) => MaterialApp(
    theme: AppTheme.light,
    localizationsDelegates: AppLocalePolicy.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: child!,
    ),
    home: Scaffold(body: Center(child: child)),
  );

  testWidgets('the countdown ticks every second and becomes a greeting', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 26, 0, 44, 58);
    NewYear.now = () => now;
    await tester.pumpWidget(app(const NewYearCountdown()));
    expect(find.text('5 d 23 h 15 m 02 s'), findsOneWidget);
    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('5 d 23 h 15 m 01 s'), findsOneWidget);
    now = DateTime(2026, 12, 31, 23, 59, 59);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00 h 00 m 01 s'), findsOneWidget);
    now = DateTime(2027);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Happy New Year!'), findsOneWidget);
  });

  testWidgets('the date and the switch both decide about decorations', (
    tester,
  ) async {
    final bus = AppEventBus();
    addTearDown(bus.close);
    Widget probe() =>
        app(FestiveBuilder(builder: (_, festive) => Text('$festive')));
    NewYear.now = () => DateTime(2026, 12, 26);
    await tester.pumpWidget(probe());
    expect(find.text('true'), findsOneWidget);
    bus.emit(bus.state.copyWith(decorations: false));
    await tester.pumpAndSettle();
    expect(find.text('false'), findsOneWidget);
    bus.emit(bus.state.copyWith(decorations: true));
    NewYear.now = () => DateTime(2027, 2);
    await tester.pumpAndSettle();
    expect(find.text('false'), findsOneWidget);
  });

  testWidgets('decorations never take the connection button tap', (
    tester,
  ) async {
    for (final design in AppDesign.values) {
      AppStyle.current = AppStyle(design: design);
      var taps = 0;
      Widget button(bool connected) => app(
        HomeConnectButton(
          label: 'Connect',
          connected: connected,
          failed: false,
          busy: false,
          festive: true,
          onPressed: () => taps++,
        ),
      );
      await tester.pumpWidget(button(false));
      await tester.pumpWidget(button(true));
      await tester.pump(const Duration(milliseconds: 100));
      // A point covered by the hat.
      final rect = tester.getRect(find.byType(FilledButton));
      await tester.tapAt(rect.topRight + const Offset(-42, 38));
      await tester.pumpAndSettle();
      expect(taps, 1, reason: '$design');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('reduced motion stops the lights and hides the snow', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        const Column(
          children: [
            Garland(state: GarlandState.on),
            Expanded(child: Snowfall()),
          ],
        ),
        still: true,
      ),
    );
    // Would time out while anything kept moving.
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(Snowfall),
        matching: find.byType(CustomPaint),
      ),
      findsNothing,
    );
  });
}
