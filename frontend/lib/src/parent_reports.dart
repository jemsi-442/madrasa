import 'package:flutter/material.dart';
import 'admin_forms.dart' show shortDate;
import 'dashboard_components.dart';
import 'foundation_ui.dart';
import 'family_office_dialog.dart';
import 'admin_forms.dart' show PageSubmitter;
import 'parent_section.dart';
import 'report_preview.dart';
import 'teacher_ui.dart';

class ParentReports extends StatefulWidget {
  const ParentReports({
    super.key,
    required this.load,
    required this.childId,
    this.onOpen,
    this.teacherLink,
    this.submit,
    this.onThreadReady,
    this.refreshToken = 0,
  }) : learnerMode = false;
  const ParentReports.learner({
    super.key,
    required this.load,
    this.refreshToken = 0,
  }) : childId = '',
       onOpen = null,
       teacherLink = null,
       submit = null,
       onThreadReady = null,
       learnerMode = true;
  final bool learnerMode;
  final PageLoader load;
  final PageSubmitter? submit;
  final String childId;
  final ValueChanged<int>? onOpen;
  final ReportTeacherLinkBuilder? teacherLink;
  final void Function(String childId, String threadId)? onThreadReady;
  final int refreshToken;
  @override
  State<ParentReports> createState() => _ParentReportsState();
}

