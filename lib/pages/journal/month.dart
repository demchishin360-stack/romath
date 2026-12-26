import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/tools/file.dart';
import 'package:onexray/core/tools/platform.dart';
import 'package:onexray/core/tools/traffic_format.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/journal/frame.dart';
import 'package:onexray/pages/shared/alert.dart';
import 'package:onexray/pages/shared/widgets/button_progress.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/dot_background.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/pages/theme/layout.dart';
import 'package:onexray/pages/theme/style.dart';
import 'package:onexray/service/journal/countries.dart';
import 'package:onexray/service/journal/month.dart';
import 'package:onexray/service/journal/usage.dart';
import 'package:onexray/service/shared/failure.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

class MonthPage extends StatefulWidget {
  const MonthPage({super.key, this.read, this.now, this.country, this.export});

  final Future<UsageBook> Function()? read;
  final DateTime Function()? now;
  final String? Function(String server)? country;
  final Future<void> Function(Uint8List png, Rect? origin)? export;

  @override
  State<MonthPage> createState() => _MonthPageState();
}

class _MonthPageState extends State<MonthPage> {
  final _picture = GlobalKey();
  late final DateTime _today = (widget.now ?? DateTime.now)();
  late DateTime _month = DateTime(_today.year, _today.month);
  UsageBook? _book;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final book = await (widget.read ?? UsageFile.read)();
    if (widget.country == null) await ServerCountries.instance.load();
    if (mounted) setState(() => _book = book);
  }

  Future<void> _share(BuildContext button) async {
    final box = button.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _exporting = true);
    try {
      final boundary =
          _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await (widget.export ?? _export)(data!.buffer.asUint8List(), origin);
    } catch (error) {
      if (mounted) {
        ContextAlert.showToast(
          context,
          appFailureMessage(AppLocalizations.of(context)!, error),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  static const _file = 'romath-month.png';

  static Future<void> _export(Uint8List png, Rect? origin) async {
    if (AppPlatform.isDesktop) {
      await FileTool.saveData(png, _file);
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png', name: _file)],
        fileNameOverrides: const [_file],
        sharePositionOrigin: origin,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final book = _book;
    if (book == null) {
      return JournalFrame(
        title: l.tileMonth,
        children: const [Center(child: CircularProgressIndicator())],
      );
    }
    final current = DateTime(_today.year, _today.month);
    final first = book.days.keys.isEmpty
        ? current
        : DateTime.parse(
            book.days.keys.reduce((a, b) => a.compareTo(b) < 0 ? a : b),
          );
    final hasPrevious = _month.isAfter(DateTime(first.year, first.month));
    final summary = MonthSummary.of(
      book,
      _month,
      country: widget.country ?? ServerCountries.instance.of,
    );
    return JournalFrame(
      title: l.tileMonth,
      children: [
        if (hasPrevious || _month.isBefore(current))
          Row(
            children: [
              IconButton(
                key: const ValueKey('month-previous'),
                tooltip: l.monthPrevious,
                onPressed: hasPrevious
                    ? () => setState(
                        () => _month = DateTime(_month.year, _month.month - 1),
                      )
                    : null,
                icon: const Icon(LucideIcons.chevronLeftDir),
              ),
              Expanded(child: JournalNote(_monthName(l, _month))),
              IconButton(
                key: const ValueKey('month-next'),
                tooltip: l.monthNext,
                onPressed: _month.isBefore(current)
                    ? () => setState(
                        () => _month = DateTime(_month.year, _month.month + 1),
                      )
                    : null,
                icon: const Icon(LucideIcons.chevronRightDir),
              ),
            ],
          ),
        if (summary.empty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: JournalHeading(
              title: l.monthEmpty,
              detail: l.monthEmptyHint,
            ),
          )
        else ...[
          RepaintBoundary(
            key: _picture,
            child: MonthCard(
              summary: summary,
              lastDay: _month == current ? _today.day : summary.dayBytes.length,
            ),
          ),
          Builder(
            builder: (button) => FilledButton.icon(
              key: const ValueKey('month-share'),
              style: FilledButton.styleFrom(minimumSize: journalButtonSize),
              onPressed: _exporting ? null : () => _share(button),
              icon: _exporting
                  ? const ButtonProgressIndicator()
                  : const Icon(LucideIcons.share2, size: 20),
              label: Text(
                AppPlatform.isDesktop ? l.monthSaveImage : l.monthShareImage,
              ),
            ),
          ),
        ],
        JournalNote(l.monthNote),
      ],
    );
  }
}

String _monthName(AppLocalizations l, DateTime month) {
  final name = DateFormat('LLLL y', l.localeName).format(month);
  return name.isEmpty ? name : name[0].toUpperCase() + name.substring(1);
}

/// The part that becomes a picture. It names no sites and no keys.
class MonthCard extends StatelessWidget {
  const MonthCard({super.key, required this.summary, required this.lastDay});

  final MonthSummary summary;
  final int lastDay;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final palette = ColorManager.palette(context);
    final muted = AppTypography.supporting.copyWith(
      color: palette.mutedForeground,
    );
    String time(int seconds) => seconds < 3600
        ? l.monthMinutes((seconds / 60).round())
        : l.monthHours((seconds / 3600).round());
    String traffic(int bytes) =>
        '\u2066${formatTraffic(bytes, connection: true)}\u2069';
    final best = summary.bestDay;
    Widget fact(String title, String value, String? detail) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(title, style: muted),
          Text(value, style: AppTypography.panelTitle),
          if (detail != null) Text(detail, style: muted),
        ],
      ),
    );
    String day(int value) =>
        DateFormat.MMMMd(l.localeName)
            .format(DateTime(summary.month.year, summary.month.month, value));
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Container(
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: palette.borderStrong),
        ),
        color: palette.card.withValues(alpha: 1),
        child: Stack(
          children: [
            const Positioned.fill(child: LookBackdrop(still: true)),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _monthName(l, summary.month),
                          style: AppTypography.panelTitle,
                        ),
                      ),
                      Text(
                        'Romath',
                        style: AppTypography.panelTitle.copyWith(
                          color: palette.primaryText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      traffic(summary.total.bytes),
                      style: AppTypography.pageTitle.copyWith(
                        fontSize: 56,
                        height: 1.1,
                        color: palette.primaryText,
                      ),
                    ),
                  ),
                  Text(l.monthThrough, style: muted),
                  const SizedBox(height: 18),
                  ExcludeSemantics(
                    child: SizedBox(
                      height: 96,
                      child: CustomPaint(
                        painter: _DaysPainter(
                          values: summary.dayBytes.take(lastDay).toList(),
                          best: best == null ? null : best - 1,
                          color: palette.primary,
                          faint: palette.border,
                          dots: !AppStyle.current.material,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(child: Text('1', style: muted)),
                      Text(day(lastDay), style: muted),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 14,
                    children: [
                      fact(
                        l.monthWithVpn,
                        time(summary.total.seconds),
                        l.monthPerDay(
                          time(summary.total.seconds ~/ math.max(1, lastDay)),
                        ),
                      ),
                      fact(
                        l.monthFavorite,
                        summary.favorite ?? '—',
                        l.monthShare((summary.favoriteShare * 100).round()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 14,
                    children: [
                      fact(
                        l.monthBest,
                        best == null ? '—' : day(best),
                        best == null
                            ? null
                            : traffic(summary.dayBytes[best - 1]),
                      ),
                      fact(
                        l.monthCountries,
                        summary.countries.isEmpty
                            ? '—'
                            : '${summary.countries.length}',
                        l.monthCountriesHint,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DaysPainter extends CustomPainter {
  const _DaysPainter({
    required this.values,
    required this.best,
    required this.color,
    required this.faint,
    required this.dots,
  });

  final List<int> values;
  final int? best;
  final Color color, faint;
  final bool dots;

  @override
  void paint(Canvas canvas, Size size) {
    final peak = values.fold(1, math.max);
    final pitch = size.width / math.max(values.length, 7);
    final paint = Paint();
    for (final (index, value) in values.indexed) {
      paint.color = value == 0
          ? faint
          : color.withValues(alpha: index == best ? 1 : .45);
      final share = value / peak;
      if (dots) {
        final radius = math.min(3.4, pitch * .36);
        final rows = size.height ~/ 8;
        final lit = math.max(1, (share * rows).ceil());
        for (var row = 0; row < lit; row++) {
          canvas.drawCircle(
            Offset((index + .5) * pitch, size.height - 4 - row * 8),
            radius,
            paint,
          );
        }
      } else {
        final height = math.max(4.0, share * size.height);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              index * pitch + pitch * .12,
              size.height - height,
              pitch * .76,
              height,
            ),
            const Radius.circular(3),
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DaysPainter old) =>
      !listEquals(old.values, values) ||
      old.best != best ||
      old.color != color ||
      old.dots != dots;
}
