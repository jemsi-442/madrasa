import 'design_tokens.dart';
import 'package:flutter/material.dart';

import 'foundation_ui.dart';

// Presentation order is separate from stable page IDs used by links/history.
List<int>? workspacePageOrder(String role) =>
    role == 'TEACHER' ? const [0, 1, 2, 10, 5, 4, 3, 8, 9, 6, 7] : null;

List<int> relatedWorkspacePages(String role, int page) {
  if (page == 0) return const [];
  // These parent pages provide their own child-scoped actions.
  if (role == 'PARENT' && page >= 1 && page <= 9) {
    return const [];
  }
  // Teaching suggestions move toward recording, reporting and communication.
  // Returning to an earlier task belongs to Back or the sidebar, not Next.
  if (role == 'TEACHER') {
    return switch (page) {
      // Curriculum owns lesson planning and its class-assessment handoff.
      // My courses is a separate resource library, not a required next step.
      10 => const [],
      1 => const [2, 4],
      2 => const [4, 8],
      4 => const [3, 8],
      3 => const [8, 9],
      8 => const [9, 7],
      9 => const [7],
      _ => const [],
    };
  }
  final journeys = switch (role) {
    'ADMIN' => const [
      [1, 2, 5],
      [3, 4, 8],
      [8, 9],
      [10, 11],
      [6, 7],
    ],
    'ACCOUNTANT' => const [
      [4, 1, 2, 6],
      [3, 1],
      [5, 6],
      [7, 1],
    ],
    'PARENT' => const [
      [1, 2, 3],
      [8, 9],
      [5, 6],
      [7, 6],
      [4, 7],
    ],
    'LEARNER' => const [
      [1, 2],
      [5, 6],
      [7, 8, 9],
      [3, 1],
      [4, 5],
    ],
    _ => const <List<int>>[],
  };
  final next = <int>{};
  for (final journey in journeys) {
    final index = journey.indexOf(page);
    if (index >= 0 && index + 1 < journey.length) next.add(journey[index + 1]);
  }
  for (final journey in journeys) {
    if (journey.contains(page)) next.addAll(journey.where((i) => i != page));
  }
  return next.take(2).toList();
}

class WorkspaceNextSteps extends StatelessWidget {
  const WorkspaceNextSteps({
    super.key,
    required this.pages,
    required this.onSelect,
  });
  final List<({int index, String title, String purpose, IconData icon})> pages;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    if (pages.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('workspace-next-steps'),
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F5F7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Continue from here',
            style: TextStyle(
              color: ink,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          for (final page in pages)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                child: ListTile(
                  key: ValueKey('next-page-${page.index}'),
                  leading: Icon(page.icon, color: gold),
                  title: Text(
                    page.title,
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_rounded,
                    size: AfaqDesign.iconSmall,
                    color: muted,
                  ),
                  onTap: () => onSelect(page.index),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