class _ParentReportsState extends State<ParentReports> {
  int page = 1;
  int reload = 0;
  bool history = false;
  @override
  void didUpdateWidget(covariant ParentReports oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.childId != widget.childId) {
      page = 1;
      history = false;
    }
    if (oldWidget.refreshToken != widget.refreshToken) page = 1;
  }

  String get base => widget.learnerMode
      ? '/api/learner/workspace/reports'
      : '/api/student-reports/children/${widget.childId}';
  String path(Map<String, dynamic> row) => '$base/${row['id']}/pdf';
  String reportLabel(Map<String, dynamic> row) {
    final snapshot = recordMap(row['snapshot']);
    return [
      recordText(recordMap(snapshot['student'])['fullName'], ''),
      recordText(recordMap(snapshot['period'])['name'], 'Learning report'),
    ].where((part) => part.isNotEmpty).join(' · ');
  }

  Future<void> preview(Map<String, dynamic> row) async {
    final childId = widget.childId;
    final thread = await showPublishedReport(
      context,
      row,
      widget.load,
      path(row),
      reportLabel: reportLabel(row),
      teacherLink: widget.onThreadReady == null ? null : widget.teacherLink,
    );
    if (mounted && widget.childId == childId && thread != null) {
      widget.onThreadReady?.call(childId, thread);
    }
  }

  Widget pdf(Map<String, dynamic> row) => ReportPdfButton(
    load: widget.load,
    path: path(row),
    reportLabel: reportLabel(row),
  );
  @override
  Widget build(BuildContext context) => TeacherData(
    key: ValueKey('${widget.childId}-$page'),
    load: widget.load,
    path: '$base?page=$page',
    refreshToken: widget.refreshToken + reload,
    builder: (raw) {
      final data = recordMap(raw), reports = recordList(data['items']);
      final total = recordNumber(recordMap(data['meta'])['totalItems']).toInt();
      if (!widget.learnerMode) {
        final newest = page == 1 && reports.isNotEmpty
            ? reports.first
            : const <String, dynamic>{};
        final latest =
            recordMap(data['meta'])['latestPublishedOn'] ??
            newest['publishedOn'] ??
            newest['createdAt'];
        return parentView(reports, total, latest);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SurfacePanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PanelHeading(
                  'Available Reports',
                  subtitle: widget.learnerMode
                      ? 'View and download your school-published learning reports.'
                      : 'View and download school-published learning reports for your selected child.',
                ),
                if (reports.isEmpty)
                  const EmptyRecords(
                    'No published reports are available. Teacher drafts and reports awaiting review stay private.',
                  )
                else
                  available(reports),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SurfacePanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const PanelHeading(
                  'Report History',
                  subtitle:
                      'Each published document keeps the records reviewed at the time it was issued.',
                ),
                if (reports.isNotEmpty) historyTable(reports),
                pager(total),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const TeacherNotice(
            'Need a correction? Contact your school. Retracted reports are no longer available for download. Previously downloaded copies cannot be recalled.',
          ),
        ],
      );
    },
  );

  Widget parentView(
    List<Map<String, dynamic>> reports,
    int total,
    dynamic latest,
  ) {
    void refresh() => setState(() {
      page = 1;
      reload++;
    });
    Widget tab(String label, bool showHistory) => Semantics(
      selected: history == showHistory,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              width: 3,
              color: history == showHistory ? gold : Colors.transparent,
            ),
          ),
        ),
        child: TextButton(
          onPressed: () => setState(() {
            history = showHistory;
            page = 1;
          }),
          child: Text(label),
        ),
      ),
    );
    final listing = FamilySection(
      title: 'Reports & history',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            children: [
              tab('Available reports ($total)', false),
              tab('Report history', true),
            ],
          ),
          const Divider(height: 1),
          const SizedBox(height: 14),
          if (reports.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
              child: Column(
                children: [
                  const CircleAvatar(
                    radius: 42,
                    backgroundColor: Color(0xFFE4EFFC),
                    child: Icon(
                      Icons.folder_copy_outlined,
                      color: blue,
                      size: 44,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    total == 0
                        ? 'No reports published yet'
                        : 'No reports on this page',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    total == 0
                        ? 'Reports released by your madrasa will appear here. You can view and download them once published.'
                        : 'Refresh to see the current list of published reports.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh reports'),
                  ),
                ],
              ),
            )
          else if (history)
            LayoutBuilder(
              builder: (context, box) =>
                  box.maxWidth < 750 * MediaQuery.textScalerOf(context).scale(1)
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final row in reports) ...[
                          Text(
                            'Published ${shortDate(row['publishedOn'] ?? row['createdAt'])}',
                            style: const TextStyle(color: muted),
                          ),
                          Text(
                            reportLabel(row),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            recordText(
                              recordMap(row['snapshot'])['className'],
                              'Class not recorded',
                            ),
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              TextButton.icon(
                                onPressed: () => preview(row),
                                icon: const Icon(Icons.visibility_outlined),
                                label: const Text('View report'),
                              ),
                              pdf(row),
                            ],
                          ),
                          const Divider(),
                        ],
                      ],
                    )
                  : historyTable(reports),
            )
          else
            available(reports),
          if (total > 20 || page > 1) pager(total),
          const Divider(),
          const Row(
            children: [
              Icon(Icons.lock_outline, color: muted, size: 19),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Only school-published reports are visible to parents.',
                  style: TextStyle(color: muted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    Widget explanation(
      String title,
      String hint,
      IconData icon,
      Color accent,
    ) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: accent.withValues(alpha: .1),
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
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(hint, style: const TextStyle(color: muted)),
              ],
            ),
          ),
        ],
      ),
    );
    final about = FamilySection(
      title: 'About your reports',
      child: Column(
        children: [
          explanation(
            'Published by your school',
            'Teacher drafts and reports under review stay private.',
            Icons.school_outlined,
            const Color(0xFF6941A5),
          ),
          const Divider(height: 1),
          explanation(
            'Records at the time of issue',
            'Each report keeps the information reviewed when it was published.',
            Icons.event_note_outlined,
            forest,
          ),
          const Divider(height: 1),
          explanation(
            'Need a correction?',
            'Contact your school to request a review.',
            Icons.support_agent,
            blue,
          ),
          const SizedBox(height: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              color: gold.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: explanation(
              'Withdrawn reports',
              'Withdrawn reports cannot be downloaded. Copies already downloaded cannot be recalled.',
              Icons.file_present_outlined,
              gold,
            ),
          ),
        ],
      ),
    );
    final cards = <Widget>[
      DashboardMetric(
        label: 'Published reports',
        value: '$total',
        note: 'Available for this child',
        icon: Icons.description_outlined,
        accent: blue,
        dense: true,
        labelFirst: true,
      ),
      DashboardMetric(
        label: 'Latest report',
        value: latest == null ? '\u2014' : shortDate(latest),
        note: total == 0 ? 'No report published' : 'Most recent publication',
        icon: Icons.calendar_month_outlined,
        accent: forest,
        dense: true,
        labelFirst: true,
      ),
      Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => showFamilyOfficeDialog(
            context,
            FamilyOfficeReason.reports,
            submit: widget.submit,
            studentId: widget.childId,
          ),
          borderRadius: BorderRadius.circular(14),
          child: const DashboardMetric(
            label: 'Need a report?',
            value: 'Contact school →',
            note: 'Ask about reports or corrections',
            icon: Icons.headset_mic_outlined,
            accent: gold,
            dense: true,
            labelFirst: true,
          ),
        ),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth >= 820
                ? 3
                : box.maxWidth >= 510
                ? 2
                : 1;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final card in cards)
                  SizedBox(
                    width: (box.maxWidth - 14 * (columns - 1)) / columns,
                    child: card,
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, box) => box.maxWidth >= 900
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: listing),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: about),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [listing, const SizedBox(height: 16), about],
                ),
        ),
        if (widget.onOpen != null) ...[
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, box) => Wrap(
              spacing: 14,
              runSpacing: 10,
              children: [
                for (final action in [
                  (8, 'Academic Progress', Icons.bar_chart_outlined),
                  (7, 'Messages', Icons.chat_bubble_outline),
                ])
                  SizedBox(
                    width: box.maxWidth >= 520
                        ? (box.maxWidth - 14) / 2
                        : box.maxWidth,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => widget.onOpen!(action.$1),
                      icon: Icon(action.$3),
                      label: Text(action.$2),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget available(List<Map<String, dynamic>> reports) => LayoutBuilder(
    builder: (context, size) => Wrap(
      spacing: 16,
      runSpacing: 16,
      children: [
        for (final r in widget.learnerMode ? reports.take(4) : reports)
          SizedBox(
            width: size.maxWidth >= 1000
                ? (size.maxWidth - 48) / 4
                : size.maxWidth >= 580
                ? (size.maxWidth - 16) / 2
                : size.maxWidth,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                border: Border.all(color: line),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.description_outlined, color: blue, size: 38),
                  const SizedBox(height: 12),
                  Text(
                    recordText(
                      recordMap(recordMap(r['snapshot'])['period'])['name'],
                    ),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (!widget.learnerMode)
                    Text(
                      recordText(
                        recordMap(
                          recordMap(r['snapshot'])['student'],
                        )['fullName'],
                        'Selected child',
                      ),
                    ),
                  Text(
                    'Published ${shortDate(r['publishedOn'] ?? r['createdAt'])}',
                    style: const TextStyle(color: muted),
                  ),
                  const SizedBox(height: 14),
                  TextButton.icon(
                    onPressed: () => preview(r),
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('View report'),
                  ),
                  pdf(r),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget historyTable(List<Map<String, dynamic>> reports) => RecordTable(
    minWidth: 750,
    columns: const [
      'Reporting period',
      'Class',
      'Date issued',
      'Status',
      'Actions',
    ],
    rows: [
      for (final r in reports)
        DataRow(
          cells: [
            DataCell(
              Text(
                recordText(
                  recordMap(recordMap(r['snapshot'])['period'])['name'],
                ),
              ),
            ),
            DataCell(Text(recordText(recordMap(r['snapshot'])['className']))),
            DataCell(Text(shortDate(r['publishedOn'] ?? r['createdAt']))),
            const DataCell(TeacherTag('Published', color: forest)),
            DataCell(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => preview(r),
                    child: const Text('View'),
                  ),
                  pdf(r),
                ],
              ),
            ),
          ],
        ),
    ],
  );

  Widget pager(int total) => Row(
    children: [
      Expanded(
        child: Text(
          '$total published reports | Page $page',
          style: const TextStyle(color: muted),
        ),
      ),
      IconButton(
        tooltip: 'Previous reports',
        onPressed: page > 1 ? () => setState(() => page--) : null,
        icon: const Icon(Icons.chevron_left),
      ),
      IconButton(
        tooltip: 'Next reports',
        onPressed: page * 20 < total ? () => setState(() => page++) : null,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}
