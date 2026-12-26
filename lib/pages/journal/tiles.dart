import 'package:material_ui/material_ui.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/main/navigation.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/service/journal/achievements.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// Ways into the smaller features from the home screen.
class HomeTiles extends StatelessWidget {
  const HomeTiles({super.key, required this.onOpen});

  final ValueChanged<AppPageDestination> onOpen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    Widget tile(
      AppPageDestination page,
      IconData icon,
      String title, {
      Widget? trailing,
    }) {
      final label = Text(title, style: AppTypography.rowTitle);
      final mark = Icon(icon, size: 22, color: palette.primaryText);
      return Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('home-tile-${page.segment}'),
          onTap: () => onOpen(page),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: trailing == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [mark, label],
                  )
                : Row(
                    spacing: 12,
                    children: [
                      mark,
                      Expanded(child: label),
                      trailing,
                    ],
                  ),
          ),
        ),
      );
    }

    final tiles = [
      tile(AppPageDestination.services, LucideIcons.gauge, l.tileServices),
      tile(AppPageDestination.serverMap, LucideIcons.globe, l.tileMap),
      tile(AppPageDestination.month, LucideIcons.activity, l.tileMonth),
      tile(AppPageDestination.friend, LucideIcons.userPlus, l.tileFriend),
    ];
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final columns = wide ? 4 : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        for (var start = 0; start < tiles.length; start += columns)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                for (final item in tiles.skip(start).take(columns))
                  Expanded(child: item),
              ],
            ),
          ),
        ValueListenableBuilder(
          valueListenable: Achievements.instance.state,
          builder: (context, state, _) => tile(
            AppPageDestination.awards,
            LucideIcons.trophy,
            l.tileAwards,
            trailing: Text(
              l.awardsCount(state.got.length, Achievement.values.length),
              style: AppTypography.supporting.copyWith(
                color: palette.mutedForeground,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
