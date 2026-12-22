import 'design_tokens.dart';
import 'package:flutter/material.dart';
import 'admin_forms.dart';
import 'api_client.dart';
import 'assessments_page.dart' show assessmentStates;
import 'dashboard_components.dart';
import 'foundation_ui.dart';
import 'learning_record_links.dart';
import 'report_preview.dart';
import 'section_heading_band.dart';
import 'teacher_ui.dart';

class StudentReportsPage extends StatefulWidget {
  const StudentReportsPage({
    super.key,
    required this.load,
    required this.submit,
    required this.admin,
    this.refreshToken = 0,
    this.initialClassId,
    this.onClassChanged,
    this.onOpenRecord,
  });
  final PageLoader load;
  final PageSubmitter submit;
  final bool admin;
  final int refreshToken;
  final String? initialClassId;
  final ValueChanged<String>? onClassChanged;
  final OpenLearningRecord? onOpenRecord;
  @override
  State<StudentReportsPage> createState() => _StudentReportsPageState();
}

class _StudentReportsPageState extends State<StudentReportsPage> {
  String periodId = '', status = '';
  late String classId = widget.initialClassId ?? '';

  bool get hasFilters =>
      periodId.isNotEmpty || classId.isNotEmpty || status.isNotEmpty;

  void clearFilters() {
    final hadClass = classId.isNotEmpty;
    setState(() {
      periodId = '';
      classId = '';
      status = '';
      page = 1;
    });
    if (hadClass) widget.onClassChanged?.call('');
  }

  void changeClass(String id) {
    setState(() {
      classId = id;
      page = 1;
    });
    widget.onClassChanged?.call(id);
  }

