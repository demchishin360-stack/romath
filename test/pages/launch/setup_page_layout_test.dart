import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/launch/setup/page.dart';
import 'package:onexray/pages/shared/widgets/page_action_bar.dart';
import 'package:onexray/pages/shared/widgets/page_app_bar.dart';
import 'package:onexray/pages/theme/theme.dart';
import 'package:onexray/service/settings/language/locale.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

Widget _host(
  Widget child, {
  Locale locale = const Locale('en'),
  double scale = 1,
  double keyboard = 0,
}) => MaterialApp(
  theme: AppTheme.light,
  locale: locale,
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalePolicy.localizationsDelegates,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(scale),
      viewInsets: EdgeInsets.only(bottom: keyboard),
    ),
    child: ShadTheme(data: AppTheme.shad(Brightness.light), child: child!),
  ),
  home: child,
);

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Finder _footerText(String text) =>
    find.descendant(of: find.byType(PageActionBar), matching: find.text(text));

void main() {
  testWidgets('privacy keeps its return action outside the scrolling text', (
    tester,
  ) async {
    _size(tester, const Size(390, 600));
    var returned = 0;
    var opened = 0;
    await tester.pumpWidget(
      _host(
        SetupPrivacyView(
          failureText: 'The privacy policy could not be opened.',
          onBack: () => returned++,
          onOpenPolicy: () => opened++,
        ),
        scale: 2,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PageAppBar), findsOneWidget);
    expect(find.byType(ShadCard), findsNothing);
    expect(_footerText('Back').hitTestable(), findsOneWidget);
    await tester.ensureVisible(find.text('Read the full privacy policy'));
    await tester.tap(find.text('Read the full privacy policy'));
    expect(opened, 1);
    await tester.ensureVisible(
      find.text('The privacy policy could not be opened.'),
    );
    expect(_footerText('Back').hitTestable(), findsOneWidget);
    await tester.tap(_footerText('Back'));
    expect(returned, 1);
    expect(tester.takeException(), isNull);
  });
}
