import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/tools/platform.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

abstract final class AppFontFamily {
  static const dot = "RomathDot";
  static const dotText = "RomathDotText";

  /// Dot-matrix interface face; lowercase letters use the capital glyphs.
  /// Material You uses the platform face instead.
  static String get sans => AppStyle.current.material ? system : dot;

  /// Fixed-width face with real lowercase, for code where the letter case is
  /// data.
  static String get mono =>
      AppStyle.current.material ? "packages/shadcn_ui/GeistMono" : dotText;

  /// Keeps the letter case of typed text.
  static String get input => AppStyle.current.material ? system : dotText;

  static String get system => AppPlatform.isWindows
      ? "Segoe UI"
      : AppPlatform.isIOS || AppPlatform.isMacOS
      ? ".AppleSystemUIFont"
      : "Roboto";

  /// Covers scripts without dot glyphs before the platform fonts.
  static const _outline = "packages/shadcn_ui/Geist";
  static const windowsSansFallback = <String>[
    _outline,
    "Microsoft YaHei UI",
    "Microsoft YaHei",
  ];

  static List<String> get sansFallback =>
      AppPlatform.isWindows ? windowsSansFallback : const [_outline];
}

abstract final class AppTypography {
  // Match the prototype's type scale and rhythm. Leave glyphs missing from the
  // dot faces to the fallback list.
  static TextStyle _style(int size, [int weight = 400]) => TextStyle(
    fontSize: size.toDouble(),
    fontWeight: FontWeight.values[weight ~/ 100 - 1],
    // Explicit, or widgets without an inherited family start at the fallback.
    fontFamily: AppFontFamily.sans,
    fontFamilyFallback: AppFontFamily.sansFallback,
    height: 1.45,
  );

  /// The dot face needs a larger size than an outline face to stay readable.
  static TextStyle _readable(int size, int dotSize, [int weight = 400]) =>
      _style(AppStyle.current.material ? size : dotSize, weight);

  static TextStyle _textStyle(int size, [int weight = 400]) =>
      _style(size, weight).copyWith(fontFamily: AppFontFamily.mono);

  static TextStyle _inputStyle(int size, [int weight = 400]) =>
      _style(size, weight).copyWith(fontFamily: AppFontFamily.input);

  static TextStyle get pageTitle => _style(26, 600);
  static TextStyle get mobilePageTitle => _style(24, 600);
  static TextStyle get headerBrand => _style(16, 700);
  static TextStyle get breadcrumb => _style(12);
  static TextStyle get breadcrumbCurrent => _style(12, 500);
  static TextStyle get panelTitle => _style(16, 600);
  static TextStyle get sectionTitle => _style(16, 600);
  static TextStyle get rowTitle => _readable(14, 16, 500);
  static TextStyle get fieldLabel => _style(14, 600);
  static TextStyle get jsonEditor => _textStyle(14);
  static TextStyle get rowValue => _style(14);
  static TextStyle get input => _inputStyle(14);
  static TextStyle get supporting => _readable(13, 15);
  static TextStyle get metadata => _readable(13, 15);
  static TextStyle get control => _style(14, 600);
  static TextStyle get navigationLabel => _style(14, 500);
  static TextStyle get selectedNavigationLabel => _style(14, 600);
  static TextStyle get sidebarTagline => _style(12);
  static TextStyle get sidebarGroupLabel => _style(11, 500);
  static TextStyle get mobileNavigationLabel => _readable(11, 12);
  static TextStyle get selectedMobileNavigationLabel => _readable(11, 12, 600);
  static TextStyle get badge => _style(13, 500);
  static TextStyle get code => _textStyle(12);
  static TextStyle get metric => _style(22, 500);

