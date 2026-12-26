import 'package:material_ui/material_ui.dart';
import 'package:onexray/pages/connect/repair/step_ring.dart';
import 'package:onexray/pages/shared/widgets/button_progress.dart';
import 'package:onexray/pages/theme/color.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

/// One line of an automatic check.
class StepRow extends StatelessWidget {
  const StepRow({
    super.key,
    required this.state,
    required this.title,
    this.detail,
  });

  final RingPart state;
  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final palette = ColorManager.palette(context);
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 20,
                child: Center(
                  child: switch (state) {
                    RingPart.waiting => Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.borderStrong,
                      ),
                    ),
                    RingPart.running => const ButtonProgressIndicator(size: 18),
                    RingPart.done => Icon(
                      LucideIcons.circleCheck,
                      size: 20,
                      color: palette.runningText,
                    ),
                    RingPart.failed => Icon(
                      LucideIcons.circleX,
                      size: 20,
                      color: palette.destructive,
                    ),
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.rowTitle.copyWith(
                        color: state == RingPart.waiting
                            ? palette.mutedForeground
                            : palette.foreground,
                      ),
                    ),
                    if (detail != null)
                      Text(
                        detail!,
                        style: AppTypography.supporting.copyWith(
                          color: palette.mutedForeground,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
