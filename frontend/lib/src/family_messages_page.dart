import 'design_tokens.dart';
import 'package:flutter/material.dart';
import 'admin_forms.dart';
import 'api_client.dart';
import 'automatic_data_updates.dart';
import 'dashboard_components.dart';
import 'foundation_ui.dart';
import 'parent_section.dart';
import 'section_heading_band.dart';
import 'teacher_ui.dart';

class FamilyMessagesPage extends StatefulWidget {
  const FamilyMessagesPage({
    super.key,
    required this.load,
    required this.submit,
    required this.userId,
    this.teacherMode = false,
    this.initialChildId,
    this.initialThreadId,
    this.onParentOpen,
    this.refreshToken = 0,
  });
  final PageLoader load;
  final PageSubmitter submit;
  final String userId;
  final bool teacherMode;
  final String? initialChildId;
  final String? initialThreadId;
  final void Function(int, String?)? onParentOpen;
  final int refreshToken;
  @override
  State<FamilyMessagesPage> createState() => FamilyMessagesPageState();
}

class FamilyMessagesPageState extends State<FamilyMessagesPage> {
  static const base = '/api/family-messages';
  final composer = TextEditingController();
  final searchController = TextEditingController();
  final teacherPhoneStart = GlobalKey();
  final teacherInboxStart = GlobalKey();
  String search = '';
  String? selectedId, before, error, readError;
  Future<dynamic>? history;
  late final AutomaticDataUpdates conversationUpdates;
  Future<dynamic>? displayedHistory;
  AsyncSnapshot<dynamic>? backgroundHistory;
  bool delayedUpdates = false;
  Map<String, dynamic>? pending;
  int inboxPage = 1, inboxRefresh = 0;
  bool familyWroteLast = false;
  bool sending = false, opening = false;
  String? scheduledRead;
  String? confirmedRead;
  String? templateName;
  bool offeredInitialThread = false;
  bool _compactInbox = false;
  bool _openedFromMessages = false;

  // A thread opened directly from Attendance or Dashboard has no inbox visit to pop.
  bool get hasInboxBackStep =>
      _compactInbox && _openedFromMessages && selectedId != null;

  @override
  void initState() {
    super.initState();
    conversationUpdates = AutomaticDataUpdates(
      canUpdate: () => canCheckReplies,
      update: checkReplies,
    );
    if (!widget.teacherMode && widget.initialThreadId != null) {
      selectedId = widget.initialThreadId;
      offeredInitialThread = true;
      reloadHistory();
    }
  }

  bool get canCheckReplies =>
      mounted &&
      selectedId != null &&
      before == null &&
      history != null &&
      identical(displayedHistory, history) &&
      !sending &&
      !opening &&
      (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState ==
              AppLifecycleState.resumed) &&
      ModalRoute.of(context)?.isCurrent != false;

  Future<void> checkReplies() async {
    final id = selectedId, request = history;
    bool stillCurrent() =>
        canCheckReplies && selectedId == id && identical(history, request);
    try {
      final result = recordMap(await widget.load(historyPath(id!)));
      if (!stillCurrent() || '${result['id']}' != id) return;
      setState(() {
        backgroundHistory = AsyncSnapshot.withData(
          ConnectionState.done,
          result,
        );
        delayedUpdates = false;
      });
    } catch (e, stack) {
      if (!stillCurrent()) return;
      if (e is ApiException && [401, 403, 404, 409].contains(e.statusCode)) {
        setState(() {
          backgroundHistory = AsyncSnapshot.withError(
            ConnectionState.done,
            e,
            stack,
          );
          displayedHistory = null;
          inboxRefresh++;
        });
      } else if (!delayedUpdates) {
        setState(() => delayedUpdates = true);
      }
    }
  }

  static const templates = [
    (
      'Class reminder',
      'Please remember our next class. Bring the learning materials and review the previous lesson.',
    ),
    (
      'Homework update',
      'Please support your child with the assigned practice. Let me know if any part needs clarification.',
    ),
    (
      'Progress update',
      'I would like to discuss your child\'s learning progress and agree on the next steps together.',
    ),
    (
      'Parent meeting',
      'Could we arrange a conversation about your child\'s learning? Please share a convenient time.',
    ),
  ];

