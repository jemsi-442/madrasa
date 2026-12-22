import 'package:flutter/material.dart';
import 'api_client.dart' show ApiException;
import 'dashboard_components.dart';
import 'foundation_ui.dart';
import 'teacher_ui.dart';
import 'platform/report_download_stub.dart'
    if (dart.library.js_interop) 'platform/report_download_web.dart'
    as platform;

class ReportPdfButton extends StatefulWidget {
  const ReportPdfButton({
    super.key,
    required this.load,
    required this.path,
    this.enabled = true,
    this.reportLabel,
    this.inlineFeedback = false,
  });
  final PageLoader load;
  final String path;
  final bool enabled;
  final String? reportLabel;
  final bool inlineFeedback;
  @override
  State<ReportPdfButton> createState() => _ReportPdfButtonState();
}

class _ReportPdfButtonState extends State<ReportPdfButton> {
  bool busy = false;
  int revision = 0;
  String? notice;
  bool retryable = false;
  @override
  void didUpdateWidget(covariant ReportPdfButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path || oldWidget.enabled != widget.enabled) {
      revision++;
      busy = false;
      notice = null;
      retryable = false;
    }
  }

  Future<void> download() async {
    if (busy || !widget.enabled) return;
    final ticket = revision;
    final messenger = ScaffoldMessenger.of(context);
    bool current() => mounted && ticket == revision;
    void notify(String message, {bool retry = false}) {
      if (widget.inlineFeedback) {
        setState(() {
          notice = message;
          retryable = retry;
        });
      } else {
        messenger.showSnackBar(
          SnackBar(
            content: Text(message),
            action: retry
                ? SnackBarAction(
                    label: 'Retry',
                    onPressed: () {
                      if (current()) download();
                    },
                  )
                : null,
          ),
        );
      }
    }

    setState(() {
      busy = true;
      notice = null;
      retryable = false;
    });
    try {
      final data = recordMap(await widget.load(widget.path));
      if (!current()) return;
      final name = data['fileName'], contents = data['base64'];
      if (name is! String ||
          name.isEmpty ||
          contents is! String ||
          contents.isEmpty) {
        throw const FormatException('Incomplete PDF response');
      }
      await platform.saveReportPdf(name, contents);
      if (current() && widget.reportLabel != null) {
        notify('Download started: ${widget.reportLabel}');
      }
    } catch (failure) {
      if (current()) {
        final status = failure is ApiException ? failure.statusCode : null;
        final scoped = widget.reportLabel != null;
        final unavailable = const [401, 403, 404, 410].contains(status);
        notify(
          !scoped
              ? 'PDF unavailable. Refresh and check your access before trying again.'
              : unavailable
              ? 'This report is no longer available to this account. Refresh Reports or contact your school.'
              : 'Could not download ${widget.reportLabel}. Check your connection and try again.',
          retry: scoped && !unavailable,
        );
      }
    } finally {
      if (current()) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final button = OutlinedButton.icon(
      onPressed: widget.enabled && !busy && platform.reportDownloadsSupported
          ? download
          : null,
      icon: const Icon(Icons.download_outlined),
      label: Text(
        busy
            ? 'Preparing PDF...'
            : platform.reportDownloadsSupported
            ? (retryable ? 'Retry download' : 'Download PDF')
            : 'PDF: use web portal',
      ),
    );
    if (notice == null) return button;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Semantics(liveRegion: true, child: Text(notice!)),
        button,
      ],
    );
  }
}

class LearningReportPreview extends StatelessWidget {
  const LearningReportPreview({
    super.key,
    required this.snapshot,
    this.published = false,
  });
  final Map<String, dynamic> snapshot;
  final bool published;
  @override
  Widget build(BuildContext context) {
    final student = recordMap(snapshot['student']),
        period = recordMap(snapshot['period']);
    final attendance = recordMap(snapshot['attendance']),
        quran = recordMap(snapshot['quran']);
    final marks = recordList(snapshot['assessments']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.school_outlined, color: gold, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                recordText(snapshot['school']),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TeacherTag(
              published ? 'Published' : 'Draft',
              color: published ? forest : gold,
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Student Learning Report',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          '${student['fullName']} | ${snapshot['className']}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        Text(
          '${period['name']} | ${period['startsOn']} to ${period['endsOn']}',
          style: const TextStyle(color: muted),
        ),
        Text(
          'Prepared by ${snapshot['teacher']}',
          style: const TextStyle(color: muted),
        ),
        const SizedBox(height: 22),
        MetricRow(
          children: [
            DashboardMetric(
              label: 'Published assessments',
              value: '${marks.length}',
              icon: Icons.fact_check_outlined,
              accent: blue,
              note: 'This class and period',
              dense: true,
            ),
            DashboardMetric(
              label: 'Attendance',
              value: attendance['rate'] == null
                  ? 'No records'
                  : '${attendance['rate']}%',
              icon: Icons.calendar_month_outlined,
              accent: forest,
              note: '${attendance['recorded']} recorded days',
              dense: true,
            ),
            DashboardMetric(
              label: "Qur'an memorised",
              value: '${quran['memorisedAyahs']}',
              icon: Icons.menu_book_outlined,
              accent: gold,
              note: 'Unique independent ayahs',
              dense: true,
            ),
            DashboardMetric(
              label: 'Learning sessions',
              value: '${quran['sessions']}',
              icon: Icons.history_outlined,
              accent: blue,
              note: 'Recorded in this period',
              dense: true,
            ),
          ],
        ),
        const SizedBox(height: 22),
        const PanelHeading(
          'Assessment results',
          subtitle: 'Published marks, not a weighted term grade or class rank.',
        ),
        if (marks.isEmpty)
          const EmptyRecords('No published assessments for this period.')
        else
          _ReportAssessmentResults(marks),
        const SizedBox(height: 20),
        const PanelHeading('Attendance & learning'),
        Text(
          'Present: ${attendance['present']} | Late: ${attendance['late']} | Absent: ${attendance['absent']} | Excused: ${attendance['excused']}',
        ),
        const SizedBox(height: 8),
        Text(
          'Reading sessions: ${quran['reading']} | Revision: ${quran['revision']} | Tajweed: ${quran['tajweed']}',
        ),
        const SizedBox(height: 20),
        const PanelHeading('Teacher feedback'),
        SelectableText(recordText(snapshot['feedback'], 'Not yet provided.')),
        const SizedBox(height: 20),
        TeacherNotice(recordText(snapshot['policy'])),
      ],
    );
  }
}

