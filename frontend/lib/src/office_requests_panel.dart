import 'package:flutter/material.dart';
import 'admin_forms.dart';
import 'dashboard_components.dart';
import 'family_office_dialog.dart';
import 'parent_section.dart';
import 'teacher_ui.dart';
import 'automatic_data_updates.dart';

class OfficeRequestsPanel extends StatefulWidget {
  const OfficeRequestsPanel({
    super.key,
    required this.load,
    this.review,
    this.markRead,
    this.refreshToken = 0,
  });
  final PageLoader load;
  final PageSubmitter? review;
  final PageSubmitter? markRead;
  final int refreshToken;
  @override
  State<OfficeRequestsPanel> createState() => _OfficeRequestsPanelState();
}

class _OfficeRequestsPanelState extends State<OfficeRequestsPanel> {
  final cursors = <String>[];
  int revision = 0;
  bool busy = false;
  String? error;
  late final AutomaticDataUpdates updates;
  @override
  void initState() {
    super.initState();
    updates = AutomaticDataUpdates(
      canUpdate: () =>
          mounted &&
          !busy &&
          cursors.isEmpty &&
          ModalRoute.of(context)?.isCurrent == true,
      update: () async => setState(() => revision++),
    );
  }

  @override
  void dispose() {
    updates.dispose();
    super.dispose();
  }

  Future<void> advance(String id, String status) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final path = '$officeRequestPath/$id/status';
      if (status == 'CLOSED') {
        final saved = await showAdminForm(
          context,
          title: 'Close request #$id',
          note:
              'Explain what was decided. The parent will see your reply in My office requests. Closing does not change child records.',
          saveLabel: 'Send reply and close',
          conflictMessage:
              'Another decision has already been recorded. Cancel and refresh to see it.',
          fields: const [
            AdminField(
              'officeReply',
              'Reply to parent',
              kind: 'notes',
              maxLength: 1200,
            ),
            AdminField(
              'nextStep',
              'Next step',
              kind: 'notes',
              required: false,
              maxLength: 500,
            ),
          ],
          onSave: (body) async {
            await widget.review!(path, {'status': status, ...body});
          },
        );
        if (!saved) return;
      } else {
        await widget.review!(path, {'status': status});
      }
      if (mounted) setState(() => revision++);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not update this request. Refresh and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final staff = widget.review != null;
    final path = cursors.isEmpty
        ? officeRequestPath
        : '$officeRequestPath?before=${cursors.last}';
    return FamilySection(
      title: staff ? 'School office requests' : 'My office requests',
      action: IconButton(
        tooltip: 'Refresh requests',
        onPressed: busy
            ? null
            : () => setState(() {
                cursors.clear();
                error = null;
                revision++;
              }),
        icon: const Icon(Icons.refresh),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            staff
                ? 'Review family requests here. Closing a request does not change child records.'
                : 'Requests you sent to the school office, newest first.',
          ),
          if (error != null) Text(error!),
          TeacherData(
            key: ValueKey(path),
            path: path,
            load: widget.load,
            refreshToken: revision + widget.refreshToken,
            builder: (raw) {
              final data = recordMap(raw), rows = recordList(data['items']);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('No office requests yet.'),
                    ),
                  for (final row in rows) ...[
                    const Divider(),
                    Text(
                      '#${row['id']}  ${FamilyOfficeReason.values.where((v) => v.name == row['reason']).firstOrNull?.title ?? 'Office request'}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${shortDate(row['createdAt'])}  |  ${switch (row['status']) {
                        'IN_REVIEW' => 'In review',
                        'CLOSED' => 'Closed',
                        _ => 'Received',
                      }}',
                    ),
                    if (staff)
                      Text(
                        'From: ${recordText(recordMap(row['parent'])['fullName'])} (account #${recordMap(row['parent'])['id']})',
                      ),
                    if (row['studentId'] != null)
                      Text('Student record #${row['studentId']}'),
                    const SizedBox(height: 6),
                    SelectableText(recordText(row['body'])),
                    if (row['status'] == 'CLOSED')
                      OfficeReplyDetails(
                        key: ValueKey(row['id']),
                        reply: row,
                        markRead: widget.markRead,
                        onRead: () => setState(() => revision++),
                      ),
                    if (staff && row['status'] != 'CLOSED')
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton(
                          onPressed: busy
                              ? null
                              : () => advance(
                                  '${row['id']}',
                                  row['status'] == 'RECEIVED'
                                      ? 'IN_REVIEW'
                                      : 'CLOSED',
                                ),
                          child: Text(
                            row['status'] == 'RECEIVED'
                                ? 'Start review'
                                : 'Close request',
                          ),
                        ),
                      ),
                  ],
                  Wrap(
                    children: [
                      if (cursors.isNotEmpty)
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => setState(() => cursors.removeLast()),
                          child: const Text('Newer requests'),
                        ),
                      if (data['more'] == true && rows.isNotEmpty)
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => setState(
                                  () => cursors.add('${rows.last['id']}'),
                                ),
                          child: const Text('Older requests'),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class OfficeReplyDetails extends StatefulWidget {
  const OfficeReplyDetails({
    super.key,
    required this.reply,
    this.markRead,
    this.onRead,
  });
  final Map<String, dynamic> reply;
  final PageSubmitter? markRead;
  final VoidCallback? onRead;
  @override
  State<OfficeReplyDetails> createState() => _OfficeReplyDetailsState();
}

class _OfficeReplyDetailsState extends State<OfficeReplyDetails> {
  bool busy = false, failed = false;
  Map<String, dynamic> get reply => widget.reply;

  Future<void> acknowledge() async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final id = reply['id'].toString();
      final result = recordMap(
        await widget.markRead!('$officeRequestPath/$id/read', {}),
      );
      if (result['id'] != id || result['replyRead'] != true) {
        throw StateError('Missing receipt');
      }
      if (mounted) widget.onRead?.call();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 10),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Office reply', style: Theme.of(context).textTheme.titleMedium),
          SelectableText(
            recordText(
              reply['officeReply'],
              'No office reply was recorded for this request.',
            ),
          ),
          if (reply['nextStep'] != null) ...[
            const SizedBox(height: 10),
            Text('Next step', style: Theme.of(context).textTheme.titleSmall),
            SelectableText(recordText(reply['nextStep'])),
          ],
          if (widget.markRead != null && reply['replyRead'] == false)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: busy ? null : acknowledge,
                icon: const Icon(Icons.done),
                label: Text(busy ? 'Saving...' : 'Mark as read'),
              ),
            ),
          if (widget.markRead != null && reply['replyRead'] == true)
            const Text('Marked as read'),
          if (failed)
            const Text('Could not mark this reply as read. Try again.'),
        ],
      ),
    ),
  );
}
