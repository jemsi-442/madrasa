import 'package:flutter/material.dart';

import 'admin_forms.dart' show shortDate;
import 'course_section_heading.dart';
import 'dashboard_components.dart';
import 'foundation_ui.dart';

class LearnerUpdatesPage extends StatefulWidget {
  const LearnerUpdatesPage({super.key, required this.notices});
  final List<Map<String, dynamic>> notices;

  @override
  State<LearnerUpdatesPage> createState() => _LearnerUpdatesPageState();
}

class _LearnerUpdatesPageState extends State<LearnerUpdatesPage> {
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = search.text.trim().toLowerCase();
    final notices = widget.notices
        .where(
          (n) => [
            n['title'],
            n['message'],
          ].any((v) => recordText(v, '').toLowerCase().contains(query)),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CourseSectionHeading('My updates', icon: Icons.campaign_outlined),
        const SizedBox(height: 8),
        const Text(
          'Read announcements from your school and campus.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 18),
        SurfacePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CourseSectionHeading(
                'Noticeboard',
                icon: Icons.article_outlined,
                action: Text(
                  query.isEmpty
                      ? '${notices.length} ${notices.length == 1 ? 'update' : 'updates'}'
                      : '${notices.length} of ${widget.notices.length} updates',
                ),
              ),
              const SizedBox(height: 14),
              if (widget.notices.isEmpty)
                const EmptyRecords(
                  'No school updates have been published for you yet.',
                )
              else ...[
                TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Search updates',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(search.clear),
                          ),
                  ),
                ),
                if (notices.isEmpty)
                  const EmptyRecords('No updates match your search.'),
                for (final notice in notices)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _LearnerNotice(
                      key: ValueKey(notice['id']),
                      notice: notice,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _LearnerNotice extends StatelessWidget {
  const _LearnerNotice({super.key, required this.notice});
  final Map<String, dynamic> notice;

  @override
  Widget build(BuildContext context) {
    final campus = recordMap(notice['branch'])['name'];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: blue.withValues(alpha: .06),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(14),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    recordText(notice['title'], 'School notice'),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    if (notice['publishAt'] != null)
                      Text(
                        'Published: ${shortDate(notice['publishAt'])}',
                        style: const TextStyle(color: muted),
                      ),
                    Text(
                      campus == null ? 'School-wide' : 'Campus: $campus',
                      style: const TextStyle(color: muted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: SelectableText(
                  recordText(notice['message'], ''),
                  style: const TextStyle(color: ink, fontSize: 16, height: 1.5),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