  @override
  void didUpdateWidget(covariant StudentReportsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialClassId != widget.initialClassId &&
        classId != (widget.initialClassId ?? '')) {
      classId = widget.initialClassId ?? '';
      page = 1;
    }
  }

  int page = 1, refresh = 0;
  bool opening = false;
  bool filtersExpanded = false;
  Future<void> open(String id) async {
    if (opening) return;
    setState(() => opening = true);
    try {
      final row = recordMap(await widget.load('/api/student-reports/$id'));
      if (!mounted) return;
      var attemptedWrite = false;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => StudentReportEditor(
          initial: row,
          load: widget.load,
          submit: (path, body) {
            attemptedWrite = true;
            return widget.submit(path, body);
          },
          admin: widget.admin,
        ),
      );
      if (mounted && (attemptedWrite || widget.admin))
        setState(() => refresh++);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Report unavailable. Refresh and try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  Future<void> period() async {
    final clientId = submissionId();
    final saved = await showAdminForm(
      context,
      title: 'New reporting period',
      note:
          'Use a month, term or year. Dates are fixed once created to protect report history. Reports can be published only after the end date.',
      fields: const [
        AdminField('name', 'Period name'),
        AdminField('startsOn', 'Start date', kind: 'date'),
        AdminField('endsOn', 'End date', kind: 'date'),
      ],
      onSave: (body) async {
        final from = DateTime.parse('${body['startsOn']}'),
            to = DateTime.parse('${body['endsOn']}');
        if (to.isBefore(from) || to.difference(from).inDays > 366) {
          throw const ApiException(
            'Choose a valid period of up to one year.',
            422,
          );
        }
        await widget.submit('/api/student-reports/periods', {
          ...body,
          'clientId': clientId,
        });
      },
    );
    if (saved && mounted) setState(() => refresh++);
  }

  Future<void> prepare(
    Map<String, String> classes,
    Map<String, String> periods,
  ) async {
    if (opening) return;
    setState(() => opening = true);
    var selectedClass = classId, selectedPeriod = periodId;
    String? created, preparedClass;
    try {
      if (!classes.containsKey(selectedClass) ||
          !periods.containsKey(selectedPeriod)) {
        final confirmed = await showAdminForm(
          context,
          title: 'Prepare student report',
          saveLabel: 'Choose learner',
          note:
              'Choose the class and reporting period for this learner report.',
          fields: [
            AdminField(
              'classId',
              'Class',
              options: classes,
              initial: classes.containsKey(selectedClass)
                  ? selectedClass
                  : null,
            ),
            AdminField(
              'periodId',
              'Reporting period',
              options: periods,
              initial: periods.containsKey(selectedPeriod)
                  ? selectedPeriod
                  : null,
            ),
          ],
          onSave: (body) async {
            selectedClass = body['classId'] as String;
            selectedPeriod = body['periodId'] as String;
          },
        );
        if (!confirmed || !mounted) return;
      }
      final roster = recordList(
        await widget.load('/api/student-reports/roster?classId=$selectedClass'),
      );
      if (!mounted) return;
      if (roster.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No active learners in ${classes[selectedClass]}.'),
          ),
        );
        return;
      }
      final saved = await showAdminForm(
        context,
        title: 'Select learner',
        saveLabel: 'Prepare report',
        note:
            '${classes[selectedClass]} | ${periods[selectedPeriod]}\nAn existing report for this learner and period will open instead of creating a duplicate.',
        fields: [
          AdminField(
            'studentId',
            'Learner',
            optionsSearchLabel: 'Search name or student number',
            options: {
              for (final s in roster)
                '${s['id']}': '${s['fullName']} (${s['admissionNo']})',
            },
          ),
        ],
        onSave: (body) async {
          final row = recordMap(
            await widget.submit('/api/student-reports', {
              ...body,
              'periodId': selectedPeriod,
            }),
          );
          created = '${row['id']}';
          preparedClass = '${row['classId'] ?? selectedClass}';
        },
      );
      if (saved && mounted) {
        setState(() {
          classId = preparedClass ?? classId;
          periodId = selectedPeriod;
          status = '';
          refresh++;
          page = 1;
        });
        widget.onClassChanged?.call(classId);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Learners unavailable. Check the class and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => opening = false);
    }
    if (mounted && created != null) await open(created!);
  }

  Widget filter(
    String label,
    String value,
    Map<String, String> values,
    ValueChanged<String> changed,
  ) => SizedBox(
    width: 230,
    child: DropdownButtonFormField<String>(
      key: ValueKey('$label-$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        DropdownMenuItem(value: '', child: Text('All ${label.toLowerCase()}')),
        for (final e in values.entries)
          DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: opening
          ? null
          : (v) => setState(() {
              changed(v ?? '');
              page = 1;
            }),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final content = _reportContent();
    if (widget.admin) return content;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const WorkspacePageTitle('Reports'),
        content,
      ],
    );
  }

  Widget _reportContent() => TeacherData(
    load: widget.load,
    path: '/api/student-reports/options',
    refreshToken: refresh + widget.refreshToken,
    builder: (raw) {
      final options = recordMap(raw);
      final classes = recordList(options['classes']);
      if (!learningClassAvailable(classes, classId)) {
        return UnavailableLearningClass(onClear: () => changeClass(''));
      }
      final canPrepare =
          classes.isNotEmpty && recordList(options['periods']).isNotEmpty;
      final periodsById = {
        for (final p in recordList(options['periods']))
          '${p['id']}': '${p['name']}',
      };
      final classesById = {
        for (final c in classes) '${c['id']}': '${c['name']}',
      };
      final fields = Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (widget.admin)
            FilledButton.icon(
              onPressed: opening ? null : period,
              icon: const Icon(Icons.add),
              label: const Text('New reporting period'),
            ),
          filter('Periods', periodId, periodsById, (v) => periodId = v),
          filter('Classes', classId, classesById, (v) {
            classId = v;
            widget.onClassChanged?.call(v);
          }),
          filter('Statuses', status, assessmentStates, (v) => status = v),
        ],
      );
      final controls = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (classId.isNotEmpty && widget.onOpenRecord != null)
            LearningRecordLinks(
              classId: classId,
              className: recordText(
                classes.firstWhere((c) => '${c['id']}' == classId)['name'],
              ),
              current: LearningRecordPage.reports,
              admin: widget.admin,
              onOpen: opening ? null : widget.onOpenRecord,
            ),
          if (widget.admin) ...[
            const TeacherNotice(
              'Set reporting periods, review each report, then publish. Retraction preserves the old snapshot but removes parent access.',
            ),
            const SizedBox(height: 18),
          ],
          if (!widget.admin)
            SectionHeadingBand(
              'Report filters',
              action: FilledButton.icon(
                onPressed: opening || !canPrepare
                    ? null
                    : () => prepare(classesById, periodsById),
                icon: const Icon(Icons.add),
                label: const Text('Prepare report'),
              ),
            ),
          if (widget.admin)
            fields
          else
            LayoutBuilder(
              builder: (context, bounds) {
                if (bounds.maxWidth >= 600) return fields;
                final applied = [
                  if (periodId.isNotEmpty) periodsById[periodId] ?? periodId,
                  if (classId.isNotEmpty) classesById[classId] ?? classId,
                  if (status.isNotEmpty) assessmentStates[status] ?? status,
                ];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      expanded: filtersExpanded,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            setState(() => filtersExpanded = !filtersExpanded),
                        icon: const Icon(Icons.tune),
                        label: Text(
                          filtersExpanded ? 'Hide filters' : 'Show filters',
                        ),
                      ),
                    ),
                    if (filtersExpanded) ...[
                      const SizedBox(height: 12),
                      fields,
                    ] else if (applied.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Filtered by: ${applied.join(' / ')}'),
                    ],
                  ],
                );
              },
            ),
          if (!widget.admin && classes.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: TeacherNotice(
                'No classes are available. Ask the school office to assign your teaching classes before preparing reports.',
              ),
            ),
          if (recordList(options['periods']).isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: TeacherNotice(
                'No reporting periods yet. An administrator must set a period before teachers can prepare reports.',
              ),
            ),
          const SizedBox(height: 20),
        ],
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.admin) controls,
          TeacherData(
            key: ValueKey('$periodId-$classId-$status-$page'),
            load: widget.load,
            path:
                '/api/student-reports?page=$page${periodId.isEmpty ? '' : '&periodId=$periodId'}${classId.isEmpty ? '' : '&classId=$classId'}${status.isEmpty ? '' : '&status=$status'}',
            refreshToken: refresh + widget.refreshToken,
            pendingControls: widget.admin ? null : controls,
            builder: (raw) {
              final data = recordMap(raw), rows = recordList(data['items']);
              final total = recordNumber(
                recordMap(data['meta'])['totalItems'],
              ).toInt();
              final counts = {
                for (final s in recordList(data['stats']))
                  '${s['status']}': s['_count'],
              };
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ReportSummary(
                    key: const ValueKey('report-summary'),
                    teacher: !widget.admin,
                    metrics: [
                      DashboardMetric(
                        label: 'Student reports',
                        value: '$total',
                        icon: Icons.description_outlined,
                        accent: blue,
                        note: 'Matching your filters',
                        dense: true,
                      ),
                      DashboardMetric(
                        label: 'Drafts',
                        value: '${counts['DRAFT'] ?? 0}',
                        icon: Icons.edit_note,
                        accent: gold,
                        note: 'Teacher preparation',
                        dense: true,
                      ),
                      DashboardMetric(
                        label: 'Awaiting review',
                        value: '${counts['SUBMITTED'] ?? 0}',
                        icon: Icons.fact_check_outlined,
                        accent: forest,
                        note: 'Administrator review',
                        dense: true,
                      ),
                      DashboardMetric(
                        label: 'Published',
                        value: '${counts['PUBLISHED'] ?? 0}',
                        icon: Icons.verified_outlined,
                        accent: blue,
                        note: 'Open to verify source status',
                        dense: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (!widget.admin) controls,
                  SurfacePanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.admin)
                          const PanelHeading(
                            'Report review queue',
                            subtitle:
                                'Review the full parent report before submission or publication.',
                          )
                        else
                          const SectionHeadingBand(
                            'My class reports',
                            subtitle:
                                'Choose Preview to read a report or continue a draft.',
                          ),
                        if (rows.isEmpty) ...[
                          EmptyRecords(
                            widget.admin
                                ? 'No reports match these filters.'
                                : page > 1
                                ? 'No reports on this page. Go back to the previous page.'
                                : hasFilters
                                ? 'No reports match these filters.'
                                : canPrepare
                                ? 'No reports yet. Choose Prepare report to start a draft.'
                                : 'No reports yet for your assigned classes.',
                          ),
                          if (!widget.admin && hasFilters)
                            Center(
                              child: OutlinedButton.icon(
                                onPressed: opening ? null : clearFilters,
                                icon: const Icon(Icons.filter_alt_off_outlined),
                                label: const Text('Clear filters'),
                              ),
                            ),
                        ] else
                          _ReportDirectory(
                            rows: rows,
                            teacher: !widget.admin,
                            onOpen: opening ? null : open,
                          ),
                        if (widget.admin || rows.isNotEmpty || page > 1) ...[
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '$total reports | Page $page',
                                  style: const TextStyle(color: muted),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Previous reports',
                                onPressed: page > 1 && !opening
                                    ? () => setState(() => page--)
                                    : null,
                                icon: const Icon(Icons.chevron_left),
                              ),
                              IconButton(
                                tooltip: 'Next reports',
                                onPressed: page * 20 < total && !opening
                                    ? () => setState(() => page++)
                                    : null,
                                icon: const Icon(Icons.chevron_right),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!widget.admin) ...[
                    const SizedBox(height: 16),
                    const TeacherNotice(
                      'Prepare a learning report for each learner. Save parent-facing feedback and refresh source records before submitting. Parents see only published reports.',
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      );
    },
  );
}

class _ReportSummary extends StatelessWidget {
  const _ReportSummary({
    super.key,
    required this.teacher,
    required this.metrics,
  });

  final bool teacher;
  final List<DashboardMetric> metrics;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      if (!teacher || bounds.maxWidth >= 600) {
        return MetricRow(children: metrics);
      }
      const gap = 10.0;
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final half = (bounds.maxWidth - gap) / 2;
      final width = half >= 128 * scale ? half : bounds.maxWidth;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final metric in metrics)
            SizedBox(
              width: width,
              child: Semantics(
                label: '${metric.label}: ${metric.value}. ${metric.note ?? ''}',
                excludeSemantics: true,
                child: Tooltip(
                  message: metric.note ?? metric.label,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration:
                        AfaqDesign.panelDecoration(
                          accent: metric.accent,
                        ).copyWith(
                          gradient: AfaqDesign.cardGradient(metric.accent),
                        ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(metric.icon, color: metric.accent, size: 22),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                metric.value,
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      color: ink,
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          metric.label,
                          style: const TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _ReportDirectory extends StatelessWidget {
  const _ReportDirectory({
    required this.rows,
    required this.teacher,
    required this.onOpen,
  });
  final List<Map<String, dynamic>> rows;
  final bool teacher;
  final ValueChanged<String>? onOpen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final compact =
          teacher &&
          bounds.maxWidth <
              780 * MediaQuery.textScalerOf(context).scale(16) / 16;
      final cards = <Widget>[];
      final tableRows = <DataRow>[];
      for (final r in rows) {
        final student = recordMap(r['student']);
        final identity = StudentIdentity(
          student,
          subtitle: recordText(student['admissionNo']),
        );
        final className = recordText(recordMap(r['class'])['name']);
        final period = recordText(recordMap(r['period'])['name']);
        final status = TeacherTag(
          assessmentStates[r['status']] ?? 'Draft',
          color: r['status'] == 'PUBLISHED' ? forest : gold,
        );
        final preview = OutlinedButton.icon(
          onPressed: onOpen == null ? null : () => onOpen!('${r['id']}'),
          icon: const Icon(
            Icons.visibility_outlined,
            size: AfaqDesign.iconSmall,
          ),
          label: const Text('Preview'),
        );
        if (compact) {
          cards.add(
            Container(
              key: ValueKey('report-card-${r['id']}'),
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xfff8fafd),
                border: Border.all(color: line),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  identity,
                  const SizedBox(height: 10),
                  Text('Class: $className'),
                  const SizedBox(height: 4),
                  Text('Period: $period'),
                  const Divider(height: 24),
                  OverflowBar(
                    alignment: MainAxisAlignment.spaceBetween,
                    overflowAlignment: OverflowBarAlignment.start,
                    spacing: 8,
                    overflowSpacing: 8,
                    children: [status, preview],
                  ),
                ],
              ),
            ),
          );
        } else {
          tableRows.add(
            DataRow(
              cells: [
                DataCell(identity),
                DataCell(Text(className)),
                DataCell(Text(period)),
                DataCell(status),
                DataCell(preview),
              ],
            ),
          );
        }
      }
      return compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: cards,
            )
          : RecordTable(
              minWidth: 780,
              columns: const [
                'Student',
                'Class',
                'Period',
                'Report status',
                'Actions',
              ],
              rows: tableRows,
            );
    },
  );
}

