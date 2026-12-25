import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/launch/setup/widgets.dart';
import 'package:onexray/pages/shared/widgets/button_progress.dart';
import 'package:onexray/pages/shared/widgets/page_app_bar.dart';
import 'package:onexray/pages/shared/widgets/page_action_bar.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SetupPrivacyPage extends StatelessWidget {
  const SetupPrivacyPage({super.key});

  // Romath has no published policy page yet; the summary below is complete.
  @override
  Widget build(BuildContext context) =>
      SetupPrivacyView(onBack: () => context.pop());
}

class SetupPrivacyView extends StatelessWidget {
  const SetupPrivacyView({
    super.key,
    this.busy = false,
    this.failureText,
    required this.onBack,
    this.onOpenPolicy,
  });

  final bool busy;
  final String? failureText;
  final VoidCallback onBack;
  final VoidCallback? onOpenPolicy;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final detailStyle = AppTypography.rowValue.copyWith(
      color: palette.mutedForeground,
    );
    return Scaffold(
      appBar: PageAppBar(
        leading: IconButton(
          tooltip: l.prototypeBack,
          onPressed: onBack,
          icon: const Icon(LucideIcons.arrowLeftDir),
        ),
        title: Text(l.prototypePrivacyPolicy),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SetupBody(
          children: [
            Text(l.prototypeNoDataUpload, style: AppTypography.rowValue),
            const SizedBox(height: 24),
            Text(l.prototypeConfiguredSourcesNotice, style: detailStyle),
            const SizedBox(height: 24),
            Text(l.prototypeRegionPrivacyNotice, style: detailStyle),
            if (onOpenPolicy != null) ...[
              const SizedBox(height: 24),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: busy ? null : onOpenPolicy,
                  icon: const Icon(LucideIcons.externalLink, size: 18),
                  label: ButtonProgress(
                    busy: busy,
                    child: Text(l.prototypeReadFullPrivacyPolicy),
                  ),
                ),
              ),
            ],
            if (failureText != null) SetupError(text: failureText!),
          ],
        ),
      ),
      bottomNavigationBar: PageActionBar(
        children: [
          SetupActionButton(label: l.prototypeBack, onPressed: onBack),
        ],
      ),
    );
  }
}
