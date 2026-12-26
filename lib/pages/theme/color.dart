import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/db/database/constants.dart';
import 'package:onexray/pages/theme/oklch.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/shared/event_bus/enum.dart';

@immutable
class AppPalette {
  // The confirmation overlay is shared by both prototype themes.
  static const restoreOverlay = Color.fromRGBO(5, 12, 30, 0.4);

  const AppPalette({
    required this.background,
    required this.foreground,
    required this.card,
    required this.cardForeground,
    required this.popover,
    required this.popoverForeground,
    required this.primary,
    required this.primaryHover,
    required this.primaryText,
    required this.primarySolid,
    required this.primarySolidHover,
    required this.primaryForeground,
    required this.surfaceHover,
    required this.secondary,
    required this.secondaryForeground,
    required this.muted,
    required this.mutedForeground,
    required this.mutedStrong,
    required this.accent,
    required this.accentForeground,
    required this.destructive,
    required this.destructiveSolid,
    required this.destructiveSolidHover,
    required this.destructiveForeground,
    required this.border,
    required this.borderStrong,
    required this.input,
    required this.ring,
    required this.selection,
    required this.switchUnchecked,
    required this.scannerBackground,
    required this.overlay,
    required this.header,
    required this.brand,
    required this.sidebar,
    required this.sidebarForeground,
    required this.sidebarPrimary,
    required this.sidebarPrimaryForeground,
    required this.sidebarAccent,
    required this.sidebarAccentForeground,
    required this.sidebarBorder,
    required this.sidebarRing,
    required this.selectedSurface,
    required this.running,
    required this.runningText,
    required this.runningBadge,
    required this.runningBadgeForeground,
    required this.runningForeground,
    required this.runningSurface,
    required this.restarting,
    required this.restartingText,
    required this.warningSurface,
    required this.destructiveSurface,
    required this.chart1,
    required this.chart2,
    required this.chart3,
    required this.chart4,
    required this.chart5,
  });

  // Dot-matrix monochrome. Red is the only accent: busy, slow and destructive.
  // Interactive colors and solid button fills differ in the dark theme.
  static const light = AppPalette(
    background: Color(0xFFECECEA),
    foreground: Color(0xFF0A0A0A),
    card: Color(0xFFFFFFFF),
    cardForeground: Color(0xFF0A0A0A),
    popover: Color(0xFFFFFFFF),
    popoverForeground: Color(0xFF0A0A0A),
    primary: Color(0xFF0A0A0A),
    primaryHover: Color(0xFF3A3A3A),
    primaryText: Color(0xFF0A0A0A),
    primarySolid: Color(0xFF0A0A0A),
    primarySolidHover: Color(0xFF333333),
    primaryForeground: Color(0xFFFFFFFF),
    surfaceHover: Color(0xFFF1F1EF),
    secondary: Color(0xFFF1F1EF),
    secondaryForeground: Color(0xFF3A3A3A),
    muted: Color(0xFFF1F1EF),
    mutedForeground: Color(0xFF434343),
    mutedStrong: Color(0xFF4A4A4A),
    accent: Color(0xFFE6E6E3),
    accentForeground: Color(0xFF0A0A0A),
    destructive: Color(0xFFB3141B),
    destructiveSolid: Color(0xFFD71921),
    destructiveSolidHover: Color(0xFFA81219),
    destructiveForeground: Color(0xFFFFFFFF),
    border: Color(0xFFD6D6D3),
    borderStrong: Color(0xFFB8B8B4),
    input: Color(0xFFB8B8B4),
    ring: Color(0xFF0A0A0A),
    selection: Color(0xFFCFCFCC),
    switchUnchecked: Color(0xFFA6A6A2),
    scannerBackground: Color(0xFF000000),
    overlay: Color.fromRGBO(0, 0, 0, 0.6),
    header: Color(0xFFECECEA),
    brand: Color(0xFF0A0A0A),
    sidebar: Color(0xFFECECEA),
    sidebarForeground: Color(0xFF4A4A4A),
    sidebarPrimary: Color(0xFF0A0A0A),
    sidebarPrimaryForeground: Color(0xFFFFFFFF),
    sidebarAccent: Color(0xFFE0E0DD),
    sidebarAccentForeground: Color(0xFF0A0A0A),
    sidebarBorder: Color(0xFFD6D6D3),
    sidebarRing: Color(0xFF0A0A0A),
    selectedSurface: Color(0xFFE6E6E3),
    running: Color(0xFF0A0A0A),
    runningText: Color(0xFF0A0A0A),
    runningBadge: Color(0xFF0A0A0A),
    runningBadgeForeground: Color(0xFFFFFFFF),
    runningForeground: Color(0xFFFFFFFF),
    runningSurface: Color(0xFFE6E6E3),
    restarting: Color(0xFFD71921),
    restartingText: Color(0xFFB3141B),
    warningSurface: Color(0xFFF1F1EF),
    destructiveSurface: Color(0xFFFBE9E9),
    chart1: Color(0xFF0A0A0A),
    chart2: Color(0xFF8A8A86),
    chart3: Color(0xFFD71921),
    chart4: Color(0xFF4A4A4A),
    chart5: Color(0xFFB8B8B4),
  );