  static TextStyle get pageAction => _style(14, 600);
  static TextStyle get settingsSectionTitle => _style(16, 600);
  static TextStyle get settingsSectionDesktopTitle => _style(16, 600);
  static TextStyle get settingsRow => _style(14, 600);
  static TextStyle get settingsFieldTitle => _style(14, 600);
  static TextStyle get settingsValueLabel => _style(13, 400);
  static TextStyle get settingsValue => _style(13, 500);
  static TextStyle get settingsStatus => _style(13, 600);
  static TextStyle get desktopSettingsValueLabel => _style(13, 400);
  static TextStyle get desktopSettingsValue => _style(13, 500);
  static TextStyle get desktopSettingsStatus => _style(13, 600);
  static TextStyle get desktopSettingsRowValue => _style(13, 400);
  static TextStyle get desktopSettingsVersion => _style(14, 400);
  static TextStyle get desktopSettingsHint => _style(12, 400);
  static TextStyle get desktopSettingsNote => _style(12, 400);
  static TextStyle get desktopSettingsDanger => _style(14, 600);
  static TextStyle get settingsHint => _style(13, 400);
  static TextStyle get settingsThemeOption => _style(14, 400);
  static TextStyle get settingsThemeOptionMobile => _style(14, 400);
  static TextStyle get settingsVersion => _style(13, 400);
  static TextStyle get settingsNote => _style(12, 400);
  static TextStyle get settingsDetailNote => _style(12, 400);
  static TextStyle get settingsSelect => _style(14, 400);
  static TextStyle get settingsInput => _inputStyle(14, 400);
  static TextStyle get routingCardTitle => _style(16, 600);
  static TextStyle get routingCardDescription => _style(13, 400);
  static TextStyle get routingRowTitle => _style(14, 500);
  static TextStyle get routingRowTitleMobile => _style(14, 500);
  static TextStyle get routingRowDescription => _style(13, 400);
  static TextStyle get routingRowValue => _style(13, 400);
  static TextStyle get routingCount => _style(12, 700);
  static TextStyle get routingPreviewTitle => _style(14, 500);
  static TextStyle get routingPreviewBody => _style(13, 400);
  static TextStyle get routingPreviewHint => _style(13, 400);
  static TextStyle get routingPreviewMeta => _style(13, 400);
  static TextStyle get routingSelectionTitle => _style(14, 500);
  static TextStyle get routingSelectionDescription => _style(13, 400);
  static TextStyle get routingSelectionGroup => _style(12, 700);
  static TextStyle get routingSelectionInput => _inputStyle(13, 400);
  static TextStyle get routingSelectionCount => _style(12, 600);
  static TextStyle get routingSelectionNote => _style(12, 400);
  static TextStyle get routingRegionCode => _style(12, 700);
  static TextStyle get routeIdentityLabel => _style(14, 500);
  static TextStyle get routeCount => _style(13, 400);
  static TextStyle get ruleTitleMobile => _style(14, 500);
  static TextStyle get ruleTitleDesktop => _style(14, 500);
  static TextStyle get ruleSummaryDesktop => _style(13, 400);
  static TextStyle get ruleSummary => _style(13, 400);
  static TextStyle get ruleAction => _style(12, 700);
  static TextStyle get ruleNumber => _style(12, 400);
  static TextStyle get conditionTitle => _style(14, 500);
  static TextStyle get conditionSummary => _style(13, 400);
  static TextStyle get routingInput => _inputStyle(14, 400);
  static TextStyle get conditionRelation => _style(12, 400);
  static TextStyle get actionOption => _style(14, 400);
  static TextStyle get selectedActionOption => _style(14, 600);
  static TextStyle get actionHelp => _style(13, 400);
  static TextStyle get ruleAdd => _style(14, 600);
  static TextStyle get configurationTool => _style(14, 600);
  static TextStyle get rawField => _style(14, 500);
  static TextStyle get rawNote => _style(13, 400);
  static TextStyle get runtimeCodePill => _style(13, 500);
  static TextStyle get runtimeCodeAction => _style(14, 600);
  static TextStyle get runtimeCodeMobile => _textStyle(13, 400);
  static TextStyle get runtimeCodeDesktop => _textStyle(13, 400);
  static TextStyle get runtimeCodeNote => _style(13, 400);
  static TextStyle get runtimeCodeDesktopNote => _style(13, 400);
  static TextStyle get routingConditionInput => _textStyle(16, 400);
  static TextStyle get subscriptionField => _style(14, 500);
  static TextStyle get subscriptionInfo => _style(13, 400);
  static TextStyle get subscriptionAgeTitle => _style(14, 500);
  static TextStyle get subscriptionAgeOptional => _style(13, 400);
  static TextStyle get subscriptionAgeWarning => _style(13, 400);
  static TextStyle get subscriptionAgeAction => _style(14, 600);
  static TextStyle get subscriptionClear => _style(13, 600);
  static TextStyle get importMethod => _style(14, 500);
  static TextStyle get importField => _style(14, 500);
  static TextStyle get importHint => _style(13, 400);
  static TextStyle get importJson => _textStyle(14, 400);
  static TextStyle get importJsonHint => _style(13, 400);
  static TextStyle get importSummary => _style(16, 600);
  static TextStyle get importSummaryMeta => _style(13, 400);
  static TextStyle get importStat => _style(13, 400);
  static TextStyle get dialogBack => _style(13, 400);
  static TextStyle get shareLink => _textStyle(13, 400);
  static TextStyle get shareQr => _style(14, 500);
  static TextStyle get shareHint => _style(13, 400);
  static TextStyle get aboutBrandTitle => _style(19, 700);
  static TextStyle get aboutBrandDescription => _style(12, 400);
  static TextStyle get settingsChoiceTitle => _style(14, 600);
  static TextStyle get settingsChoiceDetail => _style(12, 400);
  static TextStyle get iconPreviewBrand => _style(16, 700);
  static TextStyle get iconChoice => _style(13, 400);
  static TextStyle get iconPreviewCaption => _style(12, 400);
  static TextStyle get platformDetailTitle => _style(16, 600);
  static TextStyle get platformDetailBody => _style(14, 400);
  static TextStyle get platformChoiceTitle => _style(14, 500);
  static TextStyle get platformChoiceHint => _style(13, 400);
  static TextStyle get windowsPolicyHint => _style(12, 400);
  static TextStyle get windowsNetworkTitle => _style(16, 600);
  static TextStyle get windowsNetworkMeta => _style(13, 400);
  static TextStyle get windowsNetworkInput => _textStyle(14, 400);
  static TextStyle get windowsNetworkNote => _style(13, 400);
  static TextStyle get setupBrand => _style(19, 700);
  static TextStyle get setupTitle => _style(27, 700);
  static TextStyle get setupDesktopTitle => _style(40, 700);
  static TextStyle get setupWelcomeTitle => _style(25, 700);
  static TextStyle get setupSubtitle => _style(14, 400);
  static TextStyle get setupDesktopSubtitle => _style(16, 400);
  static TextStyle get setupPoint => _style(13, 400);
  static TextStyle get setupDesktopPoint => _style(14, 400);
  static TextStyle get setupProgress => _style(14, 700);
  static TextStyle get setupStepLabel => _style(14, 400);
  static TextStyle get setupStepActive => _style(14, 600);
  static TextStyle get setupReady => _style(16, 600);
  static TextStyle get setupDesktopReady => _style(17, 400);
  static TextStyle get setupPermission => _style(16, 400);
  static TextStyle get setupStatus => _style(13, 400);
  static TextStyle get setupHint => _style(12, 400);
  static TextStyle get setupSkipNote => _style(12, 400);
  static TextStyle get setupRowTitle => _style(16, 600);
  static TextStyle get setupDesktopRowTitle => _style(19, 600);
  static TextStyle get setupDesktopRowDetail => _style(16, 400);
  static TextStyle get setupDesktopTrailing => _style(14, 400);
  static TextStyle get setupImport => _style(14, 400);
  static TextStyle get setupDesktopImport => _style(15, 400);
  static TextStyle get setupAction => _style(16, 600);
  static TextStyle get setupDesktopAction => _style(17, 600);
  static TextStyle get setupChildTitle => _style(23, 700);
  static TextStyle get setupSearch => _textStyle(15, 400);
  static TextStyle get setupError => _style(13, 400);
  static TextStyle get setupPrivacyLink => _style(14, 600);
  static TextStyle get appleSettingTitle => _style(14, 500);
  static TextStyle get appleSettingTitleDesktop => _style(14, 500);
  static TextStyle get appleSettingHint => _style(13, 400);
  static TextStyle get appleSettingHintDesktop => _style(13, 400);
  static TextStyle get appleAutoTitle => _style(16, 600);
  static TextStyle get appleAutoTitleDesktop => _style(16, 600);
  static TextStyle get appleRuleTitle => _style(14, 500);
  static TextStyle get appleRuleTitleDesktop => _style(14, 500);
  static TextStyle get appleRuleHint => _style(13, 400);
  static TextStyle get appleRuleHintDesktop => _style(13, 400);
  static TextStyle get appleWifiToken => _style(13, 500);
  static TextStyle get appleWifiTokenDesktop => _style(13, 500);
  static TextStyle get appleNetworkAction => _style(14, 600);
  static TextStyle get appleNetworkActionDesktop => _style(14, 600);
  static TextStyle get appleFallbackPill => _style(13, 500);
  static TextStyle get appleFallbackPillDesktop => _style(13, 500);
  static TextStyle get appleWifiEdit => _style(14, 600);
  static TextStyle get appleWifiEditDesktop => _style(14, 600);
  static TextStyle get appleWifiHeading => _style(16, 600);
  static TextStyle get appleWifiHeadingDesktop => _style(16, 600);
  static TextStyle get appleWifiDescription => _style(13, 400);
  static TextStyle get appleWifiDescriptionDesktop => _style(13, 400);
  static TextStyle get appleWifiInput => _textStyle(14, 400);
  static TextStyle get appleWifiInputDesktop => _style(14, 400);
  static TextStyle get appleWifiAdd => _style(14, 600);
  static TextStyle get appleWifiAddDesktop => _style(14, 600);
  static TextStyle get appleWifiMatchNote => _style(13, 400);
  static TextStyle get appleWifiMatchNoteDesktop => _style(13, 400);
  static TextStyle get updateTitle => _style(18, 600);
  static TextStyle get updateVersionLabel => _style(13, 400);
  static TextStyle get updateVersion => _style(12, 400);
  static TextStyle get updateNotesHeading => _style(14, 700);
  static TextStyle get updateNotes => _style(13, 400);
  static TextStyle get settingsDanger => _style(14, 600);

