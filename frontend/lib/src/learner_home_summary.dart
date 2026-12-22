import 'package:flutter/material.dart';

import 'design_tokens.dart';
import 'foundation_ui.dart';
import 'section_heading_band.dart';
import 'teacher_ui.dart';

class LearnerHomeIdentity extends StatelessWidget {
  const LearnerHomeIdentity({
    super.key,
    required this.name,
    required this.group,
    this.number,
    this.campus,
    this.date,
  });

  final String name, group;
  final String? number, campus, date;

  Widget detail(IconData icon, String value) => Text.rich(
    TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Icon(icon, size: 17, color: muted),
          ),
        ),
        TextSpan(text: value),
      ],
    ),
    style: const TextStyle(color: muted),
  );

  @override
  Widget build(BuildContext context) {
    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const WorkspacePageTitle('My learning'),
        Text(
          name,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TeacherTag(group),
            if (number?.isNotEmpty == true)
              detail(Icons.badge_outlined, number!),
            if (campus?.isNotEmpty == true)
              detail(Icons.location_on_outlined, campus!),
          ],
        ),
      ],
    );
    if (date == null) return identity;
    final stamp = detail(Icons.calendar_today_outlined, date!);
    return LayoutBuilder(
      builder: (context, bounds) {
        if (bounds.maxWidth <
            680 * MediaQuery.textScalerOf(context).scale(14) / 14) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [identity, const SizedBox(height: 8), stamp],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: identity),
            const SizedBox(width: 16),
            Flexible(
              fit: FlexFit.loose,
              child: Align(alignment: Alignment.topRight, child: stamp),
            ),
          ],
        );
      },
    );
  }
}

/// All cells in a row follow the tallest label, without clipping larger text.
class LearnerSummaryGrid extends StatelessWidget {
  const LearnerSummaryGrid({super.key, required this.children});
  final List<LearnerSummaryCard> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final columns = box.maxWidth >= 920 * scale
          ? 4
          : box.maxWidth >= 300 * scale
          ? 2
          : 1;
      return Column(
        children: [
          for (var i = 0; i < children.length; i += columns) ...[
            if (i > 0) const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < columns; j++) ...[
                    if (j > 0) const SizedBox(width: 12),
                    Expanded(
                      child: i + j < children.length
                          ? children[i + j]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

class LearnerSummaryCard extends StatelessWidget {
  const LearnerSummaryCard(
    this.label,
    this.value,
    this.note,
    this.icon,
    this.accent,
    this.page, {
    super.key,
    required this.onOpen,
  });
  final String label, value, note;
  final IconData icon;
  final Color accent;
  final int page;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: AfaqDesign.panelDecoration(accent: accent).copyWith(
            borderRadius: radius,
            gradient: AfaqDesign.cardGradient(accent),
            border: Border.all(color: AfaqDesign.cardTint(accent, .24)),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: () => onOpen(page),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: .11),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(icon, size: 20, color: accent),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          label,
                          style: const TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(note, style: const TextStyle(color: muted)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
