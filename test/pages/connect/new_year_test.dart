import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/tools/new_year.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/decorations.dart';
import 'package:onexray/pages/connect/dot_cat.dart';
import 'package:onexray/pages/connect/dot_widgets.dart';
import 'package:onexray/pages/connect/new_year.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/pages/theme/theme.dart';
import 'package:onexray/service/settings/language/locale.dart';
import 'package:onexray/service/shared/event_bus/enum.dart';
import 'package:onexray/service/shared/event_bus/look.dart';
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

  testWidgets('the switch, the calendar and a manual choice decide together', (
    tester,
  ) async {
    final bus = AppEventBus();
    addTearDown(bus.close);
    NewYear.now = () => DateTime(2026, 12, 26);
    await tester.pumpWidget(
      app(DecorationBuilder(builder: (_, kind) => Text('${kind?.name}'))),
    );
    expect(find.text('newYear'), findsOneWidget);
    bus.emit(bus.state.copyWith(decorations: false));
    await tester.pumpAndSettle();
    expect(find.text('null'), findsOneWidget);

    NewYear.now = () => DateTime(2027, 7);
    bus.emit(bus.state.copyWith(decorations: true));
    await tester.pumpAndSettle();
    expect(find.text('null'), findsOneWidget);
    // A manual choice stays all year.
    bus.emit(
      bus.state.copyWith(
        look: const AppLook(seasonal: false, decoration: DecorationKind.cat),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('cat'), findsOneWidget);
  });

  test('every season has its dates', () {
    DecorationKind? at(int month, int day) =>
        DecorationKind.season(DateTime(2027, month, day));
    expect(at(12, 14), isNull);
    expect(at(12, 15), DecorationKind.newYear);
    expect(at(1, 14), DecorationKind.newYear);
    expect(at(1, 15), isNull);
    expect(at(2, 14), DecorationKind.hearts);
    expect(at(2, 15), isNull);
    expect(at(4, 1), DecorationKind.sakura);
    expect(at(10, 24), DecorationKind.autumn);
    expect(at(10, 25), DecorationKind.halloween);
    expect(at(11, 1), DecorationKind.autumn);
  });

  test('a look survives saving and damaged data', () {
    const look = AppLook(
      shape: ButtonShape.heart,
      background: LookBackground.waves,
      animation: ConnectAnimation.sparks,
      tint: AccentCode.pink,
      seasonal: false,
      decoration: DecorationKind.party,
      pet: false,
    );
    expect(AppLook.decode(look.encode()), look);
    expect(
      AppLook.decode('{"shape":"cube","pet":false}'),
      const AppLook(pet: false),
    );
    expect(AppLook.decode('broken'), const AppLook());
    expect(AppLook.decode(null), const AppLook());
  });

  testWidgets('decorations never take the connection button tap', (
    tester,
  ) async {
    for (final (design, shape, decoration) in [
      for (final design in AppDesign.values)
        for (final shape in ButtonShape.values)
          for (final decoration in DecorationKind.values)
            (design, shape, decoration),
    ]) {
      AppStyle.current = AppStyle(design: design, shape: shape);
      var taps = 0;
      Widget button(bool connected) => app(
        HomeConnectButton(
          label: 'Connect',
          connected: connected,
          failed: false,
          busy: false,
          decoration: decoration,
          onPressed: () => taps++,
        ),
      );
      await tester.pumpWidget(button(false));
      await tester.pumpWidget(button(true));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(taps, 1, reason: '$design $shape $decoration');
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
            Expanded(child: Flyers(kind: DecorationKind.sakura)),
            DotCat(awake: true),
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