  static const dark = AppPalette(
    background: Color(0xFF000000),
    foreground: Color(0xFFF4F4F4),
    card: Color(0xFF0F0F0F),
    cardForeground: Color(0xFFF4F4F4),
    popover: Color(0xFF1B1B1B),
    popoverForeground: Color(0xFFF4F4F4),
    primary: Color(0xFFF4F4F4),
    primaryHover: Color(0xFFCFCFCF),
    primaryText: Color(0xFFF4F4F4),
    primarySolid: Color(0xFFF4F4F4),
    primarySolidHover: Color(0xFFCFCFCF),
    primaryForeground: Color(0xFF0A0A0A),
    surfaceHover: Color(0xFF1B1B1B),
    secondary: Color(0xFF1B1B1B),
    secondaryForeground: Color(0xFFE0E0E0),
    muted: Color(0xFF1B1B1B),
    mutedForeground: Color(0xFFBDBDBD),
    mutedStrong: Color(0xFFBDBDBD),
    accent: Color(0xFF262626),
    accentForeground: Color(0xFFF4F4F4),
    destructive: Color(0xFFFF6B6B),
    destructiveSolid: Color(0xFFD71921),
    destructiveSolidHover: Color(0xFFA81219),
    destructiveForeground: Color(0xFFFFFFFF),
    border: Color(0xFF2C2C2C),
    borderStrong: Color(0xFF4A4A4A),
    input: Color(0xFF4A4A4A),
    ring: Color(0xFFF4F4F4),
    selection: Color(0xFF4A4A4A),
    switchUnchecked: Color(0xFF5A5A5A),
    scannerBackground: Color(0xFF000000),
    overlay: Color.fromRGBO(0, 0, 0, 0.6),
    header: Color(0xFF000000),
    brand: Color(0xFFF4F4F4),
    sidebar: Color(0xFF000000),
    sidebarForeground: Color(0xFFBDBDBD),
    sidebarPrimary: Color(0xFFF4F4F4),
    sidebarPrimaryForeground: Color(0xFF0A0A0A),
    sidebarAccent: Color(0xFF1B1B1B),
    sidebarAccentForeground: Color(0xFFF4F4F4),
    sidebarBorder: Color(0xFF2C2C2C),
    sidebarRing: Color(0xFFF4F4F4),
    selectedSurface: Color(0xFF262626),
    running: Color(0xFFF4F4F4),
    runningText: Color(0xFFF4F4F4),
    runningBadge: Color(0xFFF4F4F4),
    runningBadgeForeground: Color(0xFF0A0A0A),
    runningForeground: Color(0xFF0A0A0A),
    runningSurface: Color(0xFF1B1B1B),
    restarting: Color(0xFFFF2D2D),
    restartingText: Color(0xFFFF6B6B),
    warningSurface: Color(0xFF1B1B1B),
    destructiveSurface: Color(0xFF2A1010),
    chart1: Color(0xFFF4F4F4),
    chart2: Color(0xFF7A7A7A),
    chart3: Color(0xFFFF2D2D),
    chart4: Color(0xFFBDBDBD),
    chart5: Color(0xFF4A4A4A),
  );

  static AppPalette of(AppStyle style, Brightness brightness) =>
      switch (style.design) {
        AppDesign.matrix => _matrix(style.tint, brightness),
        AppDesign.materialYou => _material(style.seed, brightness),
      };

  static final _tintCache = <(AccentCode, Brightness), AppPalette>{};