class _ReportAssessmentResults extends StatelessWidget {
  const _ReportAssessmentResults(this.marks);
  final List<Map<String, dynamic>> marks;

  static const caption = TextStyle(color: muted, fontSize: 14);
  static const emphasis = TextStyle(color: ink, fontWeight: FontWeight.w700);

  String score(Map<String, dynamic> a) =>
      a['score'] == null || a['maxScore'] == null
      ? 'Not recorded'
      : "${a['score']} / ${a['maxScore']}";

  Widget identity(Map<String, dynamic> a) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(recordText(a['subject'], 'Subject not recorded'), style: caption),
      Text(recordText(a['title'], 'Assessment'), style: emphasis),
    ],
  );

  Widget card(Map<String, dynamic> a) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: paper,
      border: Border.all(color: line),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        identity(a),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            Text('Score: ${score(a)}', style: emphasis),
            Text(recordText(a['date'], 'Date not recorded'), style: caption),
          ],
        ),
        const Divider(height: 20),
        const Text('Teacher feedback', style: caption),
        Text(recordText(a['feedback'], 'No comment')),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < 44 * MediaQuery.textScalerOf(context).scale(16)) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final a in marks) card(a)],
        );
      }
      TableRow row(List<Widget> cells, {bool heading = false}) => TableRow(
        decoration: heading
            ? BoxDecoration(color: blue.withValues(alpha: .07))
            : null,
        children: [
          for (final cell in cells)
            Padding(padding: const EdgeInsets.all(10), child: cell),
        ],
      );
      return Table(
        columnWidths: const {
          0: FlexColumnWidth(2),
          1: FlexColumnWidth(1.2),
          2: FlexColumnWidth(),
          3: FlexColumnWidth(3),
        },
        border: const TableBorder(horizontalInside: BorderSide(color: line)),
        children: [
          row([
            for (final label in [
              'Subject / assessment',
              'Date',
              'Score',
              'Teacher feedback',
            ])
              Semantics(header: true, child: Text(label, style: emphasis)),
          ], heading: true),
          for (final a in marks)
            row([
              identity(a),
              Text(recordText(a['date'], 'Not recorded')),
              Text(score(a), style: emphasis),
              Text(recordText(a['feedback'], 'No comment')),
            ]),
        ],
      );
    },
  );
}

typedef ReportTeacherLinkBuilder =
    Widget Function(ValueChanged<String> onOpened);

Future<String?> showPublishedReport(
  BuildContext context,
  Map<String, dynamic> row,
  PageLoader load,
  String pdfPath, {
  String? reportLabel,
  ReportTeacherLinkBuilder? teacherLink,
}) => showDialog<String>(
  context: context,
  builder: (context) {
    final phone = MediaQuery.sizeOf(context).width < 600;
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: EdgeInsets.all(phone ? 0 : 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: phone ? double.infinity : 1000,
          maxHeight: phone ? double.infinity : 900,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: phone ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      [
                        if (reportLabel != null) reportLabel,
                        'Published ${recordText(row['publishedOn'] ?? row['createdAt']).split('T').first}',
                      ].join('\n'),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close report',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Flexible(
                child: SingleChildScrollView(
                  primary: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LearningReportPreview(
                        snapshot: recordMap(row['snapshot']),
                        published: true,
                      ),
                      if (teacherLink != null) ...[
                        const Divider(height: 32),
                        const PanelHeading(
                          'Questions about this report?',
                          subtitle:
                              'Open a conversation about this child. The report is not attached.',
                        ),
                        teacherLink((threadId) {
                          if (context.mounted &&
                              ModalRoute.of(context)?.isCurrent == true) {
                            Navigator.pop(context, threadId);
                          }
                        }),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: ReportPdfButton(
                  load: load,
                  path: pdfPath,
                  reportLabel: reportLabel,
                  inlineFeedback: reportLabel != null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  },
);