class StudentReportEditor extends StatefulWidget {
  const StudentReportEditor({
    super.key,
    required this.initial,
    required this.load,
    required this.submit,
    required this.admin,
  });
  final Map<String, dynamic> initial;
  final PageLoader load;
  final PageSubmitter submit;
  final bool admin;
  @override
  State<StudentReportEditor> createState() => _StudentReportEditorState();
}

class _StudentReportEditorState extends State<StudentReportEditor> {
  late Map<String, dynamic> row = widget.initial;
  late final feedback = TextEditingController(
    text: recordText(row['feedback'], ''),
  );
  bool busy = false, dirty = false, closing = false;
  String? error, notice;
  bool get editable => !widget.admin && row['status'] == 'DRAFT';
  @override
  void dispose() {
    feedback.dispose();
    super.dispose();
  }

  Future<void> close() async {
    if (busy || closing) return;
    closing = true;
    if (dirty) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Discard unsaved feedback?'),
          content: const Text(
            'If a save was not confirmed, reopen the report to check its latest state.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep editing'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Discard changes'),
            ),
          ],
        ),
      );
      if (discard != true) {
        closing = false;
        return;
      }
    }
    if (mounted) {
      setState(() => dirty = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
    }
  }

  Future<void> mutate(String path, Map<String, dynamic> body) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      final saved = recordMap(
        await widget.submit('/api/student-reports/${row['id']}/$path', {
          'revision': row['revision'],
          ...body,
        }),
      );
      if (mounted) {
        setState(() {
          row = saved;
          dirty = false;
          notice = 'Saved to the school server.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is ApiException && e.statusCode == 409
              ? 'The report or source records changed. Your feedback is still here. Reopen the report; a submitted report must be returned to the teacher for refresh.'
              : e is ApiException && e.statusCode == 422
              ? e.message
              : 'Save not confirmed. Your feedback is retained. Retry or reopen to verify.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> transition(String action) async {
    if (busy || dirty) return;
    String? reason;
    if (action == 'return' || action == 'retract') {
      final ok = await showAdminForm(
        context,
        title: action == 'return' ? 'Return report' : 'Retract report',
        saveLabel: 'Continue',
        fields: const [AdminField('reason', 'Reason')],
        note:
            'The reason is audited. Prior publications remain in school history.',
        onSave: (v) async {
          reason = '${v['reason']}'.trim();
          if (reason!.length < 3 || reason!.length > 500) {
            throw const ApiException('Use 3 to 500 characters.', 422);
          }
        },
      );
      if (!ok || !mounted) return;
    } else {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(
            action == 'publish'
                ? 'Publish this report?'
                : 'Submit report for review?',
          ),
          content: Text(
            action == 'publish'
                ? 'Verified parents of this child will be able to view and download this snapshot.'
                : 'The saved report will be locked for administrator review. Parents cannot see it yet.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    await mutate('transition', {
      'action': action,
      if (reason != null) 'reason': reason,
    });
  }

  @override
  Widget build(BuildContext context) {
    final published = row['status'] == 'PUBLISHED';
    final releases = recordList(row['releases']);
    final snapshot = recordMap(
      published && releases.isNotEmpty
          ? releases.first['snapshot']
          : row['draft'],
    );
    final compact = !widget.admin && MediaQuery.sizeOf(context).width < 600;
    final body = Padding(
      padding: EdgeInsets.all(compact ? 14 : 20),
      child: Column(
        mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Parent report preview',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Close report',
                onPressed: busy ? null : close,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          Text(
            assessmentStates[row['status']] ?? 'Draft',
            style: const TextStyle(color: muted),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(
              primary: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (row['sourcesCurrent'] == false)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TeacherNotice(
                        published
                            ? 'A source assessment was retracted. This report is hidden from parents. Retract this report, then refresh and review a corrected draft.'
                            : 'Source records have changed. Save and refresh the draft before submitting. Admins should return submitted reports to the teacher.',
                        warning: true,
                      ),
                    ),
                  if (row['reviewNote'] != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TeacherNotice('Review note: ${row['reviewNote']}'),
                    ),
                  LearningReportPreview(
                    snapshot: snapshot,
                    published: published,
                  ),
                  if (editable) ...[
                    const SizedBox(height: 18),
                    const SectionHeadingBand('Finish the draft'),
                    TextField(
                      controller: feedback,
                      enabled: !busy,
                      minLines: 3,
                      maxLines: 6,
                      maxLength: 2000,
                      decoration: const InputDecoration(
                        labelText: 'Parent-facing teacher feedback',
                        hintText: 'Describe progress and useful next steps.',
                      ),
                      onChanged: (_) => setState(() => dirty = true),
                    ),
                  ],
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: TeacherNotice(error!, warning: true),
                    ),
                  if (notice != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        notice!,
                        style: const TextStyle(color: forest),
                      ),
                    ),
                  if (compact) ...[
                    const SizedBox(height: 14),
                    reportActions(published),
                  ],
                ],
              ),
            ),
          ),
          if (!compact) ...[
            const SizedBox(height: 14),
            reportActions(published),
          ],
        ],
      ),
    );
    return PopScope(
      canPop: !dirty && !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: compact
          ? Dialog.fullscreen(
              backgroundColor: Colors.white,
              child: SafeArea(child: body),
            )
          : Dialog(
              backgroundColor: Colors.white,
              insetPadding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 1100,
                  maxHeight: 900,
                ),
                child: body,
              ),
            ),
    );
  }

  Widget reportActions(bool published) => Wrap(
    spacing: 10,
    runSpacing: 10,
    alignment: WrapAlignment.end,
    children: [
      ReportPdfButton(
        load: widget.load,
        path: '/api/student-reports/${row['id']}/pdf',
        enabled: !busy && !dirty && row['sourcesCurrent'] == true,
      ),
      if (editable) ...[
        OutlinedButton(
          onPressed: busy
              ? null
              : () => mutate('draft', {'feedback': feedback.text.trim()}),
          child: const Text('Save & refresh draft'),
        ),
        FilledButton(
          onPressed: busy || dirty || row['sourcesCurrent'] != true
              ? null
              : () => transition('submit'),
          child: const Text('Submit for review'),
        ),
      ],
      if (widget.admin && row['status'] == 'SUBMITTED') ...[
        OutlinedButton(
          onPressed: busy ? null : () => transition('return'),
          child: const Text('Return for corrections'),
        ),
        FilledButton(
          onPressed: busy || row['sourcesCurrent'] != true
              ? null
              : () => transition('publish'),
          child: const Text('Publish report'),
        ),
      ],
      if (widget.admin && published)
        OutlinedButton(
          onPressed: busy ? null : () => transition('retract'),
          child: const Text('Retract publication'),
        ),
    ],
  );
}