  /// Colors only the lit dots and solid controls; red still means trouble.
  static AppPalette _matrix(AccentCode? tint, Brightness brightness) {
    final base = brightness == Brightness.light ? light : dark;
    if (tint == null) return base;
    return _tintCache.putIfAbsent((tint, brightness), () {
      final tone = tint.dots(brightness);
      final ink = brightness == Brightness.light
          ? const Color(0xFFFFFFFF)
          : const Color(0xFF0A0A0A);
      final hover = Color.alphaBlend(ink.withValues(alpha: .15), tone);
      return AppPalette(
        background: base.background,
        foreground: base.foreground,
        card: base.card,
        cardForeground: base.cardForeground,
        popover: base.popover,
        popoverForeground: base.popoverForeground,
        primary: tone,
        primaryHover: hover,
        primaryText: tone,
        primarySolid: tone,
        primarySolidHover: hover,
        primaryForeground: ink,
        surfaceHover: base.surfaceHover,
        secondary: base.secondary,
        secondaryForeground: base.secondaryForeground,
        muted: base.muted,
        mutedForeground: base.mutedForeground,
        mutedStrong: base.mutedStrong,
        accent: base.accent,
        accentForeground: base.accentForeground,
        destructive: base.destructive,
        destructiveSolid: base.destructiveSolid,
        destructiveSolidHover: base.destructiveSolidHover,
        destructiveForeground: base.destructiveForeground,
        border: base.border,
        borderStrong: base.borderStrong,
        input: base.input,
        ring: tone,
        selection: base.selection,
        switchUnchecked: base.switchUnchecked,
        scannerBackground: base.scannerBackground,
        overlay: base.overlay,
        header: base.header,
        brand: tone,
        sidebar: base.sidebar,
        sidebarForeground: base.sidebarForeground,
        sidebarPrimary: tone,
        sidebarPrimaryForeground: ink,
        sidebarAccent: base.sidebarAccent,
        sidebarAccentForeground: base.sidebarAccentForeground,
        sidebarBorder: base.sidebarBorder,
        sidebarRing: tone,
        selectedSurface: base.selectedSurface,
        running: tone,
        runningText: tone,
        runningBadge: tone,
        runningBadgeForeground: ink,
        runningForeground: ink,
        runningSurface: base.runningSurface,
        restarting: base.restarting,
        restartingText: base.restartingText,
        warningSurface: base.warningSurface,
        destructiveSurface: base.destructiveSurface,
        chart1: tone,
        chart2: base.chart2,
        chart3: base.chart3,
        chart4: base.chart4,
        chart5: base.chart5,
      );
    });
  }

  static final _materialCache = <(Color, Brightness), AppPalette>{};

  /// Material 3 tonal roles of one accent. Error stays red with every accent.
  static AppPalette _material(Color seed, Brightness brightness) =>
      _materialCache.putIfAbsent((seed, brightness), () {
        // A black or gray system accent has no hue to build tones from.
        final gray = HSVColor.fromColor(seed);
        final s = ColorScheme.fromSeed(
          seedColor: seed,
          brightness: brightness,
          dynamicSchemeVariant: gray.value < .08 || gray.saturation < .08
              ? DynamicSchemeVariant.monochrome
              : DynamicSchemeVariant.tonalSpot,
        );
        Color hover(Color color, Color over) =>
            Color.alphaBlend(over.withValues(alpha: .1), color);
        return AppPalette(
          background: s.surface,
          foreground: s.onSurface,
          card: s.surfaceContainer,
          cardForeground: s.onSurface,
          popover: s.surfaceContainerHigh,
          popoverForeground: s.onSurface,
          primary: s.primary,
          primaryHover: hover(s.primary, s.onSurface),
          primaryText: s.primary,
          primarySolid: s.primary,
          primarySolidHover: hover(s.primary, s.onPrimary),
          primaryForeground: s.onPrimary,
          surfaceHover: s.surfaceContainerHighest,
          secondary: s.surfaceContainerHighest,
          secondaryForeground: s.onSurface,
          muted: s.surfaceContainerHighest,
          mutedForeground: s.onSurfaceVariant,
          mutedStrong: s.onSurfaceVariant,
          accent: s.secondaryContainer,
          accentForeground: s.onSecondaryContainer,
          destructive: s.error,
          destructiveSolid: s.error,
          destructiveSolidHover: hover(s.error, s.onError),
          destructiveForeground: s.onError,
          border: s.outlineVariant,
          borderStrong: s.outlineVariant,
          input: s.outline,
          ring: s.primary,
          selection: s.primaryContainer,
          switchUnchecked: s.outline,
          scannerBackground: Colors.black,
          overlay: const Color.fromRGBO(0, 0, 0, 0.6),
          header: s.surface,
          brand: s.primary,
          sidebar: s.surfaceContainer,
          sidebarForeground: s.onSurfaceVariant,
          sidebarPrimary: s.primary,
          sidebarPrimaryForeground: s.onPrimary,
          sidebarAccent: s.secondaryContainer,
          sidebarAccentForeground: s.onSecondaryContainer,
          sidebarBorder: s.outlineVariant,
          sidebarRing: s.primary,
          selectedSurface: s.secondaryContainer,
          running: s.primary,
          runningText: s.primary,
          runningBadge: s.primary,
          runningBadgeForeground: s.onPrimary,
          runningForeground: s.onPrimary,
          runningSurface: s.secondaryContainer,
          restarting: s.error,
          restartingText: s.error,
          warningSurface: s.surfaceContainerHighest,
          destructiveSurface: s.errorContainer,
          chart1: s.primary,
          chart2: s.outline,
          chart3: s.error,
          chart4: s.tertiary,
          chart5: s.outlineVariant,
        );
      });

