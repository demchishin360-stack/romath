import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/db/database/constants.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/journal/frame.dart';
import 'package:onexray/pages/journal/land.dart';
import 'package:onexray/pages/launch/setup/selectors.dart';
import 'package:onexray/pages/servers/controller.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/motion.dart';
import 'package:onexray/service/connect/coordinator.dart';
import 'package:onexray/service/connect/settings.dart';
import 'package:onexray/service/journal/countries.dart';
import 'package:onexray/service/journal/usage.dart';

/// Where websites see the person: at home or at the server.
class ServerMapPage extends StatefulWidget {
  const ServerMapPage({super.key, this.controller, this.countries, this.home});

  /// An injected controller remains owned by the caller.
  final ServersController? controller;
  final ServerCountries? countries;
  final MapPoint? home;

  @override
  State<ServerMapPage> createState() => _ServerMapPageState();
}

class _ServerMapPageState extends State<ServerMapPage> {
  late final _controller = widget.controller ?? ServersController();
  late final _countries = widget.countries ?? ServerCountries.instance;

  @override
  void initState() {
    super.initState();
    unawaited(_countries.load());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.initialize());
    });
  }

  @override
  void dispose() {
    if (widget.controller == null) unawaited(_controller.close());
    super.dispose();
  }

  /// The fastest usable server of every known country.
  Map<String, CoreConfigData> _byCountry() {
    int rank(CoreConfigData row) =>
        PingDelayConstants.isSuccessful(row.delay) ? row.delay : 1 << 30;
    final result = <String, CoreConfigData>{};
    for (final row in _controller.servers) {
      if (!_controller.catalog.outboundEligible(row)) continue;
      final code = _countries.of(_controller.serverName(row));
      if (code == null || Countries.point(code) == null) continue;
      final old = result[code];
      if (old == null || rank(row) < rank(old)) result[code] = row;
    }
    return result;
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ServersController, ServersPageState>(
    bloc: _controller,
    builder: (context, state) => ValueListenableBuilder(
      valueListenable: _countries.known,
      builder: (context, _, _) {
        final l = AppLocalizations.of(context)!;
        final palette = ColorManager.palette(context);
        final view = state.connectionView;
        final connected = view.phase == ConnectionPhase.connected;
        final available = _byCountry();
        final selection = state.configuration.connection.selection;
        final chosen = selection.kind == SelectionKind.server
            ? state.servers.where((row) => row.id == selection.id).firstOrNull
            : null;
        final server = connected
            ? usageServerName(view)
            : chosen == null
            ? null
            : _controller.serverName(chosen);
        final code = server == null ? null : _countries.of(server);
        final target = code == null ? null : Countries.point(code);
        final locale = WidgetsBinding.instance.platformDispatcher.locale;
        final home =
            widget.home ??
            Countries.home(
              offset: DateTime.now().timeZoneOffset,
              language: locale.languageCode,
              country: locale.countryCode,
            );
        final place = code == null
            ? connected
                  ? l.mapUnknown
                  : l.mapHome
            : setupRegionLabel(l, code);
        final latency = connected
            ? state.servers
                  .where(
                    (row) => row.id == view.runtime?.entries.firstOrNull?.id,
                  )
                  .firstOrNull
                  ?.delay
            : chosen?.delay;
        return JournalFrame(
          title: l.tileMap,
          maxWidth: 960,
          children: [
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WorldMap(
                    home: home,
                    target: target,
                    connected: connected,
                    pins: [
                      for (final code in available.keys) Countries.point(code)!,
                    ],
                    semanticsLabel: l.mapSemantics(place),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    child: Row(
                      spacing: 12,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 2,
                            children: [
                              Text(place, style: AppTypography.panelTitle),
                              JournalNote(
                                !connected
                                    ? l.mapOff
                                    : code == null
                                    ? l.mapUnknownHint
                                    : l.mapSeen,
                                align: TextAlign.start,
                              ),
                            ],
                          ),
                        ),
                        if (latency != null &&
                            PingDelayConstants.isSuccessful(latency))
                          Text(
                            l.homeLatency(latency),
                            style: AppTypography.control.copyWith(
                              color: palette.primaryText,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (available.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final entry in available.entries)
                    ChoiceChip(
                      shape: const StadiumBorder(),
                      key: ValueKey('map-${entry.key}'),
                      label: Text(setupRegionLabel(l, entry.key)),
                      selected: entry.key == code,
                      onSelected: _controller.busy
                          ? null
                          : (_) => unawaited(
                              _controller.choose(
                                context,
                                ServerSelection.server(entry.value.id),
                              ),
                            ),
                    ),
                ],
              ),
            JournalNote(l.mapNote, align: TextAlign.start),
          ],
        );
      },
    ),
  );
}

