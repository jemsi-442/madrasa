import 'package:flutter/material.dart';
import 'admin_forms.dart';
import 'api_client.dart';
import 'dashboard_components.dart';
import 'foundation_ui.dart';
import 'learning_record_links.dart';
import 'section_heading_band.dart';
import 'teacher_ui.dart';

const assessmentStates = {
  'DRAFT': 'Draft',
  'SUBMITTED': 'Awaiting review',
  'PUBLISHED': 'Published',
};

class AssessmentsPage extends StatefulWidget {
  const AssessmentsPage({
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
  State<AssessmentsPage> createState() => _AssessmentsPageState();
}

class _AssessmentsPageState extends State<AssessmentsPage> {
  int page = 1, refresh = 0;
  String status = '';
  late String classId = widget.initialClassId ?? '';

  void changeClass(String id) {
    setState(() {
      classId = id;
      page = 1;
    });
    widget.onClassChanged?.call(id);
  }

  @override
  void didUpdateWidget(covariant AssessmentsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialClassId != widget.initialClassId &&
        classId != (widget.initialClassId ?? '')) {
      classId = widget.initialClassId ?? '';
      page = 1;
    }
  }

  bool opening = false;
  Future<void> open(String id) async {
    if (opening) return;
    setState(() => opening = true);
    try {
      final row = recordMap(await widget.load('/api/assessments/$id'));
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AssessmentEditor(
          initial: row,
          submit: widget.submit,
          admin: widget.admin,
        ),
      );
      if (mounted) setState(() => refresh++);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Assessment unavailable. Refresh and try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  Future<void> create(Map<String, dynamic> options) async {
    final clientId = submissionId();
    String? created, savedClass;
    final saved = await showAdminForm(
      context,
      title: 'New assessment',
      note:
          'Choose an approved school subject. The current active class roster is saved with this assessment. Scores stay private until reviewed.',
      fields: [
        AdminField(
          'classId',
          'Class',
          initial: classId.isEmpty ? null : classId,
          options: {
            for (final r in recordList(options['classes']))
              '${r['id']}': recordText(r['name']),
          },
        ),
        AdminField(
          'subjectId',
          'Subject',
          options: {
            for (final r in recordList(options['subjects']))
              '${r['id']}': recordText(r['name']),
          },
        ),
        const AdminField('title', 'Assessment title'),
        AdminField(
          'assessedOn',
          'Assessment date',
          kind: 'date',
          initial: DateTime.now().toIso8601String().substring(0, 10),
        ),
        const AdminField(
          'maxScore',
          'Maximum score',
          kind: 'integer',
          initial: '10',
        ),
      ],
      onSave: (body) async {
        final max = int.tryParse('${body['maxScore']}');
        if (max == null || max < 1 || max > 1000) {
          throw const ApiException('Maximum score must be 1 to 1000', 422);
        }
        final response = recordMap(
          await widget.submit('/api/assessments', {
            ...body,
            'clientId': clientId,
            'maxScore': max,
          }),
        );
        created = '${response['id']}';
        savedClass = '${response['classId'] ?? body['classId']}';
      },
    );
    if (saved && mounted) {
      setState(() {
        classId = savedClass ?? classId;
        status = '';
        page = 1;
        refresh++;
      });
      widget.onClassChanged?.call(classId);
      if (created != null) await open(created!);
    }
  }

  @override
  Widget build(BuildContext context) => TeacherData(
    load: widget.load,
    path: '/api/assessments/options',
    refreshToken: widget.refreshToken,
    builder: (raw) {
      final options = recordMap(raw);
      final classes = recordList(options['classes']);
      if (!learningClassAvailable(classes, classId)) {
        return UnavailableLearningClass(onClear: () => changeClass(''));
      }
      final canCreate =
          classes.isNotEmpty && recordList(options['subjects']).isNotEmpty;
      return TeacherData(
        load: widget.load,
        path:
            '/api/assessments?page=$page${classId.isEmpty ? '' : '&classId=$classId'}${status.isEmpty ? '' : '&status=$status'}',
        refreshToken: refresh + widget.refreshToken,
        builder: (raw) {
          final data = recordMap(raw);
          final rows = recordList(data['items']);
          final total = recordMap(data['meta'])['totalItems'] as int? ?? 0;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.admin ? 'Assessment Review' : 'Assessments',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.admin
                    ? 'Review recorded scores and publish results for families.'
                    : 'Create assessments, record scores and submit them for review.',
                style: const TextStyle(color: muted, fontSize: 15, height: 1.5),
              ),
              const SizedBox(height: 22),
              LayoutBuilder(
                builder: (context, bounds) {
                  final columns = bounds.maxWidth >= 1000
                      ? 4
                      : bounds.maxWidth >= 540
                      ? 2
                      : 1;
                  final width =
                      (bounds.maxWidth - (columns - 1) * 14) / columns;
                  return Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: [
                      for (final metric in [
                        TeacherMetric(
                          'Total assessments',
                          '$total',
                          'Matching current filters',
                          Icons.fact_check_outlined,
                          blue,
                        ),
                        TeacherMetric(
                          'Published',
                          '${rows.where((r) => r['status'] == 'PUBLISHED').length}',
                          'On this page',
                          Icons.check_circle_outline,
                          forest,
                        ),
                        TeacherMetric(
                          'Drafts',
                          '${rows.where((r) => r['status'] == 'DRAFT').length}',
                          'On this page',
                          Icons.edit_note,
                          gold,
                        ),
                        TeacherMetric(
                          'Awaiting review',
                          '${rows.where((r) => r['status'] == 'SUBMITTED').length}',
                          'On this page',
                          Icons.schedule,
                          const Color(0xFF7954B3),
                        ),
                      ])
                        SizedBox(width: width, child: metric),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              if (widget.onOpenRecord != null) ...[
                Container(
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: line)),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      for (final entry in [
                        (
                          LearningRecordPage.assessments,
                          'Assessments',
                          Icons.fact_check_outlined,
                        ),
                        (
                          LearningRecordPage.attendance,
                          'Attendance',
                          Icons.event_available_outlined,
                        ),
                        if (!widget.admin)
                          (
                            LearningRecordPage.quran,
                            "Qur'an records",
                            Icons.menu_book_outlined,
                          ),
                        (
                          LearningRecordPage.reports,
                          'Reports',
                          Icons.description_outlined,
                        ),
                      ])
                        Container(
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color:
                                    entry.$1 == LearningRecordPage.assessments
                                    ? gold
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                          ),
                          child: TextButton.icon(
                            key: ValueKey('learning-link-${entry.$1.name}'),
                            onPressed:
                                opening ||
                                    entry.$1 == LearningRecordPage.assessments
                                ? null
                                : () => widget.onOpenRecord!(entry.$1, classId),
                            style: TextButton.styleFrom(
                              disabledForegroundColor: gold,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 18,
                              ),
                            ),
                            icon: Icon(entry.$3),
                            label: Text(entry.$2),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              TeacherNotice(
                widget.admin
                    ? 'Review teacher-recorded marks before publishing. Parents see only their own child\'s published results. Retraction removes parent access while preserving the publication history.'
                    : 'Record scores and parent-facing feedback. Blank means not assessed, never zero. Save your draft, then submit the complete roster for administrator review.',
              ),
              const SizedBox(height: 18),
              if (!widget.admin)
                SectionHeadingBand(
                  'Class and status',
                  action: FilledButton.icon(
                    onPressed: opening || !canCreate
                        ? null
                        : () => create(options),
                    icon: const Icon(Icons.add),
                    label: const Text('New assessment'),
                  ),
                ),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  SizedBox(
                    width: 220,
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('assessment-class-$classId'),
                      initialValue: classId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Class'),
                      items: [
                        DropdownMenuItem(
                          value: '',
                          child: Text(
                            widget.admin ? 'All classes' : 'All my classes',
                          ),
                        ),
                        for (final c in recordList(options['classes']))
                          DropdownMenuItem(
                            value: '${c['id']}',
                            child: Text(recordText(c['name'])),
                          ),
                      ],
                      onChanged: opening ? null : (v) => changeClass(v ?? ''),
                    ),
                  ),
                  SizedBox(
                    width: 220,
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('assessment-status-$status'),
                      initialValue: status,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Status'),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('All statuses'),
                        ),
                        for (final entry in assessmentStates.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      onChanged: opening
                          ? null
                          : (v) => setState(() {
                              status = v ?? '';
                              page = 1;
                            }),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: opening ? null : () => setState(() => refresh++),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              if (!widget.admin && !canCreate)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: TeacherNotice(
                    'A class assignment and an approved school subject are needed before you can create an assessment. Ask the school office to complete this setup.',
                  ),
                ),
              const SizedBox(height: 18),
              SurfacePanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.admin)
                      const PanelHeading(
                        'Assessment review queue',
                        subtitle:
                            'Open an assessment to view its full roster and review status.',
                      )
                    else
                      const SectionHeadingBand(
                        'My assessments',
                        subtitle:
                            'Open an assessment to view its full roster and review status.',
                      ),
                    if (rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 30,
                          horizontal: 12,
                        ),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: const BoxDecoration(
                                color: Color(0xFFEAF3FF),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.assignment_outlined,
                                size: 48,
                                color: blue,
                              ),
                            ),
                            const SizedBox(height: 18),
                            const Text(
                              'No assessments match these filters.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              widget.admin
                                  ? 'Adjust the class or status filter to find results for review.'
                                  : 'Create a new assessment or adjust the class and status filters.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: muted, height: 1.5),
                            ),
                            const SizedBox(height: 20),
                            if (!widget.admin && canCreate)
                              FilledButton.icon(
                                onPressed: opening
                                    ? null
                                    : () => create(options),
                                icon: const Icon(Icons.add),
                                label: const Text('Create assessment'),
                              ),
                            if (classId.isNotEmpty || status.isNotEmpty)
                              TextButton.icon(
                                onPressed: opening
                                    ? null
                                    : () {
                                        setState(() => status = '');
                                        changeClass('');
                                      },
                                icon: const Icon(Icons.filter_alt_off_outlined),
                                label: const Text('Clear filters'),
                              ),
                          ],
                        ),
                      )
                    else
                      LayoutBuilder(
                        builder: (context, bounds) {
                          final scale =
                              MediaQuery.textScalerOf(context).scale(16) / 16;
                          String group(Map<String, dynamic> row) =>
                              '${recordText(recordMap(row['class'])['name'])} / ${recordText(recordMap(row['subject'])['name'])}';
                          Widget badge(Map<String, dynamic> row) => TeacherTag(
                            assessmentStates[row['status']] ?? 'Unknown',
                            color: row['status'] == 'PUBLISHED' ? forest : gold,
                          );
                          Widget openButton(Map<String, dynamic> row) =>
                              OutlinedButton(
                                onPressed: opening
                                    ? null
                                    : () => open('${row['id']}'),
                                child: const Text('Open'),
                              );
                          if (!widget.admin && bounds.maxWidth / scale < 820) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final row in rows)
                                  Container(
                                    key: ValueKey(
                                      'assessment-card-${row['id']}',
                                    ),
                                    margin: const EdgeInsets.only(bottom: 12),
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: const Color(0xfff8fafd),
                                      border: Border.all(color: line),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          recordText(row['title']),
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                color: ink,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(group(row)),
                                        const SizedBox(height: 12),
                                        Wrap(
                                          spacing: 16,
                                          runSpacing: 6,
                                          children: [
                                            Text(shortDate(row['assessedOn'])),
                                            Text(
                                              "Learners: ${recordText(recordMap(row['_count'])['results'], '-')}",
                                            ),
                                          ],
                                        ),
                                        const Divider(height: 24),
                                        SizedBox(
                                          width: double.infinity,
                                          child: OverflowBar(
                                            alignment:
                                                MainAxisAlignment.spaceBetween,
                                            overflowAlignment:
                                                OverflowBarAlignment.start,
                                            spacing: 8,
                                            overflowSpacing: 8,
                                            children: [
                                              badge(row),
                                              openButton(row),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            );
                          }
                          return RecordTable(
                            minWidth: 820,
                            columns: const [
                              'Assessment',
                              'Class / subject',
                              'Date',
                              'Learners',
                              'Status',
                              '',
                            ],
                            rows: [
                              for (final row in rows)
                                DataRow(
                                  cells: [
                                    DataCell(Text(recordText(row['title']))),
                                    DataCell(Text(group(row))),
                                    DataCell(
                                      Text(shortDate(row['assessedOn'])),
                                    ),
                                    DataCell(
                                      Text(
                                        '${recordMap(row['_count'])['results']}',
                                      ),
                                    ),
                                    DataCell(badge(row)),
                                    DataCell(openButton(row)),
                                  ],
                                ),
                            ],
                          );
                        },
                      ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('$total assessments | Page $page'),
                        IconButton(
                          tooltip: 'Previous page',
                          onPressed: page > 1 && !opening
                              ? () => setState(() => page--)
                              : null,
                          icon: const Icon(Icons.chevron_left),
                        ),
                        IconButton(
                          tooltip: 'Next page',
                          onPressed: page * 20 < total && !opening
                              ? () => setState(() => page++)
                              : null,
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

class AssessmentEditor extends StatefulWidget {
  const AssessmentEditor({
    super.key,
    required this.initial,
    required this.submit,
    required this.admin,
  });
  final Map<String, dynamic> initial;
  final PageSubmitter submit;
  final bool admin;
  @override
  State<AssessmentEditor> createState() => _AssessmentEditorState();
}

class _AssessmentEditorState extends State<AssessmentEditor> {
  late Map<String, dynamic> row = widget.initial;
  late final results = recordList(row['results']);
  late final scores = {
    for (final r in results)
      '${r['studentId']}': TextEditingController(
        text: r['score']?.toString() ?? '',
      ),
  };
  late final notes = {
    for (final r in results)
      '${r['studentId']}': TextEditingController(
        text: recordText(r['feedback'], ''),
      ),
  };
  bool dirty = false, busy = false, closing = false;
  String? error, notice;
  bool get editable => !widget.admin && row['status'] == 'DRAFT';
  String? scoreError(String text) {
    if (text.trim().isEmpty) return null;
    final value = int.tryParse(text.trim());
    if (value == null || value < 0 || value > (row['maxScore'] as num)) {
      return 'Use 0 to ${row['maxScore']} (whole numbers).';
    }
    return null;
  }

  @override
  void dispose() {
    for (final c in [...scores.values, ...notes.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> close() async {
    if (busy || closing) return;
    closing = true;
    if (dirty) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Discard unsaved marks?'),
          content: const Text(
            'Your unsaved changes will be lost. If a save was not confirmed, reopen the assessment to check its latest state.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep editing'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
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

  Future<void> save() async {
    if (busy || !editable) return;
    final payload = <Map<String, dynamic>>[];
    for (final r in results) {
      final id = '${r['studentId']}',
          text = scores['${r['studentId']}']!.text.trim();
      final score = text.isEmpty ? null : int.tryParse(text);
      if (scoreError(text) != null) {
        setState(
          () => error =
              'Enter whole-number scores between 0 and ${row['maxScore']}, or leave blank.',
        );
        return;
      }
      payload.add({
        'studentId': id,
        'score': score,
        'feedback': notes[id]!.text.trim(),
      });
    }
    await mutate('results', {'revision': row['revision'], 'results': payload});
  }

  Future<void> mutate(String path, Map<String, dynamic> body) async {
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      final saved = recordMap(
        await widget.submit('/api/assessments/${row['id']}/$path', body),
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
              ? 'The assessment changed or the action already completed. Your entries are still here. Close and reopen to review the current record.'
              : e is ApiException && e.statusCode == 422
              ? 'Check all marks. Every learner needs a score before submission or publication.'
              : 'Save not confirmed. Your entries are retained. Retry or reopen to check server state.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> transition(String action) async {
    if (busy || dirty) return;
    String? reason;
    final needsReason = action == 'return' || action == 'retract';
    if (needsReason) {
      final accepted = await showAdminForm(
        context,
        title: action == 'return'
            ? 'Return for corrections'
            : 'Retract publication',
        fields: const [AdminField('reason', 'Reason')],
        note:
            'The reason is kept in the audit history. Retraction hides results from parents, without deleting the prior publication.',
        onSave: (v) async {
          reason = '${v['reason']}';
          if (reason!.trim().length < 3 || reason!.length > 500) {
            throw const ApiException('Invalid reason', 422);
          }
        },
        saveLabel: 'Continue',
      );
      if (!accepted || !mounted) return;
    } else {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            action == 'publish'
                ? 'Publish these results?'
                : 'Submit for review?',
          ),
          content: Text(
            action == 'publish'
                ? 'Each verified parent will see only their own child\'s marks and feedback. Published marks cannot be edited without retraction.'
                : 'The saved roster will be locked for administrator review. Parents cannot see it yet.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
    }
    await mutate('transition', {
      'revision': row['revision'],
      'action': action,
      if (reason != null) 'reason': reason,
    });
  }

  @override
  Widget build(BuildContext context) {
    final recorded = scores.values
        .where((c) => c.text.trim().isNotEmpty && scoreError(c.text) == null)
        .length;
    final unassessed = scores.values.where((c) => c.text.trim().isEmpty).length;
    final invalid = scores.values
        .where((c) => scoreError(c.text) != null)
        .length;
    return PopScope(
      canPop: !busy && !dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120, maxHeight: 850),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        recordText(row['title']),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close assessment',
                      onPressed: busy ? null : close,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    for (final (icon, label) in [
                      (
                        Icons.groups_outlined,
                        recordText(recordMap(row['class'])['name']),
                      ),
                      (
                        Icons.menu_book_outlined,
                        recordText(recordMap(row['subject'])['name']),
                      ),
                      (
                        Icons.calendar_today_outlined,
                        shortDate(row['assessedOn']),
                      ),
                    ])
                      Chip(
                        avatar: Icon(icon, size: 18, color: blue),
                        label: Text(label),
                        backgroundColor: const Color(0xFFF0F5FC),
                        side: BorderSide.none,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    TeacherTag(
                      assessmentStates[row['status']] ?? 'Draft',
                      color: row['status'] == 'PUBLISHED' ? forest : gold,
                    ),
                    TeacherTag(
                      '$recorded / ${results.length} recorded',
                      color: blue,
                    ),
                    if (unassessed > 0)
                      TeacherTag('$unassessed not assessed', color: muted),
                    if (invalid > 0)
                      TeacherTag('$invalid need correction', color: Colors.red),
                    TeacherTag('Maximum ${row['maxScore']}', color: muted),
                    if (dirty) const TeacherTag('Unsaved changes', color: gold),
                  ],
                ),
                if (row['reviewNote'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: TeacherNotice(
                      'Review note: ${row['reviewNote']}',
                      warning: true,
                    ),
                  ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                if (notice != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(notice!, style: const TextStyle(color: forest)),
                  ),
                const SizedBox(height: 16),
                Flexible(
                  child: SingleChildScrollView(
                    primary: true,
                    child: LayoutBuilder(
                      builder: (context, bounds) {
                        Widget score(Map<String, dynamic> r) => TextField(
                          key: ValueKey('score-${r['studentId']}'),
                          controller: scores['${r['studentId']}'],
                          enabled: !busy,
                          readOnly: !editable,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Score',
                            suffixText: '/ ${row['maxScore']}',
                            errorText: scoreError(
                              scores['${r['studentId']}']!.text,
                            ),
                            errorMaxLines: 3,
                          ),
                          onChanged: (_) => setState(() {
                            dirty = true;
                            notice = null;
                          }),
                        );
                        Widget feedback(Map<String, dynamic> r) => TextField(
                          key: ValueKey('feedback-${r['studentId']}'),
                          controller: notes['${r['studentId']}'],
                          enabled: !busy,
                          readOnly: !editable,
                          maxLength: 500,
                          minLines: 1,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Parent-facing feedback',
                          ),
                          onChanged: (_) => setState(() {
                            dirty = true;
                            notice = null;
                          }),
                        );
                        return Column(
                          children: [
                            if (!widget.admin)
                              const SectionHeadingBand('Scores and feedback'),
                            for (final r in results)
                              Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFD),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: line),
                                ),
                                child: bounds.maxWidth < 650
                                    ? Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          StudentIdentity(
                                            recordMap(r['student']),
                                          ),
                                          const SizedBox(height: 12),
                                          score(r),
                                          const SizedBox(height: 12),
                                          feedback(r),
                                        ],
                                      )
                                    : Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            flex: 3,
                                            child: StudentIdentity(
                                              recordMap(r['student']),
                                            ),
                                          ),
                                          const SizedBox(width: 14),
                                          SizedBox(width: 110, child: score(r)),
                                          const SizedBox(width: 18),
                                          Expanded(flex: 4, child: feedback(r)),
                                        ],
                                      ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  widget.admin
                      ? 'Review the complete roster. Internal student notes are never included.'
                      : 'Feedback entered here will be visible to the parent after publication.',
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    if (editable)
                      FilledButton.icon(
                        onPressed: busy ? null : save,
                        icon: const Icon(Icons.check),
                        label: Text(busy ? 'Saving...' : 'Save draft'),
                      ),
                    if (editable)
                      OutlinedButton(
                        onPressed: busy || dirty
                            ? null
                            : () => transition('submit'),
                        child: const Text('Submit for review'),
                      ),
                    if (widget.admin && row['status'] == 'SUBMITTED') ...[
                      FilledButton(
                        onPressed: busy ? null : () => transition('publish'),
                        child: const Text('Publish results'),
                      ),
                      OutlinedButton(
                        onPressed: busy ? null : () => transition('return'),
                        child: const Text('Return for corrections'),
                      ),
                    ],
                    if (widget.admin && row['status'] == 'PUBLISHED')
                      OutlinedButton(
                        onPressed: busy ? null : () => transition('retract'),
                        child: const Text('Retract publication'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
