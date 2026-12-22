import 'package:flutter/material.dart';
import 'foundation_ui.dart';
import 'section_heading_band.dart';

class FamilySection extends StatelessWidget {
  const FamilySection({
    super.key,
    required this.title,
    required this.child,
    this.action,
  });
  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) => SurfacePanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeadingBand(title, action: action),
        child,
      ],
    ),
  );
}
