import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'admin_forms.dart' show shortDate;
import 'dashboard_components.dart';
import 'foundation_ui.dart';
import 'teacher_ui.dart';
import 'parent_academics.dart';
import 'parent_section.dart';
import 'parent_reports.dart';
import 'parent_school_updates.dart';
import 'parent_payments.dart';
import 'parent_support.dart';
import 'family_identity_card.dart';
import 'family_office_dialog.dart';
import 'office_requests_panel.dart';
import 'admin_forms.dart' show PageSubmitter;
import 'student_course_progress.dart';

typedef FamilyNavigate = void Function(int page, {String? childId});

/// Parent views consume scoped, read-only records; enrolment stays with the office.
class ParentPortalPage extends StatefulWidget {
  const ParentPortalPage({
    super.key,
    required this.load,
    this.submit,
    required this.page,
    required this.onOpen,
    required this.onChildSelected,
    this.openTeacherThread,
    this.onThreadReady,
    this.childId,
    this.refreshToken = 0,
  });
  final PageLoader load;
  final PageSubmitter? submit;
  final int page, refreshToken;
  final String? childId;
  final FamilyNavigate onOpen;
  final ValueChanged<String> onChildSelected;
  final Future<String> Function(String childId, String teacherId)?
  openTeacherThread;
  final void Function(String childId, String threadId)? onThreadReady;
  @override
  State<ParentPortalPage> createState() => _ParentPortalPageState();
}

