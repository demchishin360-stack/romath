import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/service/settings/language/locale.dart';
import 'package:onexray/service/settings/language/service.dart';

enum ThemeCode {
  system("system"),
  light("light"),
  dark("dark");

  const ThemeCode(this.name);

  final String name;

  @override
  String toString() {
    switch (this) {
      case ThemeCode.system:
        return appLocalizationsNoContext().themePageSystem;
      case ThemeCode.light:
        return appLocalizationsNoContext().themePageLight;
      case ThemeCode.dark:
        return appLocalizationsNoContext().themePageDark;
    }
  }

  static ThemeCode fromString(String? name) {
    if (name == null) {
      return ThemeCode.system;
    }
    final theme = ThemeCode.values.firstWhereOrNull(
      (value) => value.name == name,
    );
    if (theme == null) {
      return ThemeCode.system;
    }
    return theme;
  }

  ThemeMode get themeMode {
    switch (this) {
      case ThemeCode.light:
        return ThemeMode.light;
      case ThemeCode.dark:
        return ThemeMode.dark;
      case ThemeCode.system:
        return ThemeMode.system;
    }
  }
}

/// The look of the whole interface. Names are persisted.
enum AppDesign {
  matrix('Matrix'),
  materialYou('Material You');

  const AppDesign(this.label);

  /// A proper name, the same in every language.
  final String label;

  static AppDesign fromString(String? name) =>
      values.firstWhereOrNull((value) => value.name == name) ?? matrix;
}

/// Material You accents. Names are persisted; [seed] generates the palette.
enum AccentCode {
  blue(0xFF3B6FD4),
  cyan(0xFF0091C2),
  teal(0xFF009688),
  green(0xFF4C8F47),
  yellow(0xFF9A7D00),
  orange(0xFFC2651A),
  pink(0xFFC2557F),
  violet(0xFF8059C0);

  const AccentCode(this.seed);

  final int seed;

  static AccentCode fromString(String? name) =>
      values.firstWhereOrNull((value) => value.name == name) ?? blue;
}

enum LanguageCode {
  system("system"),
  en("en"),
  ru("ru"),
  fa("fa"),
  zh("zh"),
  zhHant("zh_Hant");

  const LanguageCode(this.name);

  final String name;

  @override
  String toString() {
    switch (this) {
      case LanguageCode.system:
        return appLocalizationsNoContext().prototypeFollowSystem;
      case LanguageCode.en:
        return appLocalizationsNoContext().prototypeEnglish;
      case LanguageCode.ru:
        return appLocalizationsNoContext().prototypeRussian;
      case LanguageCode.fa:
        return appLocalizationsNoContext().prototypePersian;
      case LanguageCode.zh:
        return appLocalizationsNoContext().prototypeSimplifiedChinese;
      case LanguageCode.zhHant:
        return appLocalizationsNoContext().prototypeTraditionalChinese;
    }
  }

  static LanguageCode fromString(String? name) {
    if (name == null) {
      return LanguageCode.system;
    }
    final value = LanguageCode.values.firstWhereOrNull(
      (value) => value.name == name,
    );
    if (value != null) {
      return value;
    }
    return LanguageCode.system;
  }

  Locale get locale {
    Locale current;
    switch (this) {
      case LanguageCode.system:
        final deviceLocale = WidgetsBinding.instance.platformDispatcher.locale;
        current = deviceLocale;
        break;
      default:
        current = switch (this) {
          LanguageCode.zh => AppLocalePolicy.simplifiedChinese,
          LanguageCode.zhHant => AppLocalePolicy.traditionalChinese,
          _ => Locale(name),
        };
        break;
    }
    return AppLocalePolicy.resolve(
      current,
      AppLocalePolicy.normalizeSupportedLocales(
        AppLocalizations.supportedLocales,
      ),
    );
  }

  TextDirection get textDirection =>
      locale.languageCode == "fa" ? TextDirection.rtl : TextDirection.ltr;
}
