import 'date_selection.dart';
import 'package:flutter/material.dart';
import 'admin_forms.dart' show shortDate;
import 'dashboard_components.dart';
import 'foundation_ui.dart';
import 'parent_section.dart';
import 'teacher_ui.dart';

class ParentAcademics extends StatefulWidget {
  const ParentAcademics({
    super.key,
    required this.load,
    required this.childId,
    this.childName,
    this.teacherContact,
    this.onOpen,
    this.refreshToken = 0,
  }) : learnerMode = false;
  const ParentAcademics.learner({
    super.key,
    required this.load,
    this.refreshToken = 0,
  }) : childId = '',
       childName = null,
       teacherContact = null,
       onOpen = null,
       learnerMode = true;
  final bool learnerMode;
  final PageLoader load;
  final String childId;
  final String? childName;
  final Widget? teacherContact;
  final ValueChanged<int>? onOpen;
  final int refreshToken;
  @override
  State<ParentAcademics> createState() => _ParentAcademicsState();
}

class _ParentAcademicsState extends State<ParentAcademics> {
  int year = DateTime.now().year, page = 1;
  int reload = 0;
  bool history = false;
  @override
  void didUpdateWidget(covariant ParentAcademics oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) page = 1;
    if (oldWidget.childId != widget.childId) {
      page = 1;
      history = false;
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 12,
        runSpacing: 10,
        children: [
          SizedBox(
            width: 220,
            child: AfaqYearField(
              label: 'Assessment year',
              value: year,
              lastYear: DateTime.now().year,
              onChanged: (value) => setState(() {
                year = value;
                page = 1;
              }),
            ),
          ),
          const TeacherTag('Published results only'),
        ],
      ),
      const SizedBox(height: 18),
      TeacherData(
        key: ValueKey('academic-${widget.childId}-$year'),
        load: widget.load,
        path: widget.learnerMode
            ? '/api/learner/workspace/academic?year=$year'
            : '/api/assessments/children/${widget.childId}/academic?year=$year',
        refreshToken: widget.refreshToken + reload,
        builder: (raw) {
          final data = recordMap(raw),
              subjects = recordList(recordMap(raw)['subjects']);
          final records = recordList(data['records']);
          final highest = [...subjects]
            ..sort(
              (a, b) => recordNumber(
                b['average'],
              ).compareTo(recordNumber(a['average'])),
            );
          final above = subjects
              .where((r) => recordNumber(r['average']) >= 75)
              .length;
          if (!widget.learnerMode) {
            return parentResults(data, subjects, records, highest, above);
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MetricRow(
                children: [
                  DashboardMetric(
                    label: 'Assessment average',
                    value: data['average'] == null
                        ? 'Not available'
                        : '${data['average']}%',
                    icon: Icons.school_outlined,
                    accent: blue,
                    note: 'Published assessments in $year',
                    dense: true,
                  ),
                  DashboardMetric(
                    label: 'Subjects at 75% or above',
                    value: '$above / ${subjects.length}',
                    icon: Icons.bar_chart_outlined,
                    accent: gold,
                    note: 'Only subjects with published marks',
                    dense: true,
                  ),
                  DashboardMetric(
                    label: 'Highest subject',
                    value: highest.isEmpty
                        ? 'Not available'
                        : recordText(highest.first['name']),
                    icon: Icons.workspace_premium_outlined,
                    accent: forest,
                    note: highest.isEmpty
                        ? 'No published marks yet'
                        : '${highest.first['average']}% assessment average',
                    dense: true,
                  ),
                  DashboardMetric(
                    label: 'Published assessments',
                    value: '${records.length}',
                    icon: Icons.fact_check_outlined,
                    accent: ink,
                    note: 'Approved by the school',
                    dense: true,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TeacherNotice(
                recordText(
                  data['policy'],
                  'Published assessment averages are not term grades or class ranks.',
                ),
              ),
              const SizedBox(height: 18),
              if (records.isEmpty)
                const SurfacePanel(
                  child: EmptyRecords(
                    'No published assessment results for this child and year. Drafts and assessments awaiting review are private.',
                  ),
                ),
              if (subjects.isNotEmpty)
                SurfacePanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const PanelHeading(
                        'Subject performance',
                        subtitle:
                            'Average percentage across published assessments for each subject.',
                      ),
                      subjectList(subjects),
                    ],
                  ),
                ),
              if (records.isNotEmpty) ...[
                const SizedBox(height: 18),
                SurfacePanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const PanelHeading('Published assessment history'),
                      historyList(records),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SurfacePanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const PanelHeading('Teacher feedback'),
                      feedbackList(records),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    ],
  );

  Widget parentResults(
    Map<String, dynamic> data,
    List<Map<String, dynamic>> subjects,
    List<Map<String, dynamic>> records,
    List<Map<String, dynamic>> highest,
    int above,
  ) {
    const violet = Color(0xFF7148AD);
    Widget metric(
      String title,
      String value,
      String note,
      IconData icon,
      Color accent,
    ) => DashboardMetric(
      label: title,
      value: value,
      note: note,
      icon: icon,
      accent: accent,
      dense: true,
      labelFirst: true,
    );
    Widget tab(String title, bool showHistory) => Semantics(
      selected: history == showHistory,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: history == showHistory ? gold : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: TextButton(
          onPressed: () => setState(() => history = showHistory),
          child: Text(title),
        ),
      ),
    );
    Widget guidance(IconData icon, Color accent, String title, String hint) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: accent.withValues(alpha: .10),
                child: Icon(icon, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(hint, style: const TextStyle(color: muted)),
                  ],
                ),
              ),
            ],
          ),
        );
    final results = FamilySection(
      title: 'Subject performance',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            children: [
              tab('By subject', false),
              tab('Assessment history (${records.length})', true),
            ],
          ),
          const Divider(height: 1),
          if (records.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
              child: Column(
                children: [
                  const CircleAvatar(
                    radius: 38,
                    backgroundColor: Color(0xFFE4EFFC),
                    child: Icon(
                      Icons.edit_note_outlined,
                      color: blue,
                      size: 48,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'No published results for $year',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Results for ${widget.childName ?? 'your child'} will appear here once published by the school. Missing results do not mean a score of zero.",
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => setState(() {
                      page = 1;
                      reload++;
                    }),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh results'),
                  ),
                ],
              ),
            )
          else if (history) ...[
            historyList(records),
            const SizedBox(height: 16),
            const PanelHeading('Teacher feedback'),
            feedbackList(records),
          ] else if (subjects.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'No subject averages available. See assessment history for published scores.',
              ),
            )
          else
            subjectList(subjects),
          const Divider(),
          const Text(
            'Teacher drafts and assessments under review remain private.',
            style: TextStyle(color: muted),
          ),
        ],
      ),
    );
    final guide = FamilySection(
      title: 'Understanding results',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          guidance(
            Icons.fact_check_outlined,
            blue,
            'Published assessments',
            'Only results released by your school are included.',
          ),
          const Divider(height: 1),
          guidance(
            Icons.calculate_outlined,
            forest,
            'How the average works',
            'Each published score is converted to a percentage, then all assessments are averaged equally.',
          ),
          const Divider(height: 1),
          guidance(
            Icons.bar_chart_outlined,
            violet,
            'Assessment overview',
            'This is not a term grade or class rank.',
          ),
          const SizedBox(height: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              color: gold.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  guidance(
                    Icons.headset_mic_outlined,
                    gold,
                    'Questions about a result?',
                    "Contact your child's teacher for clarification.",
                  ),
                  if (widget.teacherContact != null)
                    widget.teacherContact!
                  else if (widget.onOpen != null)
                    OutlinedButton.icon(
                      onPressed: () => widget.onOpen!(7),
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text('Open Messages'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MetricRow(
          children: [
            metric(
              'Published assessments',
              '${records.length}',
              'Released by your school',
              Icons.fact_check_outlined,
              blue,
            ),
            metric(
              'Assessment average',
              data['average'] == null ? '\u2014' : '${data['average']}%',
              data['average'] == null
                  ? 'No published marks'
                  : 'Across published assessments',
              Icons.calculate_outlined,
              violet,
            ),
            metric(
              'Subjects at 75%+',
              subjects.isEmpty ? '\u2014' : '$above / ${subjects.length}',
              subjects.isEmpty
                  ? 'No subjects with published marks'
                  : 'Subjects with published marks',
              Icons.bar_chart_outlined,
              gold,
            ),
            metric(
              'Highest subject',
              highest.isEmpty ? '\u2014' : recordText(highest.first['name']),
              highest.isEmpty
                  ? 'No published marks'
                  : '${highest.first['average']}% assessment average',
              Icons.workspace_premium_outlined,
              forest,
            ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, box) => box.maxWidth < 900
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [results, const SizedBox(height: 16), guide],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: results),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: guide),
                  ],
                ),
        ),
        if (widget.onOpen != null) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => widget.onOpen!(9),
                icon: const Icon(Icons.description_outlined),
                label: const Text('View reports'),
              ),
              OutlinedButton.icon(
                onPressed: () => widget.onOpen!(3),
                icon: const Icon(Icons.menu_book_outlined),
                label: const Text("Qur'an Progress"),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget subjectList(List<Map<String, dynamic>> subjects) => Column(
    children: [
      for (final subject in subjects)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 46,
                      height: 46,
                      child: CircularProgressIndicator(
                        value: (recordNumber(subject['average']) / 100)
                            .clamp(0, 1)
                            .toDouble(),
                        color: recordNumber(subject['average']) >= 75
                            ? forest
                            : gold,
                        backgroundColor: line,
                        strokeWidth: 4,
                      ),
                    ),
                    Text(
                      '${recordNumber(subject['average']).round()}%',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  recordText(subject['name']),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                '${subject['assessments']} assessed',
                style: const TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ),
        ),
    ],
  );
  Widget historyList(List<Map<String, dynamic>> records) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      RecordTable(
        minWidth: 800,
        columns: const [
          'Assessment',
          'Subject',
          'Assessed on',
          'Score',
          'Percentage',
          'Published',
        ],
        rows: [
          for (final r in records.skip((page - 1) * 20).take(20))
            DataRow(
              cells: [
                DataCell(Text(recordText(r['title']))),
                DataCell(Text(recordText(recordMap(r['subject'])['name']))),
                DataCell(Text(shortDate(r['assessedOn']))),
                DataCell(Text('${r['score']} / ${r['maxScore']}')),
                DataCell(TeacherTag('${r['percent']}%')),
                DataCell(Text(shortDate(r['publishedAt']))),
              ],
            ),
        ],
      ),
      Wrap(
        spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('Page $page | ${records.length} assessments'),
          IconButton(
            tooltip: 'Previous results',
            onPressed: page > 1 ? () => setState(() => page--) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            tooltip: 'Next results',
            onPressed: page * 20 < records.length
                ? () => setState(() => page++)
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    ],
  );
  Widget feedbackList(List<Map<String, dynamic>> records) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!records.any((r) => recordText(r['feedback'], '').isNotEmpty))
        const Text('No parent-facing feedback was included.'),
      for (final r
          in records
              .where((r) => recordText(r['feedback'], '').isNotEmpty)
              .take(5))
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F6FB),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${r['teacher']} | ${r['title']}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              SelectableText(recordText(r['feedback'])),
              const SizedBox(height: 8),
              Text(
                shortDate(r['publishedAt']),
                style: const TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ),
        ),
    ],
  );
}