class _ParentPortalPageState extends State<ParentPortalPage> {
  static const base = '/api/parent-portal/workspace';
  String? profileId;
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  int attendanceRevision = 0;
  int replyRevision = 0;
  int sessionPage = 1;
  bool bySurah = false;
  String? historyActivity;
  @override
  void didUpdateWidget(covariant ParentPortalPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page) profileId = null;
    if (oldWidget.childId != widget.childId) {
      sessionPage = 1;
      historyActivity = null;
      if (profileId != null) profileId = widget.childId;
    }
  }

  String get monthKey =>
      '${month.year}-${month.month.toString().padLeft(2, '0')}';

  Widget data(
    String path,
    Widget Function(Map<String, dynamic>) builder, {
    int revision = 0,
  }) => TeacherData(
    key: ValueKey(path),
    load: widget.load,
    path: path,
    refreshToken: widget.refreshToken + revision,
    builder: (value) => builder(recordMap(value)),
  );

  Widget stack(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(height: 18),
        children[i],
      ],
    ],
  );

  Widget panel(String title, Widget child, {String? subtitle}) => SurfacePanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelHeading(title, subtitle: subtitle),
        child,
      ],
    ),
  );

  Widget metric(
    String label,
    dynamic value,
    IconData icon,
    Color color,
    String note,
  ) => DashboardMetric(
    label: label,
    value: '$value',
    icon: icon,
    accent: color,
    note: note,
    dense: true,
    labelFirst: widget.page <= 3,
  );

  void officeHelp() => showFamilyOfficeDialog(
    context,
    FamilyOfficeReason.link,
    submit: widget.submit,
  );

  @override
  Widget build(BuildContext context) => data(
    widget.page == 0 ? '$base/dashboard/overview' : '$base/overview',
    (overview) {
      final children = recordList(overview['children']);
      final officeReply = recordMap(
        overview['unreadOfficeReply'] ?? overview['latestOfficeReply'],
      );
      final matches = children.where((c) => '${c['id']}' == widget.childId);
      final selected = matches.isNotEmpty
          ? matches.first
          : children.firstOrNull;
      final unavailableSelection = widget.childId != null && matches.isEmpty;
      final visibleProfile =
          profileId != null &&
          children.any((child) => '${child['id']}' == profileId);
      final controls = Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (children.isNotEmpty)
            SizedBox(
              width: 270,
              child: DropdownButtonFormField<String>(
                key: ValueKey('child-${selected?['id']}'),
                initialValue: '${selected!['id']}',
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Selected child',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                items: children
                    .map(
                      (c) => DropdownMenuItem(
                        value: '${c['id']}',
                        child: Text(
                          recordText(c['fullName']),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (id) {
                  if (id == null) return;
                  setState(() {
                    if (profileId != null) profileId = id;
                    sessionPage = 1;
                  });
                  widget.onChildSelected(id);
                },
              ),
            ),
          OutlinedButton.icon(
            onPressed: officeHelp,
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Request child link'),
          ),
        ],
      );
      return stack([
        if (unavailableSelection || (profileId != null && !visibleProfile))
          const TeacherNotice(
            'The previously selected child is no longer available in this family account. Choose an available child or contact your school office.',
            warning: true,
          ),
        if (widget.page == 0 ||
            widget.page == 2 ||
            widget.page == 3 ||
            widget.page == 4 ||
            widget.page == 5 ||
            widget.page == 6 ||
            widget.page == 8 ||
            widget.page == 9 ||
            (widget.page == 1 && !visibleProfile))
          LayoutBuilder(
            builder: (context, constraints) {
              final heading = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    switch (widget.page) {
                      0 => 'Dashboard',
                      2 => 'Attendance',
                      3 => "Qur'an Progress",
                      4 => 'School updates',
                      5 => 'Payments',
                      6 => 'Support',
                      8 => 'Academic Progress',
                      9 => 'Reports',
                      _ => 'My Children',
                    },
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(switch (widget.page) {
                    0 => "Your child's learning, updates and school services.",
                    4 => 'Stay informed with updates from your madrasa.',
                    5 => "View your child's invoices and payment records.",
                    2 =>
                      "View your child's attendance and school-recorded notes.",
                    3 =>
                      'Follow reading, memorisation and revision recorded by the teacher.',
                    6 =>
                      "Find answers and get help with your family's account.",
                    8 => "Follow your child's published assessment results.",
                    9 =>
                      "View and download your child's published learning reports.",
                    _ => "Follow your child's learning in one place.",
                  }, style: const TextStyle(color: muted, fontSize: 16)),
                ],
              );
              return constraints.maxWidth >= 880
                  ? Row(
                      children: [
                        Expanded(child: heading),
                        const SizedBox(width: 20),
                        Flexible(child: controls),
                      ],
                    )
                  : stack([heading, controls]);
            },
          )
        else
          controls,
        if (widget.page == 0 && officeReply['officeReply'] != null)
          SurfacePanel(
            child: ExpansionTile(
              key: ValueKey('office-reply-${officeReply['id']}'),
              tilePadding: EdgeInsets.zero,
              leading: const Icon(Icons.mark_email_read_outlined, color: blue),
              title: Text(
                officeReply['replyRead'] == false
                    ? 'Unread office reply'
                    : 'Latest office reply',
              ),
              subtitle: Text(
                [
                  'Request #${officeReply['id']}',
                  if (FamilyOfficeReason.values
                          .where((v) => v.name == officeReply['reason'])
                          .firstOrNull
                      case final reason?)
                    reason.title,
                  if (officeReply['studentId'] == null)
                    'Family account'
                  else
                    recordText(
                      children
                          .where(
                            (c) =>
                                c['id'].toString() ==
                                officeReply['studentId'].toString(),
                          )
                          .firstOrNull?['fullName'],
                      'Child request',
                    ),
                  shortDate(officeReply['updatedAt']),
                ].join(' · '),
              ),
              children: [
                OfficeReplyDetails(
                  reply: officeReply,
                  markRead: widget.submit,
                  onRead: () => setState(() => replyRevision++),
                ),
              ],
            ),
          ),
        if (widget.page == 6)
          ParentSupport(
            submit: widget.submit,
            guardian: recordMap(overview['guardian']),
            onRequestLink: officeHelp,
            onOpen: (page) =>
                widget.onOpen(page, childId: selected?['id']?.toString()),
            hasChild: selected != null,
          )
        else if (widget.page == 4)
          TeacherData(
            load: widget.load,
            path: '/api/parent-portal/announcements',
            refreshToken: widget.refreshToken,
            builder: (rows) => ParentSchoolUpdates(
              notices: recordList(rows),
              childName: selected == null
                  ? null
                  : recordText(selected['fullName']),
              onOpen: (page) =>
                  widget.onOpen(page, childId: selected?['id']?.toString()),
            ),
          )
        else if (children.isEmpty)
          const EmptyRecords(
            'No children are linked yet. Please contact the school office.',
          )
        else if (widget.page == 0)
          dashboard(overview, selected!)
        else if (widget.page == 1)
          !visibleProfile ? childSummary(selected!) : profile(profileId!)
        else if (widget.page == 2)
          attendance('${selected!['id']}')
        else if (widget.page == 3)
          quran('${selected!['id']}', classTeacherContact(selected))
        else if (widget.page == 9)
          ParentReports(
            submit: widget.submit,
            load: widget.load,
            childId: '${selected!['id']}',
            onThreadReady: widget.onThreadReady,
            teacherLink: widget.openTeacherThread == null
                ? null
                : (onOpened) => _FamilyClassTeacherLink(
                    childId: '${selected['id']}',
                    teacher: recordMap(
                      recordMap(selected['currentClass'])['teacher'],
                    ),
                    open: widget.openTeacherThread!,
                    onReady: (_, thread) => onOpened(thread),
                  ),
            onOpen: (page) => widget.onOpen(page, childId: '${selected['id']}'),
            refreshToken: widget.refreshToken,
          )
        else if (widget.page == 8)
          ParentAcademics(
            load: widget.load,
            childId: '${selected!['id']}',
            childName: recordText(selected['fullName']),
            teacherContact: classTeacherContact(selected),
            onOpen: (page) => widget.onOpen(page, childId: '${selected['id']}'),
            refreshToken: widget.refreshToken,
          )
        else if (widget.page == 5)
          ParentPayments(
            key: ValueKey(selected!['id']),
            childId: '${selected['id']}',
            load: widget.load,
            refreshToken: widget.refreshToken,
            onOpen: (page) => widget.onOpen(page, childId: '${selected['id']}'),
          ),
        if (widget.page == 6 && widget.submit != null)
          OfficeRequestsPanel(
            load: widget.load,
            markRead: widget.submit,
            refreshToken: widget.refreshToken,
          ),
        if (widget.page == 0 && children.isEmpty) familyAccount(overview),
        if (widget.page > 4 &&
            widget.page != 5 &&
            widget.page != 6 &&
            widget.page != 8 &&
            widget.page != 9)
          const _FamilyBanner(),
      ]);
    },
    revision: widget.page == 0 ? replyRevision : 0,
  );

  Widget familyAccount(Map<String, dynamic> overview) => FamilySection(
    title: 'Family account',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FamilyIdentityCard(
          number: recordMap(overview['guardian'])['familyLoginId'] as String?,
          embedded: true,
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => showFamilyOfficeDialog(
            context,
            FamilyOfficeReason.familyNumber,
            submit: widget.submit,
          ),
          icon: const Icon(Icons.support_agent_outlined),
          label: const Text('Contact school office'),
        ),
      ],
    ),
  );

  Widget dashboard(Map<String, dynamic> overview, Map<String, dynamic> child) {
    final id = '${child['id']}';
    void open(int page) => widget.onOpen(page, childId: id);
    final rate = recordMap(child['attendance'])['rate'];
    final quran = recordMap(child['quran']);
    final hasQuran = quran['percent'] != null;
    final campus = recordText(
      recordMap(child['branch'])['name'],
      'Campus not recorded',
    );
    final recordedMonth = DateTime.tryParse("${overview['month']}-01");
    final local = MaterialLocalizations.of(context);
    final total = quran['totalAyahs'];
    final count = quran['memorisedAyahs'];
    final notices = recordList(overview['announcements']);
    final notice = notices.firstOrNull;
    final unreadThread = child['unreadTeacherThreadId']?.toString();
    const violet = Color(0xFF6941A5);
    Widget link(
      int page,
      String title,
      String note,
      String action,
      IconData icon,
      Color accent, {
      VoidCallback? onTap,
    }) => LayoutBuilder(
      builder: (context, box) => ListTile(
        contentPadding: EdgeInsets.zero,
        onTap: onTap ?? () => open(page),
        leading: CircleAvatar(
          backgroundColor: accent.withValues(alpha: .1),
          child: Icon(icon, color: accent),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, color: ink),
        ),
        subtitle: Text(note),
        trailing:
            box.maxWidth >= 510 * MediaQuery.textScalerOf(context).scale(1)
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    action,
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              )
            : const Icon(Icons.chevron_right),
      ),
    );
    return stack([
      if (unreadThread != null && widget.onThreadReady != null)
        SurfacePanel(
          child: link(
            7,
            'Unread teacher message',
            "About ${recordText(child['fullName'])} · Open conversation",
            'Read message',
            Icons.mark_chat_unread_outlined,
            blue,
            onTap: () => widget.onThreadReady!(id, unreadThread),
          ),
        ),
      if (recordNumber(recordMap(child['attendance'])['LATE']) > 0)
        SurfacePanel(
          child: link(
            2,
            'Late arrival recorded',
            "See this month's attendance and school notes for ${recordText(child['fullName'])}.",
            'View attendance',
            Icons.schedule,
            gold,
          ),
        ),
      _ChildActionGrid(
        columns: 4,
        children: [
          metric(
            'Attendance',
            rate == null ? 'No records' : '$rate%',
            Icons.calendar_month_outlined,
            blue,
            recordedMonth == null
                ? 'Recorded days'
                : local.formatMonthYear(recordedMonth),
          ),
          metric(
            "Recorded Qur'an",
            hasQuran ? "${quran['percent']}%" : 'No records',
            Icons.menu_book_outlined,
            forest,
            hasQuran && count is int && total is int
                ? '$count of ${local.formatDecimal(total)} ayahs'
                : 'Independent memorisation',
          ),
          metric(
            'Current class',
            recordText(recordMap(child['currentClass'])['name'], 'Unassigned'),
            Icons.school_outlined,
            gold,
            campus,
          ),
          DashboardMetric(
            label: 'Student status',
            value: friendlyStatus(child['status']),
            icon: Icons.verified_user_outlined,
            accent: violet,
            dense: true,
            labelFirst: true,
            action: TextButton(
              onPressed: () => open(1),
              child: const Text('View profile'),
            ),
          ),
        ],
      ),
      PanelColumns(
        first: FamilySection(
          title: 'Learning overview',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StudentIdentity(child, subtitle: campus),
              const SizedBox(height: 10),
              const Divider(height: 1),
              link(
                3,
                "Qur'an progress",
                hasQuran && count != null
                    ? '$count ayahs recorded as independently memorised'
                    : 'No memorisation records are available for this child yet.',
                'View progress',
                Icons.menu_book_outlined,
                forest,
              ),
              const Divider(height: 1),
              link(
                8,
                'Academic progress',
                'See published assessment results',
                'View results',
                Icons.insights_outlined,
                violet,
              ),
              const Divider(height: 1),
              link(
                9,
                'Learning reports',
                'View school-published reports',
                'View reports',
                Icons.description_outlined,
                gold,
              ),
              const SizedBox(height: 8),
              const TeacherNotice(
                "Qur'an progress reflects independent memorisation recorded by the teacher.",
              ),
            ],
          ),
        ),
        second: stack([
          FamilySection(
            title: 'School updates',
            action: TextButton(
              onPressed: () => open(4),
              child: const Text('View all'),
            ),
            child: notice == null
                ? const Text('No published notices for your family.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const TeacherTag('School notice'),
                          Text(
                            shortDate(notice['publishAt']),
                            style: const TextStyle(color: muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        recordText(notice['title']),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: ink, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        recordText(notice['message']),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
          ),
          familyAccount(overview),
        ]),
      ),
      FamilySection(
        title: 'Quick access',
        child: _ChildActionGrid(
          columns: 4,
          children: [
            for (final action in [
              (2, 'Attendance', Icons.calendar_month_outlined),
              (5, 'Payments', Icons.account_balance_wallet_outlined),
              (7, 'Messages', Icons.chat_bubble_outline),
              (6, 'Support', Icons.headset_mic_outlined),
            ])
              OutlinedButton.icon(
                onPressed: () => open(action.$1),
                icon: Icon(action.$3),
                label: Text(action.$2),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
              ),
          ],
        ),
      ),
    ]);
  }

  Widget childSummary(Map<String, dynamic> child) {
    final id = '${child['id']}';
    final classInfo = recordMap(child['currentClass']);
    final group = recordText(classInfo['name'], 'No class assigned');
    final campus = recordText(
      recordMap(child['branch'])['name'],
      'Not recorded',
    );
    final number = recordText(child['admissionNo'], '');
    final attendance = recordMap(child['attendance'])['rate'];
    final memorisation = recordMap(child['quran'])['percent'];
    const violet = Color(0xFF6941A5);
    Widget action(
      int page,
      String title,
      String hint,
      IconData icon,
      Color color, {
      bool plain = false,
    }) {
      return Material(
        color: plain ? Colors.white : color.withValues(alpha: .07),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color.withValues(alpha: .23)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => widget.onOpen(page, childId: id),
          child: Container(
            constraints: BoxConstraints(minHeight: plain ? 76 : 96),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(icon, color: color, size: 27),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: ink,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hint,
                        style: const TextStyle(color: muted, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, size: 20, color: ink),
              ],
            ),
          ),
        ),
      );
    }

    Widget field(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: muted)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: ink,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );

    return stack([
      _ChildActionGrid(
        columns: 4,
        children: [
          metric(
            'Attendance',
            attendance == null ? 'No records' : '$attendance%',
            Icons.calendar_month_outlined,
            blue,
            'This month',
          ),
          metric(
            'Recorded memorisation',
            memorisation == null ? 'No records' : '$memorisation%',
            Icons.menu_book_outlined,
            forest,
            'Independent ayahs recorded',
          ),
          metric(
            'Student status',
            friendlyStatus(child['status']),
            Icons.how_to_reg_outlined,
            violet,
            'Current enrolment',
          ),
          metric(
            'Academic year',
            recordText(classInfo['academicYear'], 'Unassigned'),
            Icons.event_outlined,
            gold,
            "Selected child's year",
          ),
        ],
      ),
      PanelColumns(
        first: FamilySection(
          title: 'Child profile',
          child: stack([
            StudentIdentity(child, subtitle: '$group / $campus'),
            const Divider(height: 1),
            Row(
              children: [
                Expanded(
                  child: field(
                    'Student number',
                    number.isEmpty ? 'Not recorded' : number,
                  ),
                ),
                if (number.isNotEmpty)
                  IconButton(
                    tooltip: 'Copy student number',
                    icon: const Icon(Icons.copy_outlined),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      var message = 'Student number copied';
                      try {
                        await Clipboard.setData(ClipboardData(text: number));
                      } catch (_) {
                        message = 'Could not copy the student number';
                      }
                      if (mounted && messenger.mounted) {
                        messenger.showSnackBar(
                          SnackBar(content: Text(message)),
                        );
                      }
                    },
                  ),
              ],
            ),
            const Divider(height: 1),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: field('Teaching group', group)),
                const SizedBox(width: 16),
                Expanded(child: field('Campus', campus)),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () {
                  widget.onChildSelected(id);
                  setState(() => profileId = id);
                },
                icon: const Icon(Icons.person_outline),
                label: const Text('View profile'),
              ),
            ),
          ]),
        ),
        second: FamilySection(
          title: 'Learning & reports',
          child: stack([
            Text(
              'For ${recordText(child['fullName'])}',
              style: const TextStyle(color: muted, fontSize: 16),
            ),
            _ChildActionGrid(
              columns: 2,
              children: [
                action(
                  3,
                  "Qur'an Progress",
                  'View recorded learning',
                  Icons.menu_book_outlined,
                  forest,
                ),
                action(
                  8,
                  'Academic Progress',
                  'See subject progress',
                  Icons.insights_outlined,
                  violet,
                ),
                action(
                  2,
                  'Attendance',
                  'View attendance records',
                  Icons.calendar_month_outlined,
                  blue,
                ),
                action(
                  9,
                  'Reports',
                  'View published reports',
                  Icons.description_outlined,
                  gold,
                ),
              ],
            ),
          ]),
        ),
      ),
      FamilySection(
        title: 'Parent services',
        child: _ChildActionGrid(
          columns: 3,
          children: [
            action(
              7,
              'Messages',
              'Contact your madrasa',
              Icons.chat_bubble_outline,
              ink,
              plain: true,
            ),
            action(
              5,
              'Payments',
              'View payment information',
              Icons.account_balance_wallet_outlined,
              ink,
              plain: true,
            ),
            action(
              6,
              'Support',
              'Get help',
              Icons.headset_mic_outlined,
              ink,
              plain: true,
            ),
          ],
        ),
      ),
    ]);
  }

  Widget detail(String label, dynamic value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(color: muted)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(recordText(value), style: const TextStyle(color: ink)),
        ),
      ],
    ),
  );

  Widget profile(String id) => data('$base/children/$id/profile', (result) {
    final child = recordMap(result['student']),
        guardian = recordMap(result['guardian']);
    final classInfo = recordMap(child['currentClass']);
    return stack([
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => profileId = null),
          icon: const Icon(Icons.arrow_back),
          label: const Text('All children'),
        ),
      ),
      panel(
        'Child profile',
        StudentIdentity(
          child,
          subtitle:
              '${recordText(classInfo['name'])} | ${friendlyStatus(child['status'])}',
        ),
      ),
      PanelColumns(
        first: panel(
          'Profile summary',
          stack([
            detail('Full name', child['fullName']),
            detail('Date of birth', shortDate(child['dob'])),
            detail('Gender', friendlyStatus(child['gender'])),
            detail('Student number', child['admissionNo']),
            detail('Joined', shortDate(child['joinedOn'])),
            detail('Campus', recordMap(child['branch'])['name']),
            OutlinedButton(
              onPressed: () => showFamilyOfficeDialog(
                context,
                FamilyOfficeReason.childCorrection,
                submit: widget.submit,
                studentId: id,
              ),
              child: const Text('Request a correction'),
            ),
          ]),
        ),
        second: panel(
          'Enrolment & guardian',
          stack([
            detail('Class', classInfo['name']),
            detail('Academic year', classInfo['academicYear']),
            detail(
              'Class teacher',
              recordMap(classInfo['teacher'])['fullName'],
            ),
            detail('Guardian', guardian['fullName']),
            detail('Relationship', guardian['relationship']),
            detail('Your email', guardian['email']),
            detail('Your phone', guardian['phone']),
          ]),
        ),
      ),
      StudentCourseProgress(data: recordMap(result['courseProgress'])),
      panel(
        'Current timetable',
        recordList(result['timetable']).isEmpty
            ? const EmptyRecords(
                'No current timetable has been published for this class.',
              )
            : RecordTable(
                columns: const ['Day', 'Time', 'Subject', 'Room'],
                rows: [
                  for (final slot in recordList(result['timetable']))
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            teachingDays[(recordNumber(
                                      slot['weekday'],
                                    ).toInt() -
                                    1)
                                .clamp(0, 6)],
                          ),
                        ),
                        DataCell(
                          Text('${slot['startsAt']} - ${slot['endsAt']}'),
                        ),
                        DataCell(Text(recordText(slot['subject']))),
                        DataCell(Text(recordText(slot['room']))),
                      ],
                    ),
                ],
              ),
      ),
    ]);
  });

  Widget attendance(String id) => stack([
    Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: month.year <= 2000 && month.month == 1
                    ? null
                    : () => setState(
                        () => month = DateTime(month.year, month.month - 1),
                      ),
                icon: const Icon(Icons.chevron_left),
              ),
              Flexible(
                child: Text(
                  MaterialLocalizations.of(context).formatMonthYear(month),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: month.year >= 2100 && month.month == 12
                    ? null
                    : () => setState(
                        () => month = DateTime(month.year, month.month + 1),
                      ),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        OutlinedButton(
          onPressed: () => setState(
            () => month = DateTime(DateTime.now().year, DateTime.now().month),
          ),
          child: const Text('This month'),
        ),
      ],
    ),
    data(
      '$base/children/$id/attendance?month=$monthKey',
      (result) {
        final summary = recordMap(result['summary']),
            rows = recordList(result['records']);
        final teacher = recordMap(
          recordMap(recordMap(result['student'])['currentClass'])['teacher'],
        );
        return stack([
          _ChildActionGrid(
            columns: 4,
            children: [
              metric(
                'Present',
                summary['PRESENT'],
                Icons.groups_outlined,
                forest,
                'Recorded on time',
              ),
              metric(
                'Absent',
                summary['ABSENT'],
                Icons.close,
                const Color(0xFFC44C68),
                'Recorded absences',
              ),
              metric(
                'Late',
                summary['LATE'],
                Icons.schedule,
                gold,
                'Counts as attended',
              ),
              metric(
                'Excused',
                summary['EXCUSED'],
                Icons.event_available_outlined,
                blue,
                'Excluded from attendance rate',
              ),
            ],
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final calendar = FamilySection(
                title: 'Attendance calendar',
                child: FamilyAttendanceCalendar(
                  month: month,
                  records: rows,
                  tiled: true,
                ),
              );
              final details = stack([
                FamilySection(
                  title: 'Recent attendance & notes',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (rows.isEmpty) ...[
                        const Icon(
                          Icons.event_note_outlined,
                          size: 48,
                          color: muted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No records this month',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Text(
                          'School-recorded attendance will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: muted),
                        ),
                      ] else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final row in rows)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 8,
                                    children: [
                                      Text(shortDate(row['date'])),
                                      TeacherTag(
                                        friendlyStatus(row['status']),
                                        color: attendanceColor(row['status']),
                                      ),
                                    ],
                                  ),
                                  if (row['reason'] != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(recordText(row['reason'])),
                                    ),
                                  if (row['checkInTime'] != null)
                                    Text('Arrival: ${row['checkInTime']}'),
                                  const Divider(color: line),
                                ],
                              ),
                          ],
                        ),
                      if (rows.isNotEmpty &&
                          widget.openTeacherThread != null &&
                          widget.onThreadReady != null)
                        _FamilyClassTeacherLink(
                          key: ValueKey((id, teacher['id'])),
                          childId: id,
                          teacher: teacher,
                          open: widget.openTeacherThread!,
                          onReady: widget.onThreadReady!,
                        ),
                      const SizedBox(height: 12),
                      Center(
                        child: OutlinedButton.icon(
                          onPressed: () => setState(() => attendanceRevision++),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Refresh records'),
                        ),
                      ),
                    ],
                  ),
                ),
                FamilySection(
                  title: 'Attendance guide',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final item in const [
                        (
                          Icons.remove,
                          muted,
                          'Unmarked dates',
                          'No record, not an absence or a school holiday.',
                        ),
                        (Icons.schedule, gold, 'Late', 'Counts as attended.'),
                        (
                          Icons.event_available_outlined,
                          blue,
                          'Excused',
                          'Excluded from the attendance rate.',
                        ),
                      ])
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(item.$1, color: item.$2),
                          title: Text(item.$3),
                          subtitle: Text(item.$4),
                        ),
                      const Divider(color: line),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          const Text(
                            'Need a correction?',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => showFamilyOfficeDialog(
                              context,
                              FamilyOfficeReason.attendance,
                              submit: widget.submit,
                              studentId: id,
                            ),
                            icon: const Icon(Icons.headset_mic_outlined),
                            label: const Text('Contact school office'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ]);
              if (constraints.maxWidth < 920) return stack([details, calendar]);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: calendar),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: details),
                ],
              );
            },
          ),
        ]);
      },
      revision: attendanceRevision,
    ),
  ]);

  Widget? classTeacherContact(Map<String, dynamic> child) {
    final open = widget.openTeacherThread, ready = widget.onThreadReady;
    if (open == null || ready == null) return null;
    final teacher = recordMap(recordMap(child['currentClass'])['teacher']);
    return _FamilyClassTeacherLink(
      key: ValueKey((child['id'], teacher['id'])),
      childId: '${child['id']}',
      teacher: teacher,
      open: open,
      onReady: ready,
    );
  }

  Widget quran(String id, Widget? teacherContact) => data(
    '$base/children/$id/quran?page=$sessionPage${historyActivity == null ? '' : '&activity=$historyActivity'}',
    (result) {
      final latest = recordMap(result['latestSession']),
          chapters = recordList(result['chapters']);
      String chapterName(dynamic chapterId) => recordText(
        chapters
            .where((c) => '${c['id']}' == '$chapterId')
            .firstOrNull?['name'],
        'Surah $chapterId',
      );
      return stack([
        _ChildActionGrid(
          columns: 4,
          children: [
            metric(
              'Memorised ayahs',
              result['memorisedAyahs'],
              Icons.menu_book_outlined,
              forest,
              'Independent, unique ayahs',
            ),
            metric(
              'Recorded memorisation',
              '${result['percent']}%',
              Icons.bar_chart,
              gold,
              "${result['memorisedAyahs']} of ${MaterialLocalizations.of(context).formatDecimal(recordNumber(result['totalAyahs']).toInt())} ayahs",
            ),
            metric(
              'Learning sessions',
              result['totalSessions'] ??
                  recordMap(result['meta'])['totalItems'],
              Icons.history,
              blue,
              'Reading, memorisation and revision',
            ),
            metric(
              'Last recorded',
              latest.isEmpty ? 'No sessions' : shortDate(latest['learnedOn']),
              Icons.event_outlined,
              const Color(0xFF6941A5),
              'Recorded by the teacher',
            ),
          ],
        ),
        PanelColumns(
          firstFlex: 2,
          first: FamilySection(
            title: 'Surah & Juz progress',
            child: stack([
              Wrap(
                spacing: 12,
                children: [
                  ChoiceChip(
                    label: const Text('By Juz'),
                    selected: !bySurah,
                    onSelected: (_) => setState(() => bySurah = false),
                  ),
                  ChoiceChip(
                    label: const Text('By Surah'),
                    selected: bySurah,
                    onSelected: (_) => setState(() => bySurah = true),
                  ),
                ],
              ),
              Text(
                bySurah
                    ? 'Select a Surah to view its recorded progress.'
                    : 'Select a Juz to view its recorded progress.',
                style: const TextStyle(color: muted),
              ),
              LayoutBuilder(
                builder: (context, box) {
                  final items = bySurah ? chapters : recordList(result['juzs']);
                  final columns =
                      ((box.maxWidth + 6) /
                              ((bySurah ? 140 : 48) *
                                  MediaQuery.textScalerOf(context).scale(1)))
                          .floor()
                          .clamp(1, bySurah ? 4 : 10);
                  return Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final item in items)
                        SizedBox(
                          width: (box.maxWidth - (columns - 1) * 6) / columns,
                          child: _CoverageTile(item: item, surah: bySurah),
                        ),
                    ],
                  );
                },
              ),
              const Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  _CoverageKey(Icons.remove, muted, 'No independent record'),
                  _CoverageKey(
                    Icons.timelapse,
                    forest,
                    'Memorisation recorded',
                  ),
                  _CoverageKey(
                    Icons.check_circle,
                    forest,
                    'All ayahs recorded',
                  ),
                ],
              ),
            ]),
          ),
          second: FamilySection(
            title: 'Latest learning session',
            child: stack([
              if (latest.isEmpty)
                const _SessionEmpty(
                  icon: Icons.event_note_outlined,
                  title: 'No sessions recorded yet',
                  hint:
                      "Your child's recorded learning sessions will appear here.",
                )
              else ...[
                Text(
                  chapterName(latest['surahId']),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                detail('Ayahs', '${latest['ayahFrom']} - ${latest['ayahTo']}'),
                detail('Activity', learningActivities[latest['activity']]),
                detail(
                  'Observation',
                  learningObservations[latest['observation']],
                ),
                detail('Teacher', recordMap(latest['teacher'])['fullName']),
                detail('Date', shortDate(latest['learnedOn'])),
                const TeacherNotice(
                  'Reading and revision are recorded separately. Only independent memorisation contributes to this tracker.',
                ),
              ],
              const Divider(height: 1),
              const Center(
                child: Text(
                  'Questions about progress?',
                  style: TextStyle(color: ink, fontWeight: FontWeight.w700),
                ),
              ),
              Center(
                child:
                    teacherContact ??
                    OutlinedButton.icon(
                      onPressed: () => widget.onOpen(7, childId: id),
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text('Open Messages'),
                    ),
              ),
            ]),
          ),
        ),
        FamilySection(
          title: 'Learning history',
          action: TeacherTag(
            "${recordMap(result['meta'])['totalItems']} sessions",
          ),
          child: stack([
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final filter in <String?, String>{
                  null: 'All',
                  ...learningActivities,
                }.entries)
                  ChoiceChip(
                    label: Text(filter.value),
                    selected: historyActivity == filter.key,
                    onSelected: (_) => setState(() {
                      historyActivity = filter.key;
                      sessionPage = 1;
                    }),
                  ),
              ],
            ),
            if (recordList(result['sessions']).isEmpty)
              _SessionEmpty(
                icon: Icons.history,
                title: historyActivity == null
                    ? 'No learning history yet'
                    : 'No ${learningActivities[historyActivity]?.toLowerCase()} sessions on this page',
                hint: 'Sessions recorded by the teacher will appear here.',
              )
            else
              RecordTable(
                columns: const [
                  'Date',
                  'Surah / ayahs',
                  'Activity',
                  'Observation',
                ],
                rows: [
                  for (final s in recordList(result['sessions']))
                    DataRow(
                      cells: [
                        DataCell(Text(shortDate(s['learnedOn']))),
                        DataCell(
                          Text(
                            '${chapterName(s['surahId'])} | ${s['ayahFrom']}-${s['ayahTo']}',
                          ),
                        ),
                        DataCell(
                          Text(recordText(learningActivities[s['activity']])),
                        ),
                        DataCell(
                          Text(
                            recordText(learningObservations[s['observation']]),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            if (sessionPage > 1 ||
                recordNumber(recordMap(result['meta'])['totalPages']) > 1)
              Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: sessionPage > 1
                        ? () => setState(() => sessionPage--)
                        : null,
                    child: const Text('Previous'),
                  ),
                  Text('Page $sessionPage'),
                  OutlinedButton(
                    onPressed:
                        sessionPage <
                            recordNumber(
                              recordMap(result['meta'])['totalPages'],
                            )
                        ? () => setState(() => sessionPage++)
                        : null,
                    child: const Text('Next'),
                  ),
                ],
              ),
            const Divider(height: 1),
            const Text(
              "Progress reflects the teacher's recorded entries.",
              style: TextStyle(color: muted),
            ),
          ]),
        ),
      ]);
    },
  );
}