  static TextStyle get geodataIntro => _style(13, 400);
  static TextStyle get geodataDesktopIntro => _style(13, 400);
  static TextStyle get geodataDesktopTitle => _style(16, 600);
  static TextStyle get geodataTableHeading => _style(13, 400);
  static TextStyle get geodataTableBody => _style(13, 400);
  static TextStyle get geodataDesktopAction => _style(14, 600);
  static TextStyle get geodataTitle => _style(16, 600);
  static TextStyle get geodataMeta => _style(13, 400);
  static TextStyle get geodataValue => _style(13, 400);
  static TextStyle get geodataAction => _style(14, 600);
  static TextStyle get geodataPrimaryAction => _style(14, 600);
  static TextStyle get geodataField => _style(14, 400);
  static TextStyle get geodataEmpty => _style(13, 400);
  static TextStyle get geodataCategory => _style(14, 500);
  static TextStyle get geodataReference => _textStyle(13, 400);
  static TextStyle get geodataSourceUrl => _textStyle(13, 400);
  static TextStyle get geodataReadonly => _style(13, 500);
  static TextStyle get geodataBody => _style(14, 400);
  static TextStyle get geodataSourceLabel => _style(13, 400);

  static TextStyle get androidTitle => _style(16, 600);
  static TextStyle get androidBody => _style(14, 400);
  static TextStyle get androidModeTitle => _style(14, 500);
  static TextStyle get androidModeHint => _style(12, 400);
  static TextStyle get androidRowTitle => _style(14, 500);
  static TextStyle get androidRowHint => _style(13, 400);
  static TextStyle get androidPackage => _textStyle(13, 400);
  static TextStyle get androidCount => _style(13, 500);
  static TextStyle get androidBadge => _style(13, 500);
  static TextStyle get androidEmpty => _style(13, 400);

