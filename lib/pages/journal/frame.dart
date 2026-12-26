import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/shared/widgets/page_app_bar.dart';
import 'package:onexray/pages/shared/widgets/responsive_content.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';

/// Shared frame of the small pages behind the home tiles.
class JournalFrame extends StatelessWidget {
  const JournalFrame({
    super.key,
    required this.title,
    required this.children,
    this.maxWidth = 560,
  });

  final String title;
  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: PageAppBar(title: Text(title)),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: ResponsiveContent(
          desktopMaxWidth: maxWidth,
          adaptiveBreakpoint: maxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: children,
          ),
        ),
      ),
    ),
  );
}

class JournalHeading extends StatelessWidget {
  const JournalHeading({super.key, required this.title, this.detail});

  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      spacing: 6,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppTypography.connectStatusTitle,
        ),
        if (detail != null) JournalNote(detail!),
      ],
    ),
  );
}

class JournalNote extends StatelessWidget {
  const JournalNote(this.text, {super.key, this.align = TextAlign.center});

  final String text;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: align,
    style: AppTypography.supporting.copyWith(
      color: ColorManager.palette(context).mutedForeground,
    ),
  );
}

const journalButtonSize = Size.fromHeight(50);
