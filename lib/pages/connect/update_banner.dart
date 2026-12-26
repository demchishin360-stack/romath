import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/main/navigation.dart';
import 'package:onexray/pages/shared/widgets/setting_row.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/service/settings/app_update/service.dart';
import 'package:onexray/service/shared/event_bus/service.dart';
import 'package:onexray/service/shared/event_bus/state.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// Announces a new version above the home screen on phones. Wide windows show
/// the same reminder in the sidebar.
class HomeUpdateBanner extends StatefulWidget {
  const HomeUpdateBanner({super.key, this.onOpen});

  final void Function(BuildContext context, AppUpdateInfo info)? onOpen;

  @override
  State<HomeUpdateBanner> createState() => _HomeUpdateBannerState();
}

class _HomeUpdateBannerState extends State<HomeUpdateBanner> {
  static String? _hiddenVersion;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width > AppLayout.mobileBreakpoint) {
      return const SizedBox.shrink();
    }
    return BlocSelector<AppEventBus, AppEventBusState, AppUpdateSessionState?>(
      bloc: AppEventBus.instance,
      selector: (state) => state.appUpdateSession,
      builder: (context, session) {
        if (session == null || session.info.latestVersion == _hiddenVersion) {
          return const SizedBox.shrink();
        }
        final l = AppLocalizations.of(context)!;
        final progress = session.progress;
        final open = widget.onOpen ?? _openDialog;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: SettingRow(
              key: const ValueKey('home-update-banner'),
              title: '${l.appUpdateAvailable} ${session.info.latestVersion}',
              subtitle:
                  session.stage == AppUpdateStage.downloading &&
                      progress != null
                  ? l.appUpdateDownloadingProgress((progress * 100).round())
                  : l.appUpdateSeeNew,
              leading: const Icon(LucideIcons.sparkles),
              contentPadding: const EdgeInsetsDirectional.only(
                start: 16,
                end: 4,
              ),
              trailing: IconButton(
                tooltip: l.appUpdateLater,
                icon: const Icon(LucideIcons.x, size: 18),
                onPressed: () =>
                    setState(() => _hiddenVersion = session.info.latestVersion),
              ),
              onTap: () => open(context, session.info),
            ),
          ),
        );
      },
    );
  }

  static void _openDialog(BuildContext context, AppUpdateInfo info) =>
      context.pushAppUpdateDialog(info);
}