  static TextStyle get runtimeLabel => _style(13, 400);
  static TextStyle get runtimeDesktopLabel => _style(13, 400);
  static TextStyle get runtimeValue => _style(14, 500);
  static TextStyle get runtimeDesktopValue => _style(14, 500);
  static TextStyle get runtimeNavigationHint => _style(12, 400);
  static TextStyle get runtimePushHint => _style(13, 400);
  static TextStyle get runtimeDesktopPushHint => _style(13, 400);
  static TextStyle get runtimeSelector => _style(14, 400);
  static TextStyle get runtimeDesktopSelector => _style(14, 400);

  static TextStyle get serverBody => _style(16, 400);
  static TextStyle get serverTitle => _style(14, 600);
  // HTML small rounds up from 5/6 of the prototype's 16px body text.
  static TextStyle get serverDetail => _style(13, 400);
  static TextStyle get serverGroupDetail => _style(13, 400);
  static TextStyle get serverSectionTitle => _style(12, 700);
  static TextStyle get serverRegionCode => _style(12, 700);
  static TextStyle get serverSelectionHealth => _style(12, 600);
  static TextStyle get serverSelectionLabel => _style(12, 400);
  static TextStyle get serverSelectionTitle => _style(14, 500);
  static TextStyle get serverSelectionDetail => _style(13, 400);
  static TextStyle get serverUseLabel => _style(12, 600);
  static TextStyle get serverUseCount => _style(14, 600);
  static TextStyle get serverGroupCode => _style(13, 700);
  static TextStyle get serverGroupTitle => _style(16, 600);
  static TextStyle get serverGroupSummary => _style(13, 400);
  static TextStyle get serverNodeTitle => _style(14, 500);
  static TextStyle get serverProtocol => _style(12, 600);
  static TextStyle get serverGroupAction => _style(14, 600);
  static TextStyle get serverGroupUseCount => _style(12, 700);
  static TextStyle get serverConnectedBadge => _style(12, 700);

