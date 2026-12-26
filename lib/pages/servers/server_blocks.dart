import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/servers/controller.dart';
import 'package:onexray/pages/servers/subscription/user_info.dart';
import 'package:onexray/pages/shared/widgets/button_progress.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/pages/theme/theme.dart';
import 'package:onexray/service/servers/subscription/user_info.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// One card of the server list: a subscription or a set of manual servers.
class ServerBlock {
  const ServerBlock({
    required this.id,
    required this.name,
    required this.rows,
    this.source,
  });

  final String id, name;
  final SubscriptionData? source;

  /// Already filtered and sorted by the caller.
  final List<CoreConfigData> rows;

  /// Splits [rows] without changing their order. Subscriptions come first.
  static List<ServerBlock> split(
    AppLocalizations l,
    ServersController controller,
    List<CoreConfigData> rows,
  ) {
    final wanted = {for (final row in rows) row.id: row};
    final groups = controller.groups(l, filter: false);
    final onlyUngrouped = groups.where((group) => group.manual).length == 1;
    final blocks = <ServerBlock>[];
    for (final manual in [false, true]) {
      for (final group in groups.where((group) => group.manual == manual)) {
        final visible = [
          for (final row in group.rows)
            if (wanted.containsKey(row.id)) row,
        ];
        if (visible.isEmpty) continue;
        blocks.add(
          ServerBlock(
            id: group.id,
            // "Ungrouped" says nothing while there are no other groups.
            name: manual && onlyUngrouped
                ? l.prototypeManualAdditions
                : group.name,
            source: group.source,
            rows: visible,
          ),
        );
      }
    }
    return blocks;
  }
}

class ServerBlockHeader extends StatelessWidget {
  const ServerBlockHeader({
    super.key,
    required this.controller,
    required this.block,
    required this.expanded,
    required this.onToggle,
  });

  final ServersController controller;
  final ServerBlock block;
  final bool expanded;

  /// Null while a search or filter keeps every block open.
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final source = block.source;
    final info = source == null
        ? null
        : SubscriptionUserInfo.fromSubscription(source);
    final testing = controller.testingGroup(block.id);
    final testable = block.rows.where(controller.canTest).toList();
    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: onToggle != null,
                  expanded: expanded,
                  child: InkWell(
                    key: ValueKey('server-block-${block.id}'),
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    onTap: onToggle,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 52),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          spacing: 10,
                          children: [
                            Expanded(
                              child: Text(
                                block.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.sectionTitle,
                              ),
                            ),
                            Text(
                              '${block.rows.length}',
                              style: AppTypography.supporting.copyWith(
                                color: palette.mutedForeground,
                              ),
                            ),
                            if (onToggle != null)
                              Icon(
                                expanded
                                    ? LucideIcons.chevronUp
                                    : LucideIcons.chevronDown,
                                size: 18,
                                color: palette.mutedForeground,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                key: ValueKey('server-block-test-${block.id}'),
                tooltip: testing
                    ? l.prototypeCancel
                    : '${l.prototypeTestServers}: ${block.name}',
                onPressed: testing
                    ? controller.cancellingGroup(block.id)
                          ? null
                          : () => controller.cancelTest(block.id)
                    : controller.busy ||
                          testable.isEmpty ||
                          testable.any(controller.serverBusy)
                    ? null
                    : () =>
                          controller.test(context, testable, groupId: block.id),
                icon: testing
                    ? const ButtonProgressIndicator(size: 18)
                    : const Icon(LucideIcons.gauge, size: 18),
              ),
            ],
          ),
          if (info != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  SubscriptionTrafficDots(info: info),
                  SubscriptionPackageSummary(info: info),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Draws one list item's share of a rounded card, so that a long block stays a
/// lazily built part of a single list.
class ServerBlockSegment extends StatelessWidget {
  const ServerBlockSegment({
    super.key,
    required this.first,
    required this.last,
    required this.child,
  });

  final bool first, last;
  final Widget child;

  static const _inset = 8.0;

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 12 : 0),
      child: CustomPaint(
        painter: _SegmentPainter(
          first: first,
          last: last,
          fill: palette.card,
          border: palette.cardBorder,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            _inset,
            first ? _inset : 0,
            _inset,
            last ? _inset : 0,
          ),
          child: child,
        ),
      ),
    );
  }
}

class _SegmentPainter extends CustomPainter {
  const _SegmentPainter({
    required this.first,
    required this.last,
    required this.fill,
    required this.border,
  });

  final bool first, last;
  final Color fill, border;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = AppRadii.card;
    // Open ends reach past the clip, and segments overlap by half a pixel to
    // hide the seam at fractional heights.
    final top = first ? 0.0 : -2 * radius;
    final bottom = last ? size.height : size.height + 2 * radius;
    final shape = RRect.fromLTRBR(
      .5,
      top + .5,
      size.width - .5,
      bottom - .5,
      const Radius.circular(radius),
    );
    canvas
      ..save()
      ..clipRect(
        Rect.fromLTRB(
          0,
          first ? 0 : -.5,
          size.width,
          last ? size.height : size.height + .5,
        ),
      )
      ..drawRRect(shape, Paint()..color = fill)
      ..drawRRect(
        shape,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_SegmentPainter old) =>
      old.first != first ||
      old.last != last ||
      old.fill != fill ||
      old.border != border;
}

/// Gives a selected row the opposite theme, so that its text, latency and
/// actions stay readable on the solid fill. Open dialogs from outside it.
class SelectedRowTheme extends StatelessWidget {
  const SelectedRowTheme({
    super.key,
    required this.selected,
    required this.builder,
  });

  final bool selected;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    // Material You selects with a tone that already suits the page text.
    if (!selected || AppStyle.current.material) return builder(context);
    final theme = Theme.of(context);
    final inverse = AppTheme.material(
      theme.brightness == Brightness.dark ? Brightness.light : Brightness.dark,
      mobile: MediaQuery.sizeOf(context).width <= AppLayout.mobileBreakpoint,
    );
    return Theme(
      data: inverse.copyWith(platform: theme.platform),
      child: Builder(builder: builder),
    );
  }
}
