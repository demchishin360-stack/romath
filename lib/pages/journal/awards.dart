import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/connect_button.dart';
import 'package:onexray/pages/connect/dot_widgets.dart';
import 'package:onexray/pages/journal/frame.dart';
import 'package:onexray/pages/main/navigation.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/journal/achievements.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

extension AwardText on Achievement {
  IconData get icon => switch (this) {
    Achievement.firstStart => LucideIcons.zap,
    Achievement.nightOwl => LucideIcons.moon,
    Achievement.master => LucideIcons.wrench,
    Achievement.fashion => LucideIcons.palette,
    Achievement.catLover => LucideIcons.heart,
    Achievement.world => LucideIcons.globe,
    Achievement.hours500 => LucideIcons.activity,
    Achievement.friend => LucideIcons.userPlus,
  };

  (String, String) text(AppLocalizations l) => switch (this) {
    Achievement.firstStart => (l.awardFirstStart, l.awardFirstStartHint),
    Achievement.nightOwl => (l.awardNightOwl, l.awardNightOwlHint),
    Achievement.master => (l.awardMaster, l.awardMasterHint),
    Achievement.fashion => (l.awardFashion, l.awardFashionHint),
    Achievement.catLover => (l.awardCatLover, l.awardCatLoverHint),
    Achievement.world => (l.awardWorld, l.awardWorldHint),
    Achievement.hours500 => (l.awardHours, l.awardHoursHint),
    Achievement.friend => (l.awardFriend, l.awardFriendHint),
  };
}

/// The home button shrunk around an icon.
class AwardBadge extends StatelessWidget {
  const AwardBadge({
    super.key,
    required this.award,
    required this.won,
    this.extent = 84,
  });

  final Achievement award;
  final bool won;
  final double extent;

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    return ExcludeSemantics(
      child: Opacity(
        opacity: won ? 1 : .45,
        child: SizedBox.square(
          dimension: extent,
          child: Stack(
            alignment: Alignment.center,
            children: [
              FittedBox(child: ConnectMark(connected: won)),
              Icon(
                award.icon,
                size: extent * .34,
                color: won
                    ? AppStyle.current.material
                          ? palette.primaryForeground
                          : palette.foreground
                    : palette.mutedForeground,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AwardsPage extends StatelessWidget {
  const AwardsPage({super.key, this.awards});

  final Achievements? awards;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    return ValueListenableBuilder(
      valueListenable: (awards ?? Achievements.instance).state,
      builder: (context, state, _) {
        final all = state.got.length == Achievement.values.length;
        Widget card(Achievement award) {
          final won = state.got.contains(award);
          final (title, hint) = award.text(l);
          final value = state.value(award);
          return Card(
            key: ValueKey('award-${award.name}'),
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              child: Column(
                spacing: 6,
                children: [
                  AwardBadge(award: award, won: won),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppTypography.rowTitle.copyWith(
                      color: won ? palette.foreground : palette.mutedForeground,
                    ),
                  ),
                  JournalNote(hint),
                  if (!won && award.goal > 1) ...[
                    const SizedBox(height: 2),
                    DotProgress(
                      value: value / award.goal,
                      semanticsLabel: title,
                    ),
                    JournalNote(l.awardsCount(value, award.goal)),
                  ],
                ],
              ),
            ),
          );
        }

        final columns =
            MediaQuery.sizeOf(context).width >= AppLayout.mobileBreakpoint
            ? 4
            : 2;
        return JournalFrame(
          title: l.tileAwards,
          maxWidth: 860,
          children: [
            JournalHeading(
              title: l.awardsCount(state.got.length, Achievement.values.length),
              detail: all ? l.awardsAll : l.awardsHint,
            ),
            for (
              var start = 0;
              start < Achievement.values.length;
              start += columns
            )
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    for (final award
                        in Achievement.values.skip(start).take(columns))
                      Expanded(child: card(award)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Slides over the page when an award opens, and leaves by itself.
class AwardNotice extends StatefulWidget {
  const AwardNotice({super.key, required this.child, this.awards});

  final Widget child;
  final Achievements? awards;

  static const visible = Duration(seconds: 7);

  @override
  State<AwardNotice> createState() => _AwardNoticeState();
}

class _AwardNoticeState extends State<AwardNotice> {
  late final _awards = widget.awards ?? Achievements.instance;
  Achievement? _shown;
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    _awards.fresh.addListener(_changed);
    _shown = _awards.fresh.value;
    if (_shown != null) _leaveLater();
  }

  @override
  void dispose() {
    _awards.fresh.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final next = _awards.fresh.value;
    setState(() => _shown = next);
    if (next != null) _leaveLater();
  }

  Future<void> _leaveLater() async {
    final turn = ++_turn;
    await Future<void>.delayed(AwardNotice.visible);
    if (mounted && turn == _turn) _awards.fresh.value = null;
  }

  @override
  Widget build(BuildContext context) {
    final award = _shown;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (award != null)
          PositionedDirectional(
            end: 14,
            start: MediaQuery.sizeOf(context).width >= 720 ? null : 14,
            bottom: 14,
            width: MediaQuery.sizeOf(context).width >= 720 ? 400 : null,
            child: _card(context, award),
          ),
      ],
    );
  }

  Widget _card(BuildContext context, Achievement award) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final (title, hint) = award.text(l);
    return TweenAnimationBuilder<double>(
      key: ValueKey(award),
      tween: Tween(
        begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0,
        end: 1,
      ),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutBack,
      builder: (context, value, child) => Opacity(
        opacity: value.clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, 40 * (1 - value)),
          child: child,
        ),
      ),
      child: Semantics(
        liveRegion: true,
        child: Material(
          key: const ValueKey('award-notice'),
          color: palette.popover,
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
            side: BorderSide(color: palette.borderStrong),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              _awards.fresh.value = null;
              context.pushScoped(AppPageDestination.awards);
            },
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 4, 10),
              child: Row(
                spacing: 14,
                children: [
                  AwardBadge(award: award, won: true, extent: 64),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        JournalNote(l.awardNew, align: TextAlign.start),
                        Text(title, style: AppTypography.panelTitle),
                        JournalNote(hint, align: TextAlign.start),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l.prototypeClose,
                    onPressed: () => _awards.fresh.value = null,
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