  Future<void> useTemplate(int index) async {
    if (sending || opening || pending != null) return;
    if (composer.text.trim().isNotEmpty) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Replace this draft?'),
          content: const Text(
            'The template will replace your unsent text. Nothing will be sent until you choose Send.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep draft'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Use template'),
            ),
          ],
        ),
      );
      if (replace != true || !mounted) return;
    }
    setState(() {
      templateName = templates[index].$1;
      composer.text = templates[index].$2;
      composer.selection = TextSelection.collapsed(
        offset: composer.text.length,
      );
    });
  }

  @override
  void dispose() {
    conversationUpdates.dispose();
    composer.dispose();
    searchController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant FamilyMessagesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) {
      inboxRefresh++;
      if (selectedId != null) reloadHistory();
    }
  }

  Future<bool> confirmLeave() async {
    if (sending || opening) return false;
    if (composer.text.trim().isEmpty && pending == null) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this message?'),
        content: Text(
          pending == null
              ? 'Your unsent draft will be discarded.'
              : 'This message may already be saved. Leaving clears the draft on this device; it does not remove a saved message.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep draft'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard draft'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      setState(() {
        composer.clear();
        templateName = null;
        pending = null;
        error = null;
      });
    }
    return leave == true;
  }

  String historyPath(String id, {String? olderThan}) {
    final query = {
      if (olderThan != null) 'before': olderThan,
      if (pending != null) 'confirmSend': '${pending!['clientId']}',
    };
    return Uri(
      path: '$base/conversations/$id',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

  void reloadHistory({String? olderThan}) {
    displayedHistory = null;
    backgroundHistory = null;
    delayedUpdates = false;
    before = olderThan;
    scheduledRead = null;
    confirmedRead = null;
    readError = null;
    history = Future.sync(
      () => widget.load(historyPath(selectedId!, olderThan: olderThan)),
    );
    // Observe immediate errors until the next frame attaches the error view.
    history!.ignore();
  }

  Future<void> selectThread(String id, {bool fromInbox = true}) async {
    if (selectedId == id || !await confirmLeave() || !mounted) return;
    setState(() {
      if (backgroundHistory != null) inboxRefresh++;
      selectedId = id;
      _openedFromMessages = fromInbox;
      error = null;
      reloadHistory();
    });
    revealTeacherPhoneStart();
  }

  void revealTeacherPhoneStart() {
    if (!widget.teacherMode) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final anchor =
          (selectedId == null ? teacherInboxStart : teacherPhoneStart)
              .currentContext;
      if (anchor != null) Scrollable.ensureVisible(anchor);
    });
  }

  Future<void> newConversation() async {
    if (sending || opening) return;
    final pair = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) =>
          _ContactPicker(load: widget.load, teacherMode: widget.teacherMode),
    );
    if (pair == null || !mounted) return;
    if (selectedId != null && (!await confirmLeave() || !mounted)) return;
    setState(() {
      opening = true;
      error = null;
    });
    try {
      final result = recordMap(
        await widget.submit('$base/conversations', {
          'studentId': '${recordMap(pair['student'])['id']}',
          'contactId': '${recordMap(pair['contact'])['id']}',
        }),
      );
      if (!mounted) return;
      setState(() {
        selectedId = '${result['id']}';
        _openedFromMessages = true;
        inboxPage = 1;
        search = '';
        searchController.clear();
        inboxRefresh++;
        reloadHistory();
      });
      revealTeacherPhoneStart();
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'This conversation could not be opened. Refresh contacts and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  Future<void> send() async {
    if (sending || selectedId == null) return;
    final body = composer.text.trim();
    if (pending == null && (body.isEmpty || body.length > 2000)) {
      setState(() => error = 'Enter a message of 1 to 2,000 characters.');
      return;
    }
    // Keep exactly this payload until the server confirms, including after a lost response.
    pending ??= {'body': body, 'clientId': submissionId()};
    final id = selectedId!;
    setState(() {
      sending = true;
      error = null;
    });
    try {
      await widget.submit('$base/conversations/$id/messages', Map.of(pending!));
      if (!mounted) return;
      setState(() {
        pending = null;
        composer.clear();
        templateName = null;
        if (familyWroteLast) inboxPage = 1;
        inboxRefresh++;
        reloadHistory();
      });
    } catch (failure) {
      if (!mounted) return;
      setState(() {
        if (failure is ApiException && failure.statusCode == 422) {
          pending = null;
          error =
              'The message was not accepted. Check its length and try again.';
        } else {
          error =
              'Delivery not confirmed. Choose Check delivery to check without sending again.';
        }
      });
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  void reconcileSend(Map<String, dynamic> result) {
    final attempt = pending, receipt = recordMap(result['sendReceipt']);
    final threadId = selectedId;
    if (sending ||
        attempt == null ||
        '${result['id']}' != threadId ||
        receipt['clientId'] != attempt['clientId'] ||
        receipt['body'] != attempt['body']) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          sending ||
          selectedId != threadId ||
          !identical(attempt, pending)) {
        return;
      }
      setState(() {
        pending = null;
        composer.clear();
        templateName = null;
        error = null;
        if (familyWroteLast) inboxPage = 1;
        inboxRefresh++;
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text(
            'Message confirmed. It was already saved in this conversation.',
          ),
        ),
      );
    });
  }

  void acknowledgeVisible(Map<String, dynamic> result) {
    final messages = recordList(result['messages']);
    if (messages.isEmpty) return;
    final through = '${messages.last['id']}', id = '${result['id']}';
    if ((BigInt.tryParse(through) ?? BigInt.zero) <=
        (BigInt.tryParse('${result['readThrough']}') ?? BigInt.zero)) {
      return;
    }
    final key = '$id:$through';
    if (scheduledRead == key) return;
    scheduledRead = key;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || selectedId != id || scheduledRead != key) return;
      try {
        await widget.submit('$base/conversations/$id/read', {
          'throughId': through,
        });
        if (mounted && selectedId == id && scheduledRead == key) {
          setState(() {
            confirmedRead = key;
            readError = null;
            // The teacher inbox is a sibling, so reloading it preserves the editor.
            if (widget.teacherMode || backgroundHistory == null) inboxRefresh++;
          });
        }
      } catch (_) {
        if (mounted && selectedId == id) {
          setState(
            () => readError = 'Read status was not saved. Refresh to retry.',
          );
        }
      }
    });
  }

  Widget refreshButton() => OutlinedButton.icon(
    onPressed: sending || opening
        ? null
        : () => setState(() {
            inboxRefresh++;
            if (selectedId != null) reloadHistory();
          }),
    icon: const Icon(Icons.refresh, size: AfaqDesign.iconSmall),
    label: const Text('Refresh messages'),
  );

  @override
  Widget build(BuildContext context) =>
      widget.teacherMode ? teacherWorkspace() : parentWorkspace();

  Widget parentWorkspace() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 20,
        runSpacing: 12,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Messages',
                style: TextStyle(
                  fontSize: 30,
                  color: ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                "Message your child's class teachers.",
                style: TextStyle(color: muted, fontSize: 16),
              ),
            ],
          ),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: sending || opening ? null : newConversation,
                icon: const Icon(Icons.edit_outlined),
                label: Text(opening ? 'Opening...' : 'New message'),
              ),
              refreshButton(),
              const Text(
                'Open conversations check for replies automatically.',
                style: TextStyle(color: muted),
              ),
            ],
          ),
        ],
      ),
      const SizedBox(height: 18),
      if (error != null) TeacherNotice(error!, warning: true),
      TeacherData(
        load: widget.load,
        path:
            '$base/conversations?page=$inboxPage&search=${Uri.encodeQueryComponent(search)}',
        refreshToken: inboxRefresh,
        builder: (raw) {
          final inbox = recordMap(raw), items = recordList(inbox['items']);
          return LayoutBuilder(
            builder: (context, box) {
              final narrow =
                  box.maxWidth / MediaQuery.textScalerOf(context).scale(1) <
                  800;
              _compactInbox = narrow;
              if (!narrow &&
                  !offeredInitialThread &&
                  selectedId == null &&
                  search.isEmpty &&
                  inboxPage == 1) {
                offeredInitialThread = true;
                final first = items
                    .where(
                      (row) =>
                          widget.initialChildId == null ||
                          '${recordMap(row['student'])['id']}' ==
                              widget.initialChildId,
                    )
                    .firstOrNull;
                if (first != null) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted &&
                        selectedId == null &&
                        !opening &&
                        composer.text.isEmpty) {
                      selectThread('${first['id']}', fromInbox: false);
                    }
                  });
                }
              }
              return conversationView((thread, failed) {
                final student = recordMap(thread?['student']);
                final total =
                    thread?['totalMessages'] ??
                    (thread != null &&
                            thread['hasOlder'] != true &&
                            before == null
                        ? recordList(thread['messages']).length
                        : null);
                final metrics = [
                  (
                    'Conversations',
                    '${items.length}',
                    'On this page',
                    Icons.chat_bubble_outline,
                    blue,
                  ),
                  (
                    'Messages',
                    total?.toString() ?? '—',
                    'In selected conversation',
                    Icons.chat_outlined,
                    forest,
                  ),
                  (
                    'Child',
                    recordText(student['fullName'], 'Not selected'),
                    'Conversation context',
                    Icons.person_outline,
                    lavender,
                  ),
                  (
                    'Channel',
                    'In-app',
                    'Text messages only',
                    Icons.lock_outline,
                    gold,
                  ),
                ];
                final cols = box.maxWidth >= 950
                    ? 4
                    : box.maxWidth >= 530
                    ? 2
                    : 1;
                final summary = Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    for (final m in metrics)
                      SizedBox(
                        width: (box.maxWidth - 12 * (cols - 1)) / cols,
                        child: DashboardMetric(
                          label: m.$1,
                          value: m.$2,
                          note: m.$3,
                          icon: m.$4,
                          accent: m.$5,
                          dense: true,
                          labelFirst: true,
                        ),
                      ),
                  ],
                );
                final list = parentInbox([
                  for (final item in items)
                    if (backgroundHistory?.hasData == true &&
                        thread != null &&
                        '${item['id']}' == selectedId)
                      {
                        ...item,
                        'latestMessage': recordList(
                          thread['messages'],
                        ).lastOrNull,
                        if (confirmedRead ==
                            '$selectedId:${recordList(thread['messages']).lastOrNull?['id']}')
                          'unread': 0,
                      }
                    else
                      item,
                ], recordNumber(recordMap(inbox['meta'])['totalPages']).toInt());
                final chat = selectedId == null
                    ? const SurfacePanel(
                        child: EmptyRecords(
                          'Select a conversation or start a new message.',
                        ),
                      )
                    : conversationPanel(thread, failed, narrow);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!narrow) ...[summary, const SizedBox(height: 18)],
                    if (narrow)
                      selectedId == null ? list : chat
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 31, child: list),
                          const SizedBox(width: 12),
                          Expanded(flex: 69, child: chat),
                        ],
                      ),
                    const SizedBox(height: 16),
                    if (narrow)
                      ExpansionTile(
                        key: const PageStorageKey('family-message-summary'),
                        title: const Text('Conversation summary'),
                        children: [summary],
                      ),
                    const TeacherNotice(
                      'In-app messaging only. SMS, WhatsApp and attachments are not supported.',
                    ),
                    if (widget.onParentOpen != null)
                      Wrap(
                        spacing: 12,
                        children: [
                          for (final link in [
                            (6, 'Support', Icons.headset_mic_outlined),
                            (4, 'School updates', Icons.campaign_outlined),
                          ])
                            TextButton.icon(
                              onPressed: sending || opening
                                  ? null
                                  : () => widget.onParentOpen!(
                                      link.$1,
                                      student['id']?.toString() ??
                                          widget.initialChildId,
                                    ),
                              icon: Icon(link.$3),
                              label: Text(link.$2),
                            ),
                        ],
                      ),
                  ],
                );
              });
            },
          );
        },
      ),
    ],
  );

  Future<void> closeThread() async {
    if (await confirmLeave() && mounted) {
      setState(() {
        if (backgroundHistory != null) inboxRefresh++;
        displayedHistory = null;
        backgroundHistory = null;
        delayedUpdates = false;
        selectedId = null;
        _openedFromMessages = false;
        history = null;
        offeredInitialThread = true;
      });
      revealTeacherPhoneStart();
    }
  }

  Widget parentInbox(
    List<Map<String, dynamic>> items,
    int pages,
  ) => FamilySection(
    title: 'Inbox',
    action: TeacherTag('${items.length}', color: gold),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        inboxSearch(),
        const SizedBox(height: 12),
        if (items.isEmpty)
          EmptyRecords(
            search.isEmpty
                ? 'No conversations found. Start a message with an authorised contact.'
                : 'No conversations match your search.',
          ),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: selectedId == '${item['id']}'
                  ? const Color(0xfffff2d8)
                  : paper,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: selectedId == '${item['id']}' ? gold : line,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                selected: selectedId == '${item['id']}',
                enabled: !sending && !opening,
                leading: CircleAvatar(
                  backgroundColor: gold.withValues(alpha: .16),
                  child: Text(
                    _initials(
                      recordText(recordMap(item['contact'])['fullName']),
                    ),
                  ),
                ),
                title: Text(
                  recordText(recordMap(item['contact'])['fullName']),
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(recordText(recordMap(item['student'])['fullName'])),
                    Text(
                      recordText(
                        recordMap(item['latestMessage'])['body'],
                        'No messages yet',
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (recordNumber(item['unread']) > 0)
                      TeacherTag("${item['unread']} unread", color: gold),
                  ],
                ),
                onTap: () => selectThread('${item['id']}'),
              ),
            ),
          ),
        Center(
          child: _MessagePagination(
            page: inboxPage,
            totalPages: pages,
            onPage: (page) => setState(() => inboxPage = page),
          ),
        ),
        const Divider(color: line),
        const Text(
          'Current class teachers of your linked children.',
          style: TextStyle(color: muted),
        ),
      ],
    ),
  );

  String _initials(String name) => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((s) => s.isNotEmpty)
      .take(2)
      .map((s) => s.characters.first)
      .join()
      .toUpperCase();

  Widget conversationView(
    Widget Function(Map<String, dynamic>?, bool) builder,
  ) => FutureBuilder<dynamic>(
    future: history,
    builder: (context, initial) {
      final snapshot = backgroundHistory ?? initial;
      final done = snapshot.connectionState == ConnectionState.done;
      final thread = selectedId != null && done && snapshot.hasData
          ? recordMap(snapshot.data)
          : null;
      displayedHistory = thread != null ? history : null;
      if (thread != null) {
        reconcileSend(thread);
        acknowledgeVisible(thread);
      }
      return builder(thread, done && snapshot.hasError);
    },
  );

  Widget conversationPanel(
    Map<String, dynamic>? thread,
    bool failed,
    bool narrow,
  ) {
    if (thread != null) return chatPanel(thread, narrow);
    if (!failed) return const Center(child: CircularProgressIndicator());
    return SurfacePanel(
      child: Column(
        children: [
          const Text('This conversation could not be loaded.'),
          OutlinedButton(
            onPressed: () => setState(() => reloadHistory()),
            child: const Text('Try again'),
          ),
          if (narrow)
            TextButton(
              onPressed: closeThread,
              child: const Text('Back to inbox'),
            ),
        ],
      ),
    );
  }

  Widget teacherWorkspace() => LayoutBuilder(
    builder: (context, box) {
      final narrow =
          box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 800;
      _compactInbox = narrow;
      final inboxFirst = narrow && selectedId == null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 20,
            runSpacing: 16,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WorkspacePageTitle('Parent Communication'),
                  Text(
                    'Stay connected with your students\' families.',
                    style: TextStyle(color: muted, fontSize: 16),
                  ),
                ],
              ),
              FilledButton.icon(
                onPressed: sending || opening ? null : newConversation,
                icon: const Icon(Icons.edit_outlined),
                label: Text(opening ? 'Opening...' : 'New message'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (error != null) ...[
            TeacherNotice(error!, warning: true),
            const SizedBox(height: 16),
          ],
          if (inboxFirst) ...[
            KeyedSubtree(key: teacherInboxStart, child: inbox()),
            const SizedBox(height: 18),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              final compose = selectedId == null
                  ? SurfacePanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SectionHeadingBand('Compose message'),
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: TeacherTag('In-app message', color: blue),
                          ),
                          const SizedBox(height: 20),
                          OutlinedButton.icon(
                            onPressed: opening ? null : newConversation,
                            icon: const Icon(Icons.people_outline),
                            label: const Text('Select parent and student'),
                          ),
                          const SizedBox(height: 16),
                          messageComposer(),
                          const SizedBox(height: 10),
                          const Text(
                            'Choose a verified parent before sending. Your draft stays here while you select.',
                            style: TextStyle(color: muted, height: 1.5),
                          ),
                        ],
                      ),
                    )
                  : conversationView(
                      (thread, failed) =>
                          conversationPanel(thread, failed, narrow),
                    );
              final side = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SurfacePanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionHeadingBand(
                          'Message templates',
                          subtitle:
                              'Choose a starting point, then personalise it.',
                        ),
                        for (var i = 0; i < templates.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Material(
                              color: templateName == templates[i].$1
                                  ? const Color(0xFFFFF3D8)
                                  : const Color(0xFFF2F6FB),
                              borderRadius: BorderRadius.circular(12),
                              child: ListTile(
                                leading: const Icon(
                                  Icons.description_outlined,
                                  color: gold,
                                ),
                                title: Text(
                                  templates[i].$1,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: sending || opening || pending != null
                                    ? null
                                    : () => useTemplate(i),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const SurfacePanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SectionHeadingBand('Verified families'),
                        Text(
                          'Only verified parents of students in your assigned classes. Each parent has a separate private conversation.',
                          style: TextStyle(color: muted, height: 1.6),
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Sent means saved in Afaq. Read means the recipient opened the messages.',
                          style: TextStyle(color: muted, height: 1.6),
                        ),
                      ],
                    ),
                  ),
                ],
              );
              if (constraints.maxWidth /
                      MediaQuery.textScalerOf(context).scale(1) <
                  1000) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (narrow && selectedId != null)
                      KeyedSubtree(key: teacherPhoneStart, child: compose)
                    else
                      compose,
                    const SizedBox(height: 20),
                    side,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: compose),
                  const SizedBox(width: 20),
                  Expanded(child: side),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          if (!narrow) inbox(),
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerLeft, child: refreshButton()),
          const SizedBox(height: 12),
          const Text(
            'In-app messages only. Drafts remain on this page; they are not saved offline.',
            style: TextStyle(color: muted, height: 1.5),
          ),
        ],
      );
    },
  );

  Widget inboxSearch() => TextField(
    controller: searchController,
    decoration: InputDecoration(
      hintText: widget.teacherMode
          ? 'Search name or child...'
          : 'Search teacher or child',
      prefixIcon: const Icon(Icons.search),
      suffixIcon: ValueListenableBuilder<TextEditingValue>(
        valueListenable: searchController,
        builder: (context, value, _) => value.text.isEmpty
            ? const SizedBox.shrink()
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() {
                  searchController.clear();
                  search = '';
                  inboxPage = 1;
                }),
              ),
      ),
    ),
    textInputAction: TextInputAction.search,
    onSubmitted: (value) => setState(() {
      search = value.trim();
      inboxPage = 1;
    }),
  );

  Widget inbox() => SurfacePanel(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.teacherMode)
          const SectionHeadingBand('Recent communications')
        else
          const PanelHeading('Inbox'),
        inboxSearch(),
        if (widget.teacherMode) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilterChip(
              label: const Text('Family wrote last'),
              tooltip:
                  'Include read and unread conversations where the parent sent the latest message.',
              selected: familyWroteLast,
              onSelected: (value) => setState(() {
                familyWroteLast = value;
                inboxPage = 1;
              }),
            ),
          ),
        ],
        const SizedBox(height: 16),
        TeacherData(
          load: widget.load,
          path:
              '$base/conversations?page=$inboxPage&search=${Uri.encodeQueryComponent(search)}${familyWroteLast ? '&lastSender=family' : ''}',
          refreshToken: inboxRefresh,
          builder: (value) {
            final result = recordMap(value),
                items = recordList(result['items']);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (items.isNotEmpty) ...[
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      TeacherTag(
                        '${items.length} conversations on this page',
                        color: blue,
                      ),
                      if (items.any((item) => recordNumber(item['unread']) > 0))
                        TeacherTag(
                          '${items.where((item) => recordNumber(item['unread']) > 0).length} with unread messages',
                          color: gold,
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                if (items.isEmpty)
                  EmptyRecords(
                    familyWroteLast
                        ? search.isEmpty
                              ? 'No conversations where the family wrote last.'
                              : 'No matching families. Try another name or turn off the filter.'
                        : 'No conversations found. Start a message with an authorised contact.',
                  ),
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Semantics(
                      selected: selectedId == '${item['id']}',
                      child: Material(
                        color: selectedId == '${item['id']}'
                            ? const Color(0xFFF8F0DE)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: sending || opening
                              ? null
                              : () => selectThread('${item['id']}'),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        recordText(
                                          recordMap(
                                            item['contact'],
                                          )['fullName'],
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: ink,
                                        ),
                                      ),
                                    ),
                                    if (recordNumber(item['unread']) > 0)
                                      TeacherTag(
                                        '${item['unread']} unread',
                                        color: gold,
                                      ),
                                    if (selectedId == '${item['id']}')
                                      const Padding(
                                        padding: EdgeInsets.only(left: 8),
                                        child: Icon(
                                          Icons.check_circle_outline,
                                          color: gold,
                                          size: 22,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  recordText(
                                    recordMap(item['student'])['fullName'],
                                  ),
                                  style: TextStyle(
                                    color: recordNumber(item['unread']) > 0
                                        ? ink
                                        : muted,
                                    fontWeight: recordNumber(item['unread']) > 0
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  recordText(
                                    recordMap(item['latestMessage'])['body'],
                                    'No messages yet',
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                _MessagePagination(
                  page: inboxPage,
                  totalPages: recordNumber(
                    recordMap(result['meta'])['totalPages'],
                  ).toInt(),
                  onPage: (page) => setState(() => inboxPage = page),
                ),
                if (!widget.teacherMode) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Only your linked children and their current class teachers.',
                    style: const TextStyle(
                      color: muted,
                      fontSize: 12,
                      height: 1.6,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    ),
  );

  Widget chatPanel(Map<String, dynamic> result, bool narrow) {
    final messages = recordList(result['messages']);
    return SurfacePanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (narrow)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: closeThread,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to inbox'),
              ),
            ),
          if (widget.teacherMode)
            StudentIdentity(
              recordMap(result['contact']),
              subtitle: "Parent of ${recordMap(result['student'])['fullName']}",
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: const BoxDecoration(
                color: Color(0xffedf3fb),
                border: Border(left: BorderSide(color: gold, width: 5)),
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
              child: StudentIdentity(
                recordMap(result['contact']),
                subtitle: "About ${recordMap(result['student'])['fullName']}",
              ),
            ),
          if (widget.teacherMode) ...[
            if (!narrow) ...[
              const SizedBox(height: 20),
              messageComposer(
                recipient: recordText(recordMap(result['contact'])['fullName']),
              ),
            ],
            const SizedBox(height: 16),
            SectionHeadingBand(
              'Conversation history',
              subtitle: before == null
                  ? 'Latest messages update automatically.'
                  : 'Viewing older messages.',
            ),
          ],
          if (!widget.teacherMode) ...[
            const SizedBox(height: 16),
            const Divider(color: line),
          ],
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              if (result['hasOlder'] == true)
                TextButton(
                  onPressed: sending
                      ? null
                      : () => setState(
                          () => reloadHistory(
                            olderThan: '${result['nextBefore']}',
                          ),
                        ),
                  child: const Text('Older messages'),
                ),
              if (before != null)
                TextButton(
                  onPressed: sending
                      ? null
                      : () => setState(() => reloadHistory()),
                  child: const Text('Latest messages'),
                ),
            ],
          ),
          SizedBox(
            height: narrow && widget.teacherMode
                ? (messages.isEmpty
                      ? 80
                      : (MediaQuery.sizeOf(context).height * .36)
                            .clamp(180.0, 320.0)
                            .toDouble())
                : widget.teacherMode
                ? 460
                : narrow
                ? 260
                : 285,
            child: messages.isEmpty
                ? widget.teacherMode
                      ? const Center(
                          child: Text(
                            'Start your conversation.',
                            style: TextStyle(color: muted),
                          ),
                        )
                      : Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.forum_outlined,
                                size: 56,
                                color: muted,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'No messages yet',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              Text(
                                "Start a conversation about ${recordMap(result['student'])['fullName']}.",
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                : ListView(
                    primary: false,
                    key: PageStorageKey('messages-$selectedId-$before'),
                    reverse: true,
                    children: [
                      for (final message in messages.reversed)
                        messageBubble(message, result),
                    ],
                  ),
          ),
          if (readError != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                readError!,
                style: const TextStyle(color: gold, fontSize: 12),
              ),
            ),
          if (delayedUpdates)
            const Text('Could not check for replies. Retrying automatically.'),
          const Divider(color: line),
          if (!widget.teacherMode || narrow)
            messageComposer(
              recipient: recordText(recordMap(result['contact'])['fullName']),
            ),
        ],
      ),
    );
  }

  Widget messageComposer({String? recipient}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const ValueKey('message-composer'),
        controller: composer,
        readOnly: sending || pending != null,
        minLines: widget.teacherMode ? 4 : 3,
        maxLines: widget.teacherMode ? 7 : 4,
        maxLength: 2000,
        decoration: InputDecoration(
          hintText: pending == null
              ? 'Write a message...'
              : 'Retry to confirm this message',
          labelText: !widget.teacherMode && recipient != null
              ? 'Message to $recipient'
              : 'Message',
          alignLabelWithHint: true,
        ),
      ),
      if (!widget.teacherMode)
        const Text(
          'Drafts are not stored offline.',
          style: TextStyle(color: muted),
        ),
      if (widget.teacherMode && recipient != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Sending to: $recipient',
            style: const TextStyle(color: muted),
          ),
        ),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: composer,
        builder: (context, value, _) => Wrap(
          alignment: WrapAlignment.end,
          spacing: 12,
          runSpacing: 8,
          children: [
            if (pending != null && !sending)
              OutlinedButton.icon(
                onPressed: () => setState(() => reloadHistory()),
                icon: const Icon(Icons.sync),
                label: const Text('Check delivery'),
              ),
            if (widget.teacherMode && value.text.isNotEmpty && pending == null)
              TextButton.icon(
                onPressed: sending
                    ? null
                    : () async {
                        await confirmLeave();
                      },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Clear draft'),
              ),
            FilledButton.icon(
              onPressed:
                  sending ||
                      selectedId == null ||
                      (pending == null &&
                          (value.text.trim().isEmpty ||
                              value.text.trim().length > 2000))
                  ? null
                  : send,
              icon: Icon(
                sending ? Icons.hourglass_top : Icons.send_outlined,
                size: AfaqDesign.iconSmall,
              ),
              label: Text(
                sending
                    ? 'Sending...'
                    : pending == null
                    ? 'Send'
                    : 'Retry send',
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget messageBubble(
    Map<String, dynamic> message,
    Map<String, dynamic> conversation,
  ) {
    final mine = '${message['senderId']}' == widget.userId;
    final read =
        (BigInt.tryParse('${conversation['otherReadThrough']}') ??
            BigInt.zero) >=
        (BigInt.tryParse('${message['id']}') ?? BigInt.one);
    final time = DateTime.tryParse('${message['createdAt']}')?.toLocal();
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: .92,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: mine ? const Color(0xFFF8F0DE) : const Color(0xFFF1F5FA),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(
                recordText(message['body']),
                style: const TextStyle(color: ink, height: 1.6),
              ),
              const SizedBox(height: 9),
              Text(
                '${mine ? 'You' : recordMap(conversation['contact'])['fullName']} | ${shortDate(message['createdAt'])}${time == null ? '' : ' ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}'}${mine
                    ? read
                          ? ' | Read'
                          : ' | Sent'
                    : ''}',
                style: const TextStyle(color: muted, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactPicker extends StatefulWidget {
  const _ContactPicker({required this.load, required this.teacherMode});
  final PageLoader load;
  final bool teacherMode;
  @override
  State<_ContactPicker> createState() => _ContactPickerState();
}

class _ContactPickerState extends State<_ContactPicker> {
  final searchController = TextEditingController();
  String search = '';
  int page = 1;

  void searchContacts() => setState(() {
    search = searchController.text.trim();
    page = 1;
  });

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 600, maxHeight: 650),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.teacherMode)
              const SectionHeadingBand(
                'New message',
                subtitle: 'Choose a verified parent and student.',
              )
            else
              const PanelHeading(
                'New message',
                subtitle: 'Choose your child and their assigned teacher.',
              ),
            TextField(
              controller: searchController,
              decoration: const InputDecoration(
                labelText: 'Search contacts',
                hintText: 'Name or student number',
                prefixIcon: Icon(Icons.search),
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => searchContacts(),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              children: [
                TextButton.icon(
                  onPressed: searchContacts,
                  icon: const Icon(Icons.search),
                  label: const Text('Find contact'),
                ),
                if (search.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      searchController.clear();
                      searchContacts();
                    },
                    child: const Text('Show all contacts'),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Flexible(
              child: SingleChildScrollView(
                primary: true,
                child: TeacherData(
                  load: widget.load,
                  path:
                      '${FamilyMessagesPageState.base}/contacts?page=$page&search=${Uri.encodeQueryComponent(search)}',
                  builder: (value) {
                    final result = recordMap(value),
                        items = recordList(result['items']);
                    return Column(
                      children: [
                        if (items.isEmpty)
                          const EmptyRecords(
                            'No authorised contacts found. Contact the office about assignments or guardian links.',
                          ),
                        for (final pair in items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Material(
                              color: const Color(0xFFF4F7FB),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: const BorderSide(color: line),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                title: Text(
                                  recordText(
                                    recordMap(pair['contact'])['fullName'],
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${widget.teacherMode ? 'Parent of' : 'Teacher for'} ${recordText(recordMap(pair['student'])['fullName'])}',
                                        style: const TextStyle(
                                          color: ink,
                                          height: 1.5,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Student number: ${recordText(recordMap(pair['student'])['admissionNo'])}',
                                        style: const TextStyle(
                                          color: muted,
                                          height: 1.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                trailing: const Icon(
                                  Icons.arrow_forward,
                                  color: gold,
                                ),
                                onTap: () => Navigator.pop(context, pair),
                              ),
                            ),
                          ),
                        _MessagePagination(
                          page: page,
                          totalPages: recordNumber(
                            recordMap(result['meta'])['totalPages'],
                          ).toInt(),
                          onPage: (value) => setState(() => page = value),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _MessagePagination extends StatelessWidget {
  const _MessagePagination({
    required this.page,
    required this.totalPages,
    required this.onPage,
  });
  final int page, totalPages;
  final ValueChanged<int> onPage;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      IconButton(
        tooltip: 'Previous page',
        onPressed: page > 1 ? () => onPage(page - 1) : null,
        icon: const Icon(Icons.chevron_left),
      ),
      Text('Page $page', style: const TextStyle(color: muted, fontSize: 12)),
      IconButton(
        tooltip: 'Next page',
        onPressed: page < totalPages ? () => onPage(page + 1) : null,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}