  /// Fill and content of the chosen row or tab.
  Color get selectedFill =>
      AppStyle.current.material ? selectedSurface : primarySolid;
  Color get onSelectedFill =>
      AppStyle.current.material ? accentForeground : primaryForeground;

  /// A row in use that is not the chosen one.
  Color get runningFill =>
      AppStyle.current.material ? surfaceHover : selectedSurface;

  /// Material You separates cards by tone instead of an outline.
  Color get cardBorder =>
      AppStyle.current.material ? Colors.transparent : border;

  final Color background;
  final Color foreground;
  final Color card;
  final Color cardForeground;
  final Color popover;
  final Color popoverForeground;
  final Color primary;
  final Color primaryHover;
  // Opaque small text on selectedSurface, independent of interaction state.
  final Color primaryText;
  final Color primarySolid;
  final Color primarySolidHover;
  // Foregrounds pair with solid fills, not the dark theme's interactive colors.
  final Color primaryForeground;
  final Color surfaceHover;
  final Color secondary;
  final Color secondaryForeground;
  final Color muted;
  final Color mutedForeground;
  final Color mutedStrong;
  final Color accent;
  final Color accentForeground;
  final Color destructive;
  final Color destructiveSolid;
  final Color destructiveSolidHover;
  final Color destructiveForeground;
  final Color border;
  final Color borderStrong;
  final Color input;
  final Color ring;
  final Color selection;
  final Color switchUnchecked;
  final Color scannerBackground;
  final Color overlay;
  final Color header;
  final Color sidebar;
  final Color brand;
  final Color sidebarForeground;
  final Color sidebarPrimary;
  final Color sidebarPrimaryForeground;
  final Color sidebarAccent;
  final Color sidebarAccentForeground;
  final Color sidebarBorder;
  final Color sidebarRing;
  final Color selectedSurface;
  final Color running;
  final Color runningText;
  final Color runningBadge;
  final Color runningBadgeForeground;
  final Color runningForeground;
  final Color runningSurface;
  final Color restarting;
  final Color restartingText;
  final Color warningSurface;
  final Color destructiveSurface;
  final Color chart1;
  final Color chart2;
  final Color chart3;
  final Color chart4;
  final Color chart5;