/// Dotted continents that scroll sideways on phones.
class WorldMap extends StatefulWidget {
  const WorldMap({
    super.key,
    required this.home,
    required this.target,
    required this.connected,
    required this.pins,
    required this.semanticsLabel,
  });

  final MapPoint home;
  final MapPoint? target;
  final bool connected;
  final List<MapPoint> pins;
  final String semanticsLabel;

  static const size = Size(960, 390);

  static Offset project(MapPoint point) =>
      Offset((point.$1 + 180) / 3 * 8, (79.5 - point.$2) / 3 * 8 + 30);

  @override
  State<WorldMap> createState() => _WorldMapState();
}

class _WorldMapState extends State<WorldMap>
    with SingleTickerProviderStateMixin {
  late final _flow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  ScrollController? _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(WorldMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
    if (oldWidget.target != widget.target) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _center());
    }
  }

  void _sync() {
    final moving =
        widget.connected &&
        widget.target != null &&
        !AppMotion.reducedOf(context);
    if (moving) {
      if (!_flow.isAnimating) _flow.repeat();
    } else {
      _flow
        ..stop()
        ..value = 0;
    }
  }

  double _offsetFor(double viewport) {
    final home = WorldMap.project(widget.home).dx;
    final target = widget.target == null
        ? home
        : WorldMap.project(widget.target!).dx;
    return ((home + target) / 2 - viewport / 2).clamp(
      0,
      math.max(0, WorldMap.size.width - viewport),
    );
  }

  void _center() {
    final scroll = _scroll;
    if (!mounted || scroll == null || !scroll.hasClients) return;
    final offset = _offsetFor(scroll.position.viewportDimension);
    if (AppMotion.reducedOf(context)) {
      scroll.jumpTo(offset);
    } else {
      unawaited(
        scroll.animateTo(
          offset,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        ),
      );
    }
  }

  @override
  void dispose() {
    _flow.dispose();
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    final map = RepaintBoundary(
      child: CustomPaint(
        size: WorldMap.size,
        painter: _LandPainter(palette.borderStrong),
        foregroundPainter: _RoutePainter(
          flow: _flow,
          home: WorldMap.project(widget.home),
          target: widget.target == null
              ? null
              : WorldMap.project(widget.target!),
          pins: [for (final pin in widget.pins) WorldMap.project(pin)],
          connected: widget.connected,
          color: palette.primary,
          muted: palette.mutedForeground,
          surface: palette.card,
        ),
      ),
    );
    return Semantics(
      label: widget.semanticsLabel,
      image: true,
      // The map reads west to east in every language.
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 720) {
              return FittedBox(fit: BoxFit.fitWidth, child: map);
            }
            _scroll ??= ScrollController(
              initialScrollOffset: _offsetFor(constraints.maxWidth),
            );
            return SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              child: map,
            );
          },
        ),
      ),
    );
  }
}

class _LandPainter extends CustomPainter {
  const _LandPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final (y, row) in landRows.indexed) {
      for (var x = 0; x < row.length; x++) {
        if (row[x] == '#') {
          canvas.drawCircle(Offset(x * 8 + 4.4, y * 8 + 34), 2.4, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_LandPainter old) => old.color != color;
}

class _RoutePainter extends CustomPainter {
  _RoutePainter({
    required this.flow,
    required this.home,
    required this.target,
    required this.pins,
    required this.connected,
    required this.color,
    required this.muted,
    required this.surface,
  }) : super(repaint: flow);

  final Animation<double> flow;
  final Offset home;
  final Offset? target;
  final List<Offset> pins;
  final bool connected;
  final Color color, muted, surface;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = muted;
    for (final pin in pins) {
      canvas.drawCircle(pin, 4, fill);
    }
    final to = target;
    if (to != null) {
      final lift = math.max(24, (to - home).distance * .35);
      final path = Path()
        ..moveTo(home.dx, home.dy)
        ..quadraticBezierTo(
          (home.dx + to.dx) / 2,
          math.min(home.dy, to.dy) - lift,
          to.dx,
          to.dy,
        );
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = connected ? color.withValues(alpha: .4) : muted;
      canvas.drawPath(path, line);
      if (connected) {
        final metric = path.computeMetrics().first;
        final start = (flow.value * 1.25 - .25) * metric.length;
        canvas.drawPath(
          metric.extractPath(
            math.max(0, start),
            math.max(0, start + metric.length * .25),
          ),
          line
            ..strokeWidth = 4
            ..color = color,
        );
      }
      canvas
        ..drawCircle(
          to,
          13,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = (connected ? color : muted).withValues(alpha: .5),
        )
        ..drawCircle(to, 6, Paint()..color = connected ? color : muted);
    }
    canvas
      ..drawCircle(home, 7, Paint()..color = surface)
      ..drawCircle(home, 5, Paint()..color = connected ? muted : color);
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.home != home ||
      old.target != target ||
      old.connected != connected ||
      old.color != color ||
      !listEquals(old.pins, pins);
}
