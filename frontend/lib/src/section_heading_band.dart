import 'package:flutter/material.dart';
import 'foundation_ui.dart';

class WorkspacePageTitle extends StatelessWidget {
  const WorkspacePageTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Semantics(
      header: true,
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w800,
          color: ink,
        ),
      ),
    ),
  );
}

class SectionHeadingBand extends StatelessWidget {
  const SectionHeadingBand(this.title, {super.key, this.action, this.subtitle});

  final String title;
  final Widget? action;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final label = Semantics(
      header: true,
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          color: ink,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFEDF3FB),
              borderRadius: BorderRadius.circular(8),
              border: const Border(left: BorderSide(color: gold, width: 5)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: action == null
                ? label
                : action is IconButton
                ? Row(
                    children: [
                      Expanded(child: label),
                      const SizedBox(width: 8),
                      action!,
                    ],
                  )
                : OverflowBar(
                    alignment: MainAxisAlignment.spaceBetween,
                    spacing: 8,
                    overflowSpacing: 8,
                    overflowAlignment: OverflowBarAlignment.start,
                    children: [label, action!],
                  ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(
              subtitle!,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: muted),
            ),
          ],
        ],
      ),
    );
  }
}