class _FamilyClassTeacherLink extends StatefulWidget {
  const _FamilyClassTeacherLink({
    super.key,
    required this.childId,
    required this.teacher,
    required this.open,
    required this.onReady,
  });
  final String childId;
  final Map<String, dynamic> teacher;
  final Future<String> Function(String, String) open;
  final void Function(String, String) onReady;
  @override
  State<_FamilyClassTeacherLink> createState() =>
      _FamilyClassTeacherLinkState();
}

class _FamilyClassTeacherLinkState extends State<_FamilyClassTeacherLink> {
  bool loading = false, failed = false;
  Future<void> open() async {
    if (loading) return;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final thread = await widget.open(
        widget.childId,
        widget.teacher['id'].toString(),
      );
      if (mounted) widget.onReady(widget.childId, thread);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => widget.teacher['id'] == null
      ? const Text(
          'No class teacher is assigned. Contact the school office for help.',
        )
      : Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OutlinedButton.icon(
              onPressed: loading ? null : open,
              icon: const Icon(Icons.chat_bubble_outline),
              label: Text(
                loading ? 'Opening conversation...' : 'Ask class teacher',
              ),
            ),
            Text(
              'Current class teacher: ${recordText(widget.teacher['fullName'])}',
              style: const TextStyle(color: muted),
            ),
            if (failed)
              const Text(
                'Could not open this conversation. Check your connection and try again. If the class teacher has changed, refresh the page.',
              ),
          ],
        );
}