  static TextStyle get connectStatusTitle => _style(26, 600);
  static TextStyle get connectStatusDetail => _style(13, 400);
  static TextStyle get homeAction =>
      AppStyle.current.material ? _style(17, 600) : _style(20, 400);
  static TextStyle get homeClock =>
      _style(56, AppStyle.current.material ? 500 : 400).copyWith(
        height: 1,
        // Matrix digits already share one width.
        fontFeatures: AppStyle.current.material
            ? const [FontFeature.tabularFigures()]
            : null,
      );
  static TextStyle get connectButton => _style(14, 600);
  static TextStyle get connectCaption => _style(12, 600);
  static TextStyle get connectChoiceLabel => _style(12, 500);
  static TextStyle get connectChoiceTitle => _style(14, 600);
  static TextStyle get connectChoiceDetail => _style(12, 400);
  static TextStyle get connectChoiceMeta => _style(12, 600);
  static TextStyle get connectWhy => _style(14, 600);
  static TextStyle get connectTrafficTitle => _style(15, 700);
  static TextStyle get connectTrafficGroupTitle => _style(12, 500);
  static TextStyle get connectTrafficLabel => _style(12, 400);
  static TextStyle get connectTrafficValue => _style(15, 600);
  static TextStyle get connectRawTitle => _style(12, 700);
  static TextStyle get connectRawCount => _style(12, 600);
  static TextStyle get connectRawEmptyTitle => _style(12, 700);
  static TextStyle get connectRawEmptyDetail => _style(12, 400);
  static TextStyle get connectRawNotice => _style(12, 400);
  static TextStyle get connectRawRowTitle => _style(13, 600);
  static TextStyle get connectRawRowDetail => _style(12, 400);

