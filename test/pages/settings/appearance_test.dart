import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/constants/preferences.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/settings/appearance/looks.dart';
import 'package:onexray/pages/settings/appearance/page.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/pages/theme/theme.dart';
import 'package:onexray/service/settings/language/locale.dart';
import 'package:onexray/service/shared/event_bus/enum.dart';
import 'package:onexray/service/shared/event_bus/look.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:onexray/service/shared/event_bus/state.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  tearDown(() => AppStyle.current = const AppStyle());

  Widget app(AppEventBus bus, {Locale? locale, double scale = 1}) =>
      BlocProvider.value(
        value: bus,
        child: BlocBuilder<AppEventBus, AppEventBusState>(
          builder: (context, state) => AppStyleScope(
            style: AppStyle.of(state),
            child: Builder(
              builder: (context) => MaterialApp(
                theme: AppTheme.material(Brightness.light, mobile: true),
                locale: locale,
                localizationsDelegates: AppLocalePolicy.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(scale),
                    // The animation samples never come to rest.
                    disableAnimations: true,
                  ),
                  child: ShadTheme(
                    data: AppTheme.shad(Brightness.light, mobile: true),
                    child: ShadToaster(child: child!),
                  ),
                ),
                home: const AppearancePage(),
              ),
            ),
          ),
        ),
      );

  testWidgets('choices apply at once and survive a restart', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 4200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final bus = AppEventBus();
    addTearDown(bus.close);
    await tester.pumpWidget(app(bus));
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(AppearancePage)))!;
    expect(find.text(l.appearanceAccent), findsNothing);
    expect(AppTypography.rowTitle.fontFamily, AppFontFamily.dot);

    await tester.tap(find.byKey(const ValueKey('design-materialYou')));
    await tester.pumpAndSettle();
    expect(find.text(l.appearanceAccent), findsOneWidget);
    expect(AppTypography.rowTitle.fontFamily, AppFontFamily.system);
    // No accent is available from this device.
    expect(find.text(l.appearanceSystemAccent), findsNothing);

    await tester.tap(find.byKey(const ValueKey('accent-violet')));
    await tester.pumpAndSettle();
    expect(AppStyle.current.seed, Color(AccentCode.violet.seed));

    await tester.tap(find.text(l.decorationsShow));
    await tester.pumpAndSettle();

    final preferences = PreferencesKey();
    expect(await preferences.readDesign(), 'materialYou');
    expect(await preferences.readAccent(), 'violet');
    expect(await preferences.readSystemAccent(), isFalse);
    expect(await preferences.readDecorations(), isFalse);
    expect(bus.state.design, AppDesign.materialYou);
    expect(bus.state.decorations, isFalse);
  });

  testWidgets('the system accent is offered when the device has one', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 4200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final bus = AppEventBus();
    addTearDown(bus.close);
    const device = 0xFF2E8B57;
    bus.emit(
      bus.state.copyWith(design: AppDesign.materialYou, deviceAccent: device),
    );
    await tester.pumpWidget(app(bus));
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(AppearancePage)))!;
    expect(AppStyle.current.seed, const Color(device));

    await tester.tap(find.text(l.appearanceSystemAccent));
    await tester.pumpAndSettle();
    expect(AppStyle.current.seed, Color(AccentCode.blue.seed));
  });

  testWidgets('every language fits large text on a phone', (tester) async {
    // Placeholder glyphs are far wider than either interface face.
    for (final family in [AppFontFamily.dot, AppFontFamily.system]) {
      final font = FontLoader(family)
        ..addFont(rootBundle.load('assets/fonts/RomathDot-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/RomathDot-Bold.ttf'));
      await tester.runAsync(font.load);
    }
    await tester.binding.setSurfaceSize(const Size(390, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final design in AppDesign.values) {
      for (final locale in AppLocalizations.supportedLocales) {
        final bus = AppEventBus();
        bus.emit(bus.state.copyWith(design: design, deviceAccent: 0xFF2E8B57));
        await tester.pumpWidget(app(bus, locale: locale, scale: 2));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$design $locale');
        await tester.pumpWidget(const SizedBox());
        await bus.close();
      }
    }
  });

  testWidgets('looks, shapes, colors, decorations and the pet are saved', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 4600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final bus = AppEventBus();
    addTearDown(bus.close);
    await tester.pumpWidget(app(bus));
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(AppearancePage)))!;
    Future<void> tap(String key) async {
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    await tap('look-neon');
    expect(LookPreset.neon.matches(bus.state), isTrue);
    expect(AppStyle.current.tint, AccentCode.violet);
    await tap('look-ocean');
    expect(LookPreset.ocean.matches(bus.state), isTrue);
    expect(bus.state.accent, AccentCode.teal);
    await tap('look-classic');
    expect(LookPreset.classic.matches(bus.state), isTrue);

    await tap('tint-green');
    await tap('shape-star');
    await tap('background-glow');
    await tap('animation-sparks');
    // Choosing a decoration stops following the calendar.
    await tap('decoration-party');
    await tester.tap(find.text(l.petCat));
    await tester.pumpAndSettle();
    const chosen = AppLook(
      tint: AccentCode.green,
      shape: ButtonShape.star,
      background: LookBackground.glow,
      animation: ConnectAnimation.sparks,
      decoration: DecorationKind.party,
      seasonal: false,
      pet: false,
    );
    expect(bus.state.look, chosen);
    expect(AppLook.decode(await PreferencesKey().readLook()), chosen);

    final before = bus.state;
    await tap('look-shuffle');
    expect(
      bus.state.look != before.look || bus.state.design != before.design,
      isTrue,
    );
    // A random look never touches decorations or the pet.
    expect(bus.state.look.decoration, DecorationKind.party);
    expect(bus.state.look.pet, isFalse);
    expect(tester.takeException(), isNull);
  });

  test('every dot color stays readable', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
      return x > y ? x / y : y / x;
    }

    for (final tint in AccentCode.values) {
      for (final brightness in Brightness.values) {
        final palette = AppPalette.of(AppStyle(tint: tint), brightness);
        final reason = '$tint $brightness';
        expect(
          contrast(palette.primarySolid, palette.primaryForeground),
          greaterThanOrEqualTo(4.5),
          reason: reason,
        );
        expect(
          contrast(palette.primary, palette.card),
          greaterThanOrEqualTo(4.5),
          reason: reason,
        );
        expect(
          palette.destructive,
          AppPalette.of(const AppStyle(), brightness).destructive,
        );
      }
    }
  });

  testWidgets('switching restyles widgets without a theme and keeps state', (
    tester,
  ) async {
    Widget scope(AppStyle style) => Directionality(
      textDirection: TextDirection.ltr,
      child: AppStyleScope(
        style: style,
        child: LayoutBuilder(
          builder: (_, _) => ListView(children: const [_Probe()]),
        ),
      ),
    );
    await tester.pumpWidget(scope(const AppStyle()));
    await tester.tap(find.text('0'));
    await tester.pump();
    expect(
      tester.widget<Text>(find.text('1')).style!.fontFamily,
      AppFontFamily.dot,
    );
    await tester.pumpWidget(
      scope(const AppStyle(design: AppDesign.materialYou)),
    );
    expect(
      tester.widget<Text>(find.text('1')).style!.fontFamily,
      AppFontFamily.system,
    );
  });

  test('every accent keeps text and errors readable', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
      return x > y ? x / y : y / x;
    }

    // Windows reports black for a black accent.
    for (final accent in [
      for (final value in AccentCode.values) value.seed,
      0xFF000000,
      0xFF7A7A7A,
    ]) {
      for (final brightness in Brightness.values) {
        final palette = AppPalette.of(
          AppStyle(design: AppDesign.materialYou, seed: Color(accent)),
          brightness,
        );
        for (final (text, fill) in [
          (palette.foreground, palette.card),
          (palette.mutedForeground, palette.card),
          (palette.mutedForeground, palette.popover),
          (palette.primaryText, palette.card),
          (palette.primaryForeground, palette.primarySolid),
          (palette.accentForeground, palette.selectedSurface),
          (palette.destructive, palette.card),
        ]) {
          expect(
            contrast(text, fill),
            greaterThanOrEqualTo(4.5),
            reason: '$accent $brightness $text on $fill',
          );
        }
        final error = HSLColor.fromColor(palette.destructive).hue;
        expect(error < 30 || error > 330, isTrue, reason: '$accent $error');
        if (accent == 0xFF000000) {
          expect(HSVColor.fromColor(palette.primary).saturation, lessThan(.05));
        }
      }
    }
  });
}

class _Probe extends StatefulWidget {
  const _Probe();

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  var _taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _taps++),
    child: Text('$_taps', style: AppTypography.rowTitle),
  );
}