  static AppPalette lerp(AppPalette begin, AppPalette end, double t) {
    Color color(Color a, Color b) => Color.lerp(a, b, t) ?? b;

    return AppPalette(
      background: color(begin.background, end.background),
      foreground: color(begin.foreground, end.foreground),
      card: color(begin.card, end.card),
      cardForeground: color(begin.cardForeground, end.cardForeground),
      popover: color(begin.popover, end.popover),
      popoverForeground: color(begin.popoverForeground, end.popoverForeground),
      primary: color(begin.primary, end.primary),
      primaryHover: color(begin.primaryHover, end.primaryHover),
      primaryText: color(begin.primaryText, end.primaryText),
      primarySolid: color(begin.primarySolid, end.primarySolid),
      primarySolidHover: color(begin.primarySolidHover, end.primarySolidHover),
      primaryForeground: color(begin.primaryForeground, end.primaryForeground),
      surfaceHover: color(begin.surfaceHover, end.surfaceHover),
      secondary: color(begin.secondary, end.secondary),
      secondaryForeground: color(
        begin.secondaryForeground,
        end.secondaryForeground,
      ),
      muted: color(begin.muted, end.muted),
      mutedForeground: color(begin.mutedForeground, end.mutedForeground),
      mutedStrong: color(begin.mutedStrong, end.mutedStrong),
      accent: color(begin.accent, end.accent),
      accentForeground: color(begin.accentForeground, end.accentForeground),
      destructive: color(begin.destructive, end.destructive),
      destructiveSolid: color(begin.destructiveSolid, end.destructiveSolid),
      destructiveSolidHover: color(
        begin.destructiveSolidHover,
        end.destructiveSolidHover,
      ),
      destructiveForeground: color(
        begin.destructiveForeground,
        end.destructiveForeground,
      ),
      border: color(begin.border, end.border),
      borderStrong: color(begin.borderStrong, end.borderStrong),
      input: color(begin.input, end.input),
      ring: color(begin.ring, end.ring),
      selection: color(begin.selection, end.selection),
      switchUnchecked: color(begin.switchUnchecked, end.switchUnchecked),
      scannerBackground: color(begin.scannerBackground, end.scannerBackground),
      overlay: color(begin.overlay, end.overlay),
      header: color(begin.header, end.header),
      sidebar: color(begin.sidebar, end.sidebar),
      brand: color(begin.brand, end.brand),
      sidebarForeground: color(begin.sidebarForeground, end.sidebarForeground),
      sidebarPrimary: color(begin.sidebarPrimary, end.sidebarPrimary),
      sidebarPrimaryForeground: color(
        begin.sidebarPrimaryForeground,
        end.sidebarPrimaryForeground,
      ),
      sidebarAccent: color(begin.sidebarAccent, end.sidebarAccent),
      sidebarAccentForeground: color(
        begin.sidebarAccentForeground,
        end.sidebarAccentForeground,
      ),
      sidebarBorder: color(begin.sidebarBorder, end.sidebarBorder),
      sidebarRing: color(begin.sidebarRing, end.sidebarRing),
      selectedSurface: color(begin.selectedSurface, end.selectedSurface),
      running: color(begin.running, end.running),
      runningText: color(begin.runningText, end.runningText),
      runningBadge: color(begin.runningBadge, end.runningBadge),
      runningBadgeForeground: color(
        begin.runningBadgeForeground,
        end.runningBadgeForeground,
      ),
      runningForeground: color(begin.runningForeground, end.runningForeground),
      runningSurface: color(begin.runningSurface, end.runningSurface),
      restarting: color(begin.restarting, end.restarting),
      restartingText: color(begin.restartingText, end.restartingText),
      warningSurface: color(begin.warningSurface, end.warningSurface),
      destructiveSurface: color(
        begin.destructiveSurface,
        end.destructiveSurface,
      ),
      chart1: color(begin.chart1, end.chart1),
      chart2: color(begin.chart2, end.chart2),
      chart3: color(begin.chart3, end.chart3),
      chart4: color(begin.chart4, end.chart4),
      chart5: color(begin.chart5, end.chart5),
    );
  }
}

class AppColorTokens extends ThemeExtension<AppColorTokens> {
  const AppColorTokens(this.palette);

  static const light = AppColorTokens(AppPalette.light);
  static const dark = AppColorTokens(AppPalette.dark);

  final AppPalette palette;

  Color get surface => palette.card;
  Color get surfaceBorder => palette.border;
  Color get primaryText => palette.foreground;
  Color get secondaryText => palette.mutedForeground;
  Color get tagBackground => palette.muted;
  Color get selectedBackground => palette.selectedSurface;

  static AppColorTokens fallback(Brightness brightness) {
    return AppColorTokens(AppPalette.of(AppStyle.current, brightness));
  }

  @override
  AppColorTokens copyWith({AppPalette? palette}) {
    return AppColorTokens(palette ?? this.palette);
  }

  @override
  AppColorTokens lerp(ThemeExtension<AppColorTokens>? other, double t) {
    if (other is! AppColorTokens) {
      return this;
    }
    return AppColorTokens(AppPalette.lerp(palette, other.palette, t));
  }
}

class ColorManager {
  static AppColorTokens tokens(BuildContext context) {
    return Theme.of(context).extension<AppColorTokens>() ??
        AppColorTokens.fallback(Theme.of(context).brightness);
  }

  static AppPalette palette(BuildContext context) => tokens(context).palette;

  static Color surface(BuildContext context) => tokens(context).surface;

  static Color primaryText(BuildContext context) => tokens(context).primaryText;

  static Color secondaryText(BuildContext context) {
    return tokens(context).secondaryText;
  }

  static Color nodeLatency(BuildContext context, int delay) {
    final colors = palette(context);
    if (!PingDelayConstants.isSuccessful(delay)) return colors.mutedForeground;
    // These tones remain legible as small text on normal and selected cards.
    return delay <= 500
        ? colors.runningBadge
        : delay <= 1000
        ? colors.mutedStrong
        : colors.destructive;
  }

  static Color tagBackground(BuildContext context) {
    return tokens(context).tagBackground;
  }

  static Color border(BuildContext context) => tokens(context).surfaceBorder;

  static Color selected(BuildContext context) {
    return tokens(context).selectedBackground;
  }
}