Color attendanceColor(dynamic status) => switch (status) {
  'PRESENT' => forest,
  'LATE' => gold,
  'ABSENT' => const Color(0xFFC44C68),
  'EXCUSED' => blue,
  _ => muted,
};

class FamilyAttendanceCalendar extends StatelessWidget {
  const FamilyAttendanceCalendar({
    super.key,
    required this.month,
    required this.records,
    this.tiled = false,
  });
  final DateTime month;
  final List<Map<String, dynamic>> records;
  final bool tiled;
  IconData statusIcon(dynamic status) => switch (status) {
    'PRESENT' => Icons.check_circle_outline,
    'ABSENT' => Icons.cancel_outlined,
    'LATE' => Icons.schedule,
    'EXCUSED' => Icons.event_available_outlined,
    _ => Icons.remove,
  };
  @override
  Widget build(BuildContext context) {
    final offset = DateTime(month.year, month.month).weekday % 7;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final statuses = {
      for (final row in records)
        recordText(row['date']).split('T').first: row['status'],
    };
    return Column(
      children: [
        Row(
          children: [
            for (final day in const [
              'Sun',
              'Mon',
              'Tue',
              'Wed',
              'Thu',
              'Fri',
              'Sat',
            ])
              Expanded(
                child: Text(
                  day,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: muted, fontSize: tiled ? 14 : 11),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        for (var week = 0; week < ((days + offset) / 7).ceil(); week++)
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final day = week * 7 + col - offset + 1;
                      if (day < 1 || day > days) {
                        if (tiled) {
                          return Container(
                            height: 58,
                            margin: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: const Color(0xfff6f7fa),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: line),
                            ),
                          );
                        }
                        return const SizedBox(height: 44);
                      }
                      final key =
                          '${month.year}-${month.month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
                      final status = statuses[key];
                      final label = status == null
                          ? 'No record'
                          : friendlyStatus(status);
                      if (tiled) {
                        final color = status == null
                            ? muted
                            : attendanceColor(status);
                        return Semantics(
                          label: '$key: $label',
                          excludeSemantics: true,
                          child: Tooltip(
                            message: label,
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 58),
                              margin: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: .08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: color.withValues(alpha: .22),
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$day',
                                    style: const TextStyle(
                                      color: ink,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Icon(
                                    statusIcon(status),
                                    size: 16,
                                    color: color,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }
                      return Semantics(
                        label: '$key: $label',
                        child: Tooltip(
                          message: label,
                          child: Container(
                            height: 38,
                            margin: const EdgeInsets.all(3),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: status == null
                                  ? Colors.transparent
                                  : attendanceColor(
                                      status,
                                    ).withValues(alpha: .13),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Text(
                              '$day',
                              style: TextStyle(
                                color: status == null
                                    ? muted
                                    : attendanceColor(status),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            for (final status in const ['PRESENT', 'ABSENT', 'LATE', 'EXCUSED'])
              if (tiled)
                _CoverageKey(
                  statusIcon(status),
                  attendanceColor(status),
                  friendlyStatus(status),
                )
              else
                TeacherTag(
                  friendlyStatus(status),
                  color: attendanceColor(status),
                ),
            const Text(
              'Unmarked: no record',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          ],
        ),
        if (tiled) ...[
          const Divider(height: 24, color: line),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Unmarked dates have no attendance record.',
              style: TextStyle(color: muted),
            ),
          ),
        ],
      ],
    );
  }
}

class _ChildActionGrid extends StatelessWidget {
  const _ChildActionGrid({required this.columns, required this.children});
  final int columns;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = 12.0;
      final count = ((box.maxWidth + gap) / 230).floor().clamp(1, columns);
      final width = (box.maxWidth - gap * (count - 1)) / count;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class _CoverageKey extends StatelessWidget {
  const _CoverageKey(this.icon, this.color, this.label);
  final IconData icon;
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: color, size: 16),
      const SizedBox(width: 4),
      Flexible(
        child: Text(label, style: const TextStyle(color: muted)),
      ),
    ],
  );
}

class _CoverageTile extends StatelessWidget {
  const _CoverageTile({required this.item, required this.surah});
  final Map<String, dynamic> item;
  final bool surah;
  @override
  Widget build(BuildContext context) {
    final count = recordNumber(item['memorisedAyahs']).toInt();
    final total = recordNumber(item['ayahCount'] ?? item['totalAyahs']).toInt();
    final title = surah
        ? "${item['id']}. ${item['name']}"
        : "Juz ${item['number']}";
    final description = total > 0
        ? '$count of $total ayahs independently memorised'
        : 'Coverage unavailable';
    return Tooltip(
      message: '$title: $description',
      child: Material(
        color: count > 0
            ? forest.withValues(alpha: .09)
            : const Color(0xFFF2F4F7),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: line),
          borderRadius: BorderRadius.circular(8),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(title),
              content: Text(description),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
            child: Column(
              children: [
                Text(
                  surah ? title : "${item['number']}",
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Icon(
                  total > 0 && count == total
                      ? Icons.check_circle
                      : count > 0
                      ? Icons.timelapse
                      : Icons.remove,
                  size: 16,
                  color: count > 0 ? forest : muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SessionEmpty extends StatelessWidget {
  const _SessionEmpty({
    required this.icon,
    required this.title,
    required this.hint,
  });
  final IconData icon;
  final String title, hint;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: const Color(0xFFEDF3FB),
          child: Icon(icon, size: 36, color: muted),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          hint,
          textAlign: TextAlign.center,
          style: const TextStyle(color: muted),
        ),
      ],
    ),
  );
}

class _FamilyBanner extends StatelessWidget {
  const _FamilyBanner();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      gradient: const LinearGradient(
        colors: [Color(0xFFF8EFDD), Color(0xFFFFFCF6)],
      ),
    ),
    child: const Wrap(
      spacing: 20,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(Icons.menu_book_outlined, color: gold, size: 36),
        Text(
          'Knowledge. Character. Brighter lives.',
          style: TextStyle(
            fontFamily: 'NotoSerifDisplay',
            color: ink,
            fontSize: 18,
          ),
        ),
        Text(
          'Together, supporting your child\'s learning.',
          style: TextStyle(color: muted, fontSize: 12),
        ),
      ],
    ),
  );
}
