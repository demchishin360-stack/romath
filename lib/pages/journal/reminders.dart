import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/tools/platform.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/journal/frame.dart';
import 'package:onexray/pages/shared/widgets/setting_row.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/service/journal/reminders.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key, this.reminders, this.notifies});

  final Reminders? reminders;

  /// Whether the system can remind while the app is closed.
  final bool? notifies;

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  late final _reminders = widget.reminders ?? Reminders.instance;
  bool get _notifies => widget.notifies ?? AppPlatform.isAndroid;

  @override
  void initState() {
    super.initState();
    unawaited(_reminders.load());
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    (String, String) text(Reminder item) => switch (item) {
      Reminder.expiry => (l.reminderExpiry, l.reminderExpiryHint),
      Reminder.traffic => (l.reminderTraffic, l.reminderTrafficHint),
      Reminder.month => (l.reminderMonth, l.reminderMonthHint),
      Reminder.update => (l.reminderUpdate, l.reminderUpdateHint),
    };
    return ValueListenableBuilder(
      valueListenable: _reminders.state,
      builder: (context, state, _) => JournalFrame(
        title: l.remindersTitle,
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Column(
                children: [
                  for (final item
                      in _notifies ? Reminder.values : const [Reminder.expiry])
                    SwitchSettingRow(
                      key: ValueKey('reminder-${item.name}'),
                      title: text(item).$1,
                      subtitle: text(item).$2,
                      value: state.enabled.contains(item),
                      onChanged: (value) =>
                          unawaited(_reminders.toggle(item, on: value)),
                    ),
                ],
              ),
            ),
          ),
          JournalNote(
            _notifies ? l.reminderExample : l.reminderDesktop,
            align: TextAlign.start,
          ),
          const PlanNote(days: Reminders.warningDays),
        ],
      ),
    );
  }
}

/// "The plan ends in … days", as an example and on the home screen.
class PlanNote extends StatelessWidget {
  const PlanNote({super.key, required this.days, this.name, this.onHide});

  final int days;
  final String? name;
  final VoidCallback? onHide;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Card(
      margin: EdgeInsets.zero,
      child: SettingRow(
        title: l.reminderEnds(days),
        subtitle: [?name, l.reminderRenew].join(': '),
        leading: Icon(
          LucideIcons.bell,
          color: ColorManager.palette(context).restartingText,
        ),
        contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 10, 4, 10),
        trailing: onHide == null
            ? null
            : IconButton(
                key: const ValueKey('home-plan-note-hide'),
                tooltip: l.appUpdateLater,
                onPressed: onHide,
                icon: const Icon(LucideIcons.x, size: 18),
              ),
      ),
    );
  }
}

/// Above the home screen while a plan is about to end.
class HomePlanBanner extends StatefulWidget {
  const HomePlanBanner({super.key, this.reminders, this.now});

  final Reminders? reminders;
  final DateTime Function()? now;

  @override
  State<HomePlanBanner> createState() => _HomePlanBannerState();
}

class _HomePlanBannerState extends State<HomePlanBanner> {
  /// Hidden until the next day or the next start.
  static final _hidden = <(int, int)>{};

  @override
  Widget build(BuildContext context) {
    final reminders = widget.reminders ?? Reminders.instance;
    return ValueListenableBuilder(
      valueListenable: reminders.state,
      builder: (context, _, _) {
        final now = (widget.now ?? DateTime.now)();
        final plan = reminders.ending(now);
        final days = plan?.daysLeft(now);
        if (plan == null || days == null || _hidden.contains((plan.id, days))) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: PlanNote(
            key: const ValueKey('home-plan-note'),
            days: days,
            name: plan.name,
            onHide: () => setState(() => _hidden.add((plan.id, days))),
          ),
        );
      },
    );
  }
}