  static TextStyle get desktopBrand => _style(20, 600);
  static TextStyle get desktopUpdateLabel => _style(13, 600);
  static TextStyle get connectDesktopStatusTitle => _style(26, 600);
  static TextStyle get connectDesktopStatusDetail => _style(13, 400);
  static TextStyle get connectDesktopAction => _style(14, 600);
  static TextStyle get connectDesktopCaption => _style(14, 600);
  static TextStyle get connectDesktopChoiceLabel => _style(16, 500);
  static TextStyle get connectDesktopChoiceTitle => _style(16, 600);
  static TextStyle get connectDesktopChoiceDetail => _style(12, 400);
  static TextStyle get connectDesktopChoiceMeta => _style(13, 600);
  static TextStyle get connectDesktopWhy => _style(16, 600);
  static TextStyle get connectDesktopTrafficTitle => _style(20, 700);
  static TextStyle get connectDesktopTrafficGroupTitle => _style(15, 500);
  static TextStyle get connectDesktopTrafficLabel => _style(13, 400);
  static TextStyle get connectDesktopRawTitle => _style(15, 700);
  static TextStyle get connectDesktopRawEmptyTitle => _style(14, 700);
  static TextStyle get connectDesktopRawEmptyDetail => _style(12, 400);

  static TextStyle get dialogTitle => _style(16, 600);
  static TextStyle get dialogSubtitle => _style(13, 400);
  static TextStyle get dialogBody => _style(14, 400);
  static TextStyle get dialogCallout => _style(13, 400);
  static TextStyle get dialogOptionTitle => _style(14, 500);
  static TextStyle get dialogOptionDescription => _style(13, 400);
  static TextStyle get dialogOptionEdit => _style(14, 600);
  static TextStyle get dialogGroupTitle => _style(13, 700);
  static TextStyle get dialogGroupMeta => _style(12, 400);
  static TextStyle get dialogAddAction => _style(14, 600);
  static TextStyle get confirmationTitle => _style(20, 600);
  static TextStyle get confirmationDesktopTitle => _style(20, 600);
  static TextStyle get confirmationSubject => _style(14, 600);
  static TextStyle get confirmationBody => _style(14, 400);
  static TextStyle get serverMenuTitle => _style(14, 500);
  static TextStyle get serverMenuHint => _style(13, 400);

  static ShadTextTheme get shad => ShadTextTheme.custom(
    canMerge: false,
    h1Large: pageTitle,
    h1: pageTitle,
    h2: _style(20, 600),
    h3: _style(18, 600),
    h4: sectionTitle,
    p: rowValue,
    blockquote: rowValue,
    table: rowValue,
    list: rowValue,
    lead: _style(15),
    large: panelTitle,
    small: control,
    muted: supporting,
    family: AppFontFamily.sans,
  );

  static TextTheme get material => TextTheme(
    displayLarge: pageTitle,
    displayMedium: pageTitle,
    displaySmall: panelTitle,
    headlineLarge: pageTitle,
    headlineMedium: panelTitle,
    headlineSmall: panelTitle,
    titleLarge: panelTitle,
    titleMedium: sectionTitle,
    titleSmall: rowTitle,
    bodyLarge: input,
    bodyMedium: rowValue,
    bodySmall: supporting,
    labelLarge: control,
    labelMedium: control,
    labelSmall: badge,
  );
}
