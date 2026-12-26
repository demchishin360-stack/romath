import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/shared/alert.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:onexray/service/shared/failure.dart';

/// Every choice on the page applies and persists at once.
abstract final class AppearanceController {
  static Future<void> apply(
    BuildContext context,
    Future<void> Function(AppEventBus bus) change,
  ) async {
    try {
      await change(AppEventBus.instance);
    } catch (error) {
      if (!context.mounted) return;
      final l = AppLocalizations.of(context)!;
      ContextAlert.showToast(
        context,
        appFailureMessage(l, error, operation: l.buttonSaveFailed),
      );
    }
  }
}
