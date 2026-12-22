import 'package:flutter/material.dart';
import 'design_tokens.dart';
import 'school_updates_page.dart';

import 'keyboard_scrolling.dart';
import 'page_selection.dart';
import 'api_client.dart';
import 'accountant_page.dart';
import 'finance_operations_page.dart';
import 'finance_reports_page.dart';
import 'app_state.dart';
import 'app_layout.dart';
import 'dashboard_views.dart';
import 'foundation_ui.dart';
import 'dashboard_components.dart';
import 'workspace_chrome.dart';
import 'workspace_flow.dart';
import 'learning_record_links.dart';
import 'student_registry_page.dart';
import 'classes_page.dart';
import 'attendance_page.dart';
import 'attendance_register_page.dart';
import 'admin_academic_pages.dart';
import 'family_accounts_page.dart';
import 'school_curriculum_page.dart';
import 'school_password_dialog.dart';
import 'admin_overview.dart';
import 'donations_page.dart';
import 'teacher_teaching_pages.dart';
import 'teacher_students_page.dart';
import 'teacher_courses_page.dart';
import 'teacher_quran_page.dart';
import 'parent_portal_page.dart';
import 'family_messages_page.dart';
import 'assessments_page.dart';
import 'student_reports_page.dart';
import 'learner_portal_page.dart';
import 'learner_courses_page.dart';
import 'learner_progress_page.dart';
import 'learner_billing_page.dart';
import 'learner_updates_page.dart';
import 'media_player_preview.dart';

class SectionSpec {
  const SectionSpec(this.title, this.path, this.icon, this.purpose);

  final String title;
  final String path;
  final IconData icon;
  final String purpose;
}

List<SectionSpec> sectionsForRole(String role) => switch (role) {
  'ADMIN' => const [
    SectionSpec(
      'Overview',
      '/api/admin/overview',
      Icons.home_outlined,
      'Your foundation at a glance',
    ),
    SectionSpec(
      'Students',
      '/api/students?page=1&pageSize=20',
      Icons.groups_outlined,
      'Student records',
    ),
    SectionSpec(
      'Classes',
      '/api/classes',
      Icons.menu_book_outlined,
      'Classes across the school',
    ),
    SectionSpec(
      'Teachers',
      '/api/admin/teachers',
      Icons.person_outline,
      'Teaching accounts, assignments and workload',
    ),
    SectionSpec(
      'Subjects',
      '/api/admin/subjects',
      Icons.layers_outlined,
      'Manage the subject catalog and learning courses',
    ),
    SectionSpec(
      'Attendance',
      '/api/reports/attendance/summary',
      Icons.event_available_outlined,
      'Daily registers and attendance history',
    ),
    SectionSpec(
      'Donations',
      '/api/fundraising/overview',
      Icons.favorite_outline,
      'Manage donors, campaigns and contributions',
    ),
    SectionSpec(
      'Finance',
      '/api/reports/finance/home',
      Icons.account_balance_wallet_outlined,
      'Financial overview',
    ),
    SectionSpec(
      'Courses',
      '/api/courses',
      Icons.auto_stories_outlined,
      'Online courses and subjects',
    ),
    SectionSpec(
      'Course access',
      '/api/courses/access-requests',
      Icons.verified_user_outlined,
      'Requests for office review',
    ),
    SectionSpec(
      'Assessment Review',
      '/api/assessments',
      Icons.fact_check_outlined,
      'Review and publish teacher-recorded results.',
    ),
    SectionSpec(
      'Reports',
      '/api/student-reports',
      Icons.description_outlined,
      'Set reporting periods, review and publish student learning reports.',
    ),
    SectionSpec(
      'Family accounts',
      '/api/users?role=PARENT',
      Icons.family_restroom_outlined,
      'Manage family sign-in numbers for linked parent accounts.',
    ),
    SectionSpec(
      'Curriculum',
      '/api/school-curriculum',
      Icons.menu_book_outlined,
      'Adopt published frameworks for your classes.',
    ),
  ],
  'ACCOUNTANT' => const [
    SectionSpec(
      'Home',
      '/api/reports/finance/home',
      Icons.home_outlined,
      'School fees, payment records and follow-up in one workspace.',
    ),
    SectionSpec(
      'Invoices',
      '/api/invoices?page=1&pageSize=20',
      Icons.receipt_long_outlined,
      'Check invoice balances and follow each payment trail.',
    ),
    SectionSpec(
      'Payments',
      '/api/payments?page=1&pageSize=20',
      Icons.payments_outlined,
      'Verify payment status and view confirmed receipts.',
    ),
    SectionSpec(
      'Course access',
      '/api/courses/access-requests',
      Icons.verified_user_outlined,
      'Follow learner requests through invoices and payments.',
    ),
    SectionSpec(
      'Fee structures',
      '/api/fee-structures',
      Icons.price_change_outlined,
      'Set school billing rates and review existing fee structures.',
    ),
    SectionSpec(
      'Expenses',
      '/api/expenses',
      Icons.account_balance_wallet_outlined,
      'Record school costs and keep clear expense records.',
    ),
    SectionSpec(
      'Financial reports',
      '/api/reports/finance/monthly-summary',
      Icons.assessment_outlined,
      'Review monthly collections and expenses, with CSV exports.',
    ),
    SectionSpec(
      'Finance inbox',
      '/api/public-inquiries',
      Icons.mark_email_unread_outlined,
      'Follow up finance questions received by the school office.',
    ),
  ],
  'TEACHER' => const [
    SectionSpec(
      'Dashboard',
      '/api/teacher-workspace/overview',
      Icons.home_outlined,
      'Your classes, learners and teaching tasks in one place.',
    ),
    SectionSpec(
      'My Classes',
      '/api/teacher-workspace/classes',
      Icons.co_present_outlined,
      'Open a class to record attendance and follow student progress.',
    ),
    SectionSpec(
      'My Students',
      '/api/teacher-workspace/students',
      Icons.people_outline,
      'See individual learning records and identify where support is needed.',
    ),
    SectionSpec(
      "Qur'an Tracking",
      '/api/teacher-workspace/quran',
      Icons.menu_book_outlined,
      'Record exactly what each learner read, memorised or revised.',
    ),
    SectionSpec(
      'Attendance',
      '/api/attendance/register',
      Icons.calendar_month_outlined,
      'Record class attendance. Unmarked students stay unmarked.',
    ),
    SectionSpec(
      'My courses',
      '/api/teaching/courses',
      Icons.auto_stories_outlined,
      'Your assigned online courses',
    ),
    SectionSpec(
      'School updates',
      '/api/announcements',
      Icons.campaign_outlined,
      'Notices for teaching staff',
    ),
    SectionSpec(
      'Parent Communication',
      '/api/family-messages/conversations',
      Icons.chat_bubble_outline,
      'Private conversations with verified parents of your assigned students.',
    ),
    SectionSpec(
      'Assessments',
      '/api/assessments',
      Icons.fact_check_outlined,
      'Record scores and feedback, then submit for review.',
    ),
    SectionSpec(
      'Reports',
      '/api/student-reports',
      Icons.description_outlined,
      'Review each learner\'s progress and prepare reports for administrator review.',
    ),
    SectionSpec(
      'Curriculum',
      '/api/school-curriculum',
      Icons.menu_book_outlined,
      'Read curriculum adopted by your assigned classes.',
    ),
  ],
  'PARENT' => const [
    SectionSpec(
      'Dashboard',
      '/api/parent-portal/me',
      Icons.home_outlined,
      "An overview of your children's learning and school updates.",
    ),
    SectionSpec(
      'My Children',
      '/api/parent-portal/students',
      Icons.people_outline,
      "View your children's profiles, classes and learning records.",
    ),
    SectionSpec(
      'Attendance',
      '/family/attendance',
      Icons.calendar_month_outlined,
      "View your child's attendance records and school notes.",
    ),
    SectionSpec(
      "Qur'an Progress",
      '/family/quran',
      Icons.menu_book_outlined,
      "Follow reading, memorisation and revision, one ayah at a time.",
    ),
    SectionSpec(
      'School updates',
      '/api/parent-portal/announcements',
      Icons.campaign_outlined,
      'Published notices from your school.',
    ),
    SectionSpec(
      'Payments',
      '/family/payments',
      Icons.payments_outlined,
      "Your child's invoices and confirmed payment records.",
    ),
    SectionSpec(
      'Support',
      '/family/support',
      Icons.support_agent_outlined,
      'Find answers and contact the school office.',
    ),
    SectionSpec(
      'Messages',
      '/api/family-messages/conversations',
      Icons.chat_bubble_outline,
      "Stay connected with your child's assigned teacher.",
    ),
    SectionSpec(
      'Academic Progress',
      '/family/academic',
      Icons.bar_chart_outlined,
      "Your child's published subject scores and teacher feedback.",
    ),
    SectionSpec(
      "Reports",
      "/family/reports",
      Icons.description_outlined,
      "View and download your child's published learning reports.",
    ),
  ],
  'LEARNER' => const [
    SectionSpec(
      'Home',
      '/api/learner/me',
      Icons.home_outlined,
      'Your classes, learning records and published results in one place.',
    ),
    SectionSpec(
      'My courses',
      '/api/learner/courses',
      Icons.auto_stories_outlined,
      'Courses open to you',
    ),
    SectionSpec(
      'My progress',
      '/api/learner/progress',
      Icons.trending_up_outlined,
      'Your learning progress',
    ),
    SectionSpec(
      'My billing',
      '/api/learner/finance',
      Icons.receipt_long_outlined,
      'Your invoices',
    ),
    SectionSpec(
      'My updates',
      '/api/learner/announcements',
      Icons.campaign_outlined,
      'Your learning notices',
    ),
    SectionSpec(
      'Classes',
      '/api/learner/workspace/classes',
      Icons.calendar_month_outlined,
      'Your assigned class timetable and upcoming lessons.',
    ),
    SectionSpec(
      'Attendance',
      '/api/learner/workspace/attendance',
      Icons.event_available_outlined,
      'Every recorded day counts. View your attendance history.',
    ),
    SectionSpec(
      "Qur'an Progress",
      '/api/learner/workspace/quran',
      Icons.menu_book_outlined,
      'Follow your memorisation, reading and revision records.',
    ),
    SectionSpec(
      'Academic Progress',
      '/api/learner/workspace/academic',
      Icons.bar_chart_outlined,
      'Your published assessments and teacher feedback.',
    ),
    SectionSpec(
      'Reports',
      '/api/learner/workspace/reports',
      Icons.description_outlined,
      'View and download your published learning reports.',
    ),
  ],
  _ => const [],
};

class _WorkspaceVisit {
  const _WorkspaceVisit(
    this.index, {
    this.classId,
    this.student,
    this.childId,
    this.threadId,
    this.finance,
    this.period,
    this.courseLocation,
  });
  final int index;
  final String? classId, childId, threadId;
  final Map<String, dynamic>? student;
  final Map<String, dynamic>? period;
  final FinanceDestination? finance;
  final TeacherCourseLocation? courseLocation;

  bool sameAs(_WorkspaceVisit other) =>
      index == other.index &&
      classId == other.classId &&
      student?['id'] == other.student?['id'] &&
      period?['id'] == other.period?['id'] &&
      period?['learnedOn'] == other.period?['learnedOn'] &&
      childId == other.childId &&
      threadId == other.threadId &&
      finance?.key == other.finance?.key;
}

class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({super.key, required this.state});

  final AppState state;

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  final contentFocus = FocusNode(debugLabel: 'Workspace content');
  int selectedIndex = 0;
  int refreshToken = 0;
  bool collapsed = false;
  bool navigating = false;
  final visits = <_WorkspaceVisit>[];
  late Future<dynamic> currentData;
  late List<SectionSpec> sections;

  final messagesKey = GlobalKey<FamilyMessagesPageState>();
  final quranKey = GlobalKey<TeacherQuranPageState>();
  final coursesKey = GlobalKey<TeacherCoursesPageState>();
  TeacherCourseLocation? teachingCourseLocation;
  String? teachingClassId;
  Map<String, dynamic>? teachingPeriod;
  String? familyChildId;
  String? familyThreadId;
  FinanceDestination financeDestination = const FinanceDestination(0);
  Map<String, dynamic>? teachingStudent;
  bool openTeachingProfile = false;

  bool get dedicated =>
      sections[selectedIndex].path == '/api/student-reports' ||
      sections[selectedIndex].path == '/api/assessments' ||
      sections[selectedIndex].path == '/api/family-messages/conversations' ||
      widget.state.session?.role == 'PARENT' ||
      widget.state.session?.role == 'ACCOUNTANT' ||
      (widget.state.session?.role == 'TEACHER' && selectedIndex == 5) ||
      (widget.state.session?.role == 'LEARNER' &&
          (selectedIndex <= 1 || selectedIndex >= 5)) ||
      (widget.state.session?.role == 'TEACHER' && selectedIndex <= 4) ||
      [
        'Students',
        'Classes',
        'My classes',
        'Attendance',
        'Teachers',
        'Family accounts',
        'Curriculum',
        'Subjects',
        'Donations',
      ].contains(sections[selectedIndex].title);

  @override
  void dispose() {
    contentFocus.dispose();
    super.dispose();
  }

  Future<dynamic> loadCurrent() {
    final request = dedicated
        ? Future<dynamic>.value(null)
        : widget.state.load(sections[selectedIndex].path);
    // Navigation may finish its request before the next frame subscribes.
    request.ignore();
    return request;
  }

  @override
  void initState() {
    super.initState();
    sections = sectionsForRole(widget.state.session!.role);
    final remembered = sections.indexWhere(
      (s) => s.path == widget.state.rememberedSection,
    );
    selectedIndex = remembered < 0 ? 0 : remembered;
    financeDestination = FinanceDestination(selectedIndex);
    currentData = sections.isEmpty ? Future.value(null) : loadCurrent();
  }

  Future<bool> leaveTeacherDraft() async {
    if (!(await coursesKey.currentState?.confirmLeave() ?? true)) return false;
    if (!(await quranKey.currentState?.confirmLeave() ?? true)) return false;
    return await messagesKey.currentState?.confirmLeave() ?? true;
  }

  _WorkspaceVisit get currentVisit => _WorkspaceVisit(
    selectedIndex,
    classId: teachingClassId,
    student: teachingStudent,
    period: teachingPeriod,
    courseLocation: coursesKey.currentState != null
        ? coursesKey.currentState!.currentLocation
        : teachingCourseLocation,
    childId: familyChildId,
    threadId: familyThreadId,
    finance: widget.state.session?.role == 'ACCOUNTANT'
        ? financeDestination
        : null,
  );

  bool get canGoBack => visits.isNotEmpty || selectedIndex != 0;

  Future<void> navigate(
    _WorkspaceVisit visit, {
    bool back = false,
    bool home = false,
    bool resetTeacherCourse = false,
  }) async {
    if (navigating || visit.index < 0 || visit.index >= sections.length) return;
    if (visit.sameAs(currentVisit) && !home && !back) {
      scaffoldKey.currentState?.closeDrawer();
      return;
    }
    navigating = true;
    try {
      if (!await leaveTeacherDraft() || !mounted) return;
      contentFocus.requestFocus();
      setState(() {
        if (home) {
          visits.clear();
        } else if (back) {
          if (visits.isNotEmpty) visits.removeLast();
        } else {
          visits.add(currentVisit);
          if (visits.length > 30) visits.removeAt(0);
        }
        if (back) {
          teachingCourseLocation = visit.courseLocation;
        } else if (resetTeacherCourse) {
          teachingCourseLocation = null;
        }
        selectedIndex = visit.index;
        teachingClassId = visit.classId;
        teachingStudent = visit.student;
        teachingPeriod = visit.period;
        openTeachingProfile =
            !back && visit.index == 2 && visit.student != null;
        familyChildId = visit.childId;
        familyThreadId = visit.threadId;
        financeDestination = visit.finance ?? FinanceDestination(visit.index);
        widget.state.rememberSection(sections[selectedIndex].path);
        currentData = loadCurrent();
      });
      scaffoldKey.currentState?.closeDrawer();
    } finally {
      navigating = false;
    }
  }

  void goHome() => navigate(
    _WorkspaceVisit(
      0,
      classId: teachingClassId,
      childId: familyChildId,
      finance: widget.state.session?.role == 'ACCOUNTANT'
          ? const FinanceDestination(0)
          : null,
    ),
    home: true,
  );

  Future<void> goBack() async {
    if (scaffoldKey.currentState?.isDrawerOpen ?? false) {
      scaffoldKey.currentState?.closeDrawer();
      return;
    }
    if (navigating) return;
    final messages = messagesKey.currentState;
    if (messages != null && messages.hasInboxBackStep) {
      navigating = true;
      try {
        await messages.closeThread();
      } finally {
        navigating = false;
      }
      return;
    }
    if (visits.isEmpty) {
      if (selectedIndex != 0) goHome();
      return;
    }
    navigate(visits.last, back: true);
  }

  void openTeacher(
    int index, {
    String? classId,
    Map<String, dynamic>? student,
  }) {
    navigate(
      _WorkspaceVisit(
        index,
        classId: classId ?? teachingClassId,
        student: student,
      ),
      resetTeacherCourse: index == 5,
    );
  }

  void openFinance(FinanceDestination destination) =>
      navigate(_WorkspaceVisit(destination.page, finance: destination));

  void selectSection(int index) {
    if (index == 0) {
      goHome();
    } else if (widget.state.session?.role == 'ACCOUNTANT') {
      openFinance(FinanceDestination(index));
    } else if (index != selectedIndex) {
      navigate(
        _WorkspaceVisit(
          index,
          classId: teachingClassId,
          childId: familyChildId,
        ),
      );
    } else {
      scaffoldKey.currentState?.closeDrawer();
    }
  }

  void rememberClass(String id) {
    final next = id.isEmpty ? null : id;
    if (teachingClassId != next) {
      teachingStudent = null;
      teachingPeriod = null;
    }
    // Page controls own their rebuild; navigation reads this latest selection.
    teachingClassId = next;
  }

  void openLearningRecord(LearningRecordPage page, String classId) {
    final role = widget.state.session?.role;
    final index = switch ((role, page)) {
      ('TEACHER', LearningRecordPage.attendance) => 4,
      ('TEACHER', LearningRecordPage.quran) => 3,
      ('TEACHER', LearningRecordPage.assessments) => 8,
      ('TEACHER', LearningRecordPage.reports) => 9,
      ('ADMIN', LearningRecordPage.attendance) => 5,
      ('ADMIN', LearningRecordPage.assessments) => 10,
      ('ADMIN', LearningRecordPage.reports) => 11,
      _ => -1,
    };
    if (index >= 0) navigate(_WorkspaceVisit(index, classId: classId));
  }

  void openRelated(int index) {
    if (widget.state.session?.role == 'TEACHER' && index <= 4) {
      openTeacher(index, classId: teachingClassId, student: teachingStudent);
    } else {
      selectSection(index);
    }
  }

  void requestSignOut() async {
    if (!await leaveTeacherDraft() || !mounted) return;
    await widget.state.signOut();
  }

  void changePassword() async {
    if (!await leaveTeacherDraft() || !mounted) return;
    final changed = await showSchoolPasswordDialog(
      context,
      widget.state.submit,
    );
    if (changed) await widget.state.signOut();
  }

  void refresh() async {
    if (!await leaveTeacherDraft() || !mounted) return;
    quranKey.currentState?.refreshPage();
    setState(() {
      refreshToken++;
      currentData = loadCurrent();
    });
  }

  Widget pageContent(AuthSession session) {
    if (session.role == 'TEACHER' && selectedIndex == 5) {
      return TeacherCoursesPage(
        key: coursesKey,
        remove: widget.state.remove,
        update: widget.state.update,
        upload: widget.state.uploadLesson,
        submit: widget.state.submit,
        load: widget.state.load,
        apiBaseUrl: widget.state.api.baseUrl,
        refreshToken: refreshToken,
        initialLocation: teachingCourseLocation,
        classId: teachingClassId,
        onRecordLearning: (location, target) {
          final index = target == TeacherLearningDestination.quran
              ? 3
              : sections.indexWhere(
                  (section) => section.path == '/api/assessments',
                );
          if (index < 0) return;
          teachingCourseLocation = location;
          openTeacher(
            index,
            classId: teachingClassId,
            student: teachingStudent,
          );
        },
      );
    }
    final section = sections[selectedIndex];
    if (session.role == 'ACCOUNTANT') {
      if (selectedIndex == 6) {
        return FinanceReportsPage(
          load: widget.state.load,
          exportCsv: widget.state.exportCsv,
          refreshToken: refreshToken,
        );
      }
      if (selectedIndex >= 4) {
        return FinanceOperationsPage(
          key: ValueKey('finance-operations-$selectedIndex'),
          page: selectedIndex,
          load: widget.state.load,
          submit: widget.state.submit,
          update: widget.state.update,
          refreshToken: refreshToken,
        );
      }
      return AccountantPage(
        key: ValueKey('finance-${financeDestination.key}'),
        load: widget.state.load,
        destination: financeDestination,
        onOpen: openFinance,
        refreshToken: refreshToken,
      );
    }
    if (section.path == '/api/student-reports') {
      return StudentReportsPage(
        load: widget.state.load,
        submit: widget.state.submit,
        admin: session.role == 'ADMIN',
        initialClassId: teachingClassId,
        onClassChanged: rememberClass,
        onOpenRecord: openLearningRecord,
        refreshToken: refreshToken,
      );
    }
    if (section.path == '/api/announcements' && session.role == 'TEACHER') {
      return SchoolUpdatesPage(
        load: widget.state.load,
        refreshToken: refreshToken,
      );
    }
    if (section.path == '/api/assessments') {
      return AssessmentsPage(
        load: widget.state.load,
        submit: widget.state.submit,
        admin: session.role == 'ADMIN',
        initialClassId: teachingClassId,
        onClassChanged: rememberClass,
        onOpenRecord: openLearningRecord,
        refreshToken: refreshToken,
      );
    }
    if (section.path == '/api/family-messages/conversations') {
      return FamilyMessagesPage(
        key: messagesKey,
        load: widget.state.load,
        submit: widget.state.submit,
        userId: session.userId,
        teacherMode: session.role == 'TEACHER',
        initialChildId: familyChildId,
        initialThreadId: familyThreadId,
        onParentOpen: (page, childId) =>
            navigate(_WorkspaceVisit(page, childId: childId ?? familyChildId)),
        refreshToken: refreshToken,
      );
    }
    if (session.role == 'LEARNER' && section.path == '/api/learner/announcements') {
      return PageResult(
        future: currentData,
        onRetry: refresh,
        builder: (data) => LearnerUpdatesPage(notices: recordList(data)),
      );
    }
    if (session.role == 'LEARNER' && section.path == '/api/learner/finance') {
      return PageResult(
        future: currentData,
        onRetry: refresh,
        builder: (data) => LearnerBillingPage(invoices: recordList(data)),
      );
    }
    if (session.role == 'LEARNER' && section.path == '/api/learner/progress') {
      return LearnerProgressPage(
        onQuran: () => selectSection(7),
        onAssessments: () => selectSection(8),
        load: widget.state.load,
        submit: widget.state.submit,
        apiBaseUrl: widget.state.api.baseUrl,
        refreshToken: refreshToken,
        onBrowse: () => selectSection(1),
      );
    }
    if (session.role == 'LEARNER' && selectedIndex == 1) {
      return LearnerCoursesPage(
        embeddedCourses: true,
        load: widget.state.load,
        submit: widget.state.submit,
        apiBaseUrl: widget.state.api.baseUrl,
        refreshToken: refreshToken,
      );
    }
    if (session.role == 'LEARNER' &&
        (selectedIndex == 0 || selectedIndex >= 5)) {
      return LearnerPortalPage(
        key: ValueKey('learner-$selectedIndex'),
        learningLibrary: selectedIndex == 0
            ? (schedule) => LearnerLearningHome(
                schedule: schedule,
                load: widget.state.load,
                submit: widget.state.submit,
                apiBaseUrl: widget.state.api.baseUrl,
                refreshToken: refreshToken,
                onBrowse: () => selectSection(1),
              )
            : null,
        load: widget.state.load,
        page: selectedIndex,
        onOpen: selectSection,
        refreshToken: refreshToken,
      );
    }
    if (session.role == 'PARENT') {
      return ParentPortalPage(
        load: widget.state.load,
        submit: widget.state.submit,
        page: selectedIndex,
        childId: familyChildId,
        refreshToken: refreshToken,
        onChildSelected: (id) => setState(() => familyChildId = id),
        openTeacherThread: (child, teacher) async {
          final result = recordMap(
            await widget.state.submit('/api/family-messages/conversations', {
              'studentId': child,
              'contactId': teacher,
            }),
          );
          if (result['id'] == null ||
              recordMap(result['student'])['id']?.toString() != child ||
              recordMap(result['contact'])['id']?.toString() != teacher) {
            throw StateError('Conversation unavailable');
          }
          return result['id'].toString();
        },
        onThreadReady: (child, thread) =>
            navigate(_WorkspaceVisit(7, childId: child, threadId: thread)),
        onOpen: (index, {childId}) =>
            navigate(_WorkspaceVisit(index, childId: childId ?? familyChildId)),
      );
    }
    if (session.role == 'TEACHER' && selectedIndex <= 4) {
      return switch (selectedIndex) {
        0 => TeacherOverviewPage(
          load: widget.state.load,
          onOpen: openTeacher,
          onOpenPeriod: (period) => navigate(
            _WorkspaceVisit(3, classId: '${period['classId']}', period: period),
          ),
          refreshToken: refreshToken,
        ),
        1 => TeacherClassesPage(
          load: widget.state.load,
          onOpen: openTeacher,
          refreshToken: refreshToken,
        ),
        2 => TeacherStudentsPage(
          key: ValueKey(
            'teacher-students-$teachingClassId-${teachingStudent?['id']}',
          ),
          load: widget.state.load,
          submit: widget.state.submit,
          onOpen: openTeacher,
          initialClassId: teachingClassId,
          initialStudent: teachingStudent,
          openInitialProfile: openTeachingProfile,
          onClassChanged: rememberClass,
          refreshToken: refreshToken,
        ),
        3 => TeacherQuranPage(
          key: quranKey,
          load: widget.state.load,
          submit: widget.state.submit,
          teacherId: session.userId,
          initialClassId: teachingClassId,
          initialStudent: teachingStudent,
          initialPeriod: teachingPeriod,
          onContextChanged: (classId, student) {
            if (classId != teachingPeriod?['classId']) teachingPeriod = null;
            rememberClass(classId);
            teachingStudent = student;
          },
        ),
        _ => AttendanceRegisterPage(
          key: ValueKey('teacher-attendance-$teachingClassId'),
          load: widget.state.load,
          submit: widget.state.submit,
          refreshToken: refreshToken,
          teacherMode: true,
          initialClassId: teachingClassId,
          onClassChanged: rememberClass,
        ),
      };
    }
    if (session.role == 'ADMIN' && selectedIndex == 0) {
      return PageResult(
        future: currentData,
        onRetry: refresh,
        builder: (data) => AdminOverview(
          report: recordMap(data),
          onOpen: selectSection,
          submit: widget.state.submit,
          onChanged: refresh,
        ),
      );
    }
    switch (section.title) {
      case 'Curriculum':
        return SchoolCurriculumPage(
          initialClassId: session.role == 'TEACHER' ? teachingClassId : null,
          onClassChanged: session.role == 'TEACHER' ? rememberClass : null,
          onOpenAssessments: session.role == 'TEACHER'
              ? (classId) => openTeacher(8, classId: classId)
              : null,
          load: widget.state.load,
          submit: widget.state.submit,
          isAdmin: session.role == 'ADMIN',
          embedded: true,
          refreshToken: refreshToken,
        );
      case 'Family accounts':
        return FamilyAccountsPage(
          load: widget.state.load,
          submit: widget.state.submit,
          refreshToken: refreshToken,
        );
      case 'Teachers':
        return TeachersPage(
          load: widget.state.load,
          submit: widget.state.submit,
          refreshToken: refreshToken,
        );
      case 'Subjects':
        return SubjectsPage(
          load: widget.state.load,
          submit: widget.state.submit,
          refreshToken: refreshToken,
        );
      case 'Donations':
        return DonationsPage(
          load: widget.state.load,
          submit: widget.state.submit,
          refreshToken: refreshToken,
        );
      case 'Students':
        return StudentRegistryPage(
          load: widget.state.load,
          submit: session.role == 'ADMIN' ? widget.state.submit : null,
          refreshToken: refreshToken,
        );
      case 'Classes':
      case 'My classes':
        return ClassesPage(
          load: widget.state.load,
          refreshToken: refreshToken,
          submit: session.role == 'ADMIN' ? widget.state.submit : null,
        );
      case 'Attendance':
        if (session.role == 'ADMIN') {
          return AttendanceRegisterPage(
            load: widget.state.load,
            submit: widget.state.submit,
            initialClassId: teachingClassId,
            onClassChanged: rememberClass,
            refreshToken: refreshToken,
          );
        }
        return AttendancePage(
          load: widget.state.load,
          refreshToken: refreshToken,
        );
      default:
        return PageResult(
          future: currentData,
          onRetry: refresh,
          builder: (data) => selectedIndex == 0
              ? DashboardView(
                  role: session.role,
                  data: data,
                  onOpenSection: selectSection,
                )
              : SectionContent(
                  role: session.role,
                  title: section.title,
                  data: data,
                ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.state.session;
    if (session == null) return const SizedBox.shrink();
    if (sections.isEmpty) {
      return const Scaffold(
        body: Center(child: Text('No pages are available for this account.')),
      );
    }
    final mobile = AppLayoutScope.isMobile(context);
    final narrow =
        mobile ||
        MediaQuery.sizeOf(context).width < AfaqDesign.desktopBreakpoint;
    final section = sections[selectedIndex];
    final firstName = session.role == 'TEACHER'
        ? session.fullName.trim()
        : session.role == 'ADMIN' &&
              session.fullName.trim() == 'System Administrator'
        ? 'Admin'
        : session.fullName.trim().split(' ').first;
    final visibleTabs = sections.length > 4 ? 3 : sections.length;
    final items = sections.map((s) => (s.title, s.icon)).toList();

    Widget sidebar({bool rail = false, bool primary = false}) =>
        WorkspaceSidebar(
          items: items,
          selected: selectedIndex,
          onSelect: selectSection,
          roleLabel: _roleLabel(session.role),
          collapsed: rail,
          primary: primary,
          onClose: primary
              ? () => scaffoldKey.currentState?.closeDrawer()
              : null,
          pageOrder: workspacePageOrder(session.role),
        );

    final scaffold = Scaffold(
      key: scaffoldKey,
      backgroundColor: paper,
      drawer: narrow
          ? KeyboardScrollScope(
              child: Drawer(
                backgroundColor: ink,
                child: sidebar(primary: true),
              ),
            )
          : null,
      appBar: narrow
          ? AppBar(
              leading: WorkspaceSidebarToggle(
                control: SidebarControl.open,
                onPressed: () => scaffoldKey.currentState?.openDrawer(),
              ),
              toolbarHeight: 64,
              title: !mobile && session.role == 'ADMIN'
                  ? const BrandMark(compact: true)
                  : Text(
                      section.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
              actions: [
                WorkspaceRefreshButton(onRefresh: refresh),
                WorkspaceAccountMenu(
                  fullName: session.fullName,
                  roleLabel: _roleLabel(session.role),
                  compact: true,
                  onSignOut: requestSignOut,
                  onChangePassword: changePassword,
                  onMediaPreview: () => openMediaPlayerPreview(context),
                ),
              ],
            )
          : null,
      bottomNavigationBar: narrow
          ? NavigationBar(
              selectedIndex: selectedIndex < visibleTabs
                  ? selectedIndex
                  : visibleTabs,
              onDestinationSelected: (index) {
                if (index == visibleTabs && sections.length > visibleTabs) {
                  scaffoldKey.currentState?.openDrawer();
                } else {
                  selectSection(index);
                }
              },
              destinations: [
                for (var i = 0; i < visibleTabs; i++)
                  NavigationDestination(
                    icon: Icon(sections[i].icon),
                    selectedIcon: Icon(sections[i].icon, color: gold),
                    label: sections[i].title,
                  ),
                if (sections.length > visibleTabs)
                  const NavigationDestination(
                    icon: Icon(Icons.more_horiz_rounded),
                    label: 'More',
                  ),
              ],
            )
          : null,
      body: SafeArea(
        top: false,
        bottom: false,
        child: Row(
          children: [
            if (!narrow)
              WorkspaceDesktopSidebar(
                collapsed: collapsed,
                child: sidebar(rail: collapsed),
              ),
            Expanded(
              child: Column(
                children: [
                  if (!narrow)
                    WorkspaceTopBar(
                      fullName: session.fullName,
                      roleLabel: session.role == 'TEACHER'
                          ? 'Teacher account'
                          : _roleLabel(session.role),
                      pageTitle: section.title,
                      pageIcon: section.icon,
                      collapsed: collapsed,
                      onToggle: () => setState(() => collapsed = !collapsed),
                      onRefresh: refresh,
                      onSignOut: requestSignOut,
                      onChangePassword: changePassword,
                    ),
                  Expanded(
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFFAF9F6), Color(0xFFF4F6F8)],
                        ),
                      ),
                      child: Focus(
                        focusNode: contentFocus,
                        autofocus: true,
                        skipTraversal: true,
                        child: ListView(
                          primary: true,
                          key: PageStorageKey(
                            'workspace-${session.role}-$selectedIndex',
                          ),
                          padding: EdgeInsets.fromLTRB(
                            narrow ? 16 : 26,
                            narrow ? 24 : 28,
                            narrow ? 16 : 26,
                            24,
                          ),
                          children: [
                            PageSelection(
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 1560,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (selectedIndex == 0 &&
                                          session.role != 'PARENT' &&
                                          session.role != 'LEARNER')
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    session.role == 'TEACHER'
                                                        ? 'Dashboard'
                                                        : firstName,
                                                    style: TextStyle(
                                                      fontFamily:
                                                          AfaqDesign.bodyFont,
                                                      fontSize: narrow
                                                          ? 26
                                                          : 30,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      height: 1.2,
                                                      color: ink,
                                                    ),
                                                  ),
                                                  if (session.role ==
                                                      'TEACHER') ...[
                                                    const SizedBox(height: 8),
                                                    const Text(
                                                      'Overview of your classes, students and daily activities.',
                                                      style: TextStyle(
                                                        color: muted,
                                                        fontSize: 15,
                                                        height: 1.5,
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            if (!narrow &&
                                                session.role == 'TEACHER' &&
                                                selectedIndex == 0)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 20,
                                                  top: 12,
                                                ),
                                                child: FilledButton.icon(
                                                  onPressed: () =>
                                                      openTeacher(4),
                                                  icon: const Icon(
                                                    Icons
                                                        .calendar_month_outlined,
                                                    size: AfaqDesign.iconSmall,
                                                  ),
                                                  label: const Text(
                                                    'Take attendance',
                                                  ),
                                                ),
                                              ),
                                            if (!narrow &&
                                                session.role != 'TEACHER' &&
                                                session.role != 'PARENT' &&
                                                MediaQuery.sizeOf(
                                                      context,
                                                    ).width >=
                                                    1280)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 24,
                                                  top: 6,
                                                ),
                                                child: Row(
                                                  children: [
                                                    const Icon(
                                                      Icons
                                                          .calendar_today_outlined,
                                                      color: gold,
                                                      size: AfaqDesign.iconSize,
                                                    ),
                                                    const SizedBox(width: 10),
                                                    Text(
                                                      MaterialLocalizations.of(
                                                        context,
                                                      ).formatFullDate(
                                                        DateTime.now(),
                                                      ),
                                                      style: const TextStyle(
                                                        color: muted,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                      if (selectedIndex == 0 &&
                                          session.role != 'PARENT' &&
                                          session.role != 'LEARNER')
                                        const SizedBox(height: 24),
                                      KeyedSubtree(
                                        key: ValueKey('page-$selectedIndex'),
                                        child: pageContent(session),
                                      ),
                                      WorkspaceNextSteps(
                                        pages: [
                                          for (final index
                                              in relatedWorkspacePages(
                                                session.role,
                                                selectedIndex,
                                              ))
                                            (
                                              index: index,
                                              title: sections[index].title,
                                              purpose: sections[index].purpose,
                                              icon: sections[index].icon,
                                            ),
                                        ],
                                        onSelect: openRelated,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const WorkspaceFooter(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return PopScope(
      canPop: !canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) goBack();
      },
      // Navigation can be removed at responsive breakpoints. Keep it outside
      // the page's text-selection registry and select only laid-out content.
      child: SelectionContainer.disabled(child: scaffold),
    );
  }
}

String _roleLabel(String role) => switch (role) {
  'ADMIN' => 'Administration',
  'ACCOUNTANT' => 'Finance',
  'TEACHER' => 'Teacher workspace',
  'PARENT' => 'Parent',
  'LEARNER' => 'Learning',
  _ => 'Account',
};

class SectionContent extends StatelessWidget {
  const SectionContent({
    super.key,
    required this.role,
    required this.title,
    required this.data,
  });

  final String role;
  final String title;
  final dynamic data;

  @override
  Widget build(BuildContext context) {
    final map = data is Map<String, dynamic>
        ? data as Map<String, dynamic>
        : null;
    final records = data is List ? data as List : null;

    if (records != null) {
      if (records.isEmpty) {
        return const Card(
          child: Padding(
            padding: EdgeInsets.all(26),
            child: Text('Nothing to show here yet.'),
          ),
        );
      }
      return _RecordGrid(records: records);
    }

    if (map != null) {
      final metrics = metricsFor(role, title, map);
      final children = map['items'] is List
          ? map['items'] as List
          : map['students'] is List
          ? map['students'] as List
          : map['classes'] is List
          ? map['classes'] as List
          : map['courses'] is List
          ? map['courses'] as List
          : null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (metrics.isNotEmpty)
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final columns = width > 760
                    ? 3
                    : width > 470
                    ? 2
                    : 1;
                final cardWidth = (width - (columns - 1) * 12) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: metrics
                      .map(
                        (metric) => SizedBox(
                          width: cardWidth,
                          child: MetricCard(label: metric.$1, value: metric.$2),
                        ),
                      )
                      .toList(),
                );
              },
            ),
          if (children != null && children.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              role == 'PARENT'
                  ? 'Your children'
                  : title == 'Teaching home'
                  ? 'Your classes'
                  : 'Recent records',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            _RecordGrid(records: children),
          ],
          if (metrics.isEmpty && (children == null || children.isEmpty))
            const Card(
              child: Padding(
                padding: EdgeInsets.all(26),
                child: Text(
                  'Your information will appear here as it becomes available.',
                ),
              ),
            ),
        ],
      );
    }

    return const Card(
      child: Padding(
        padding: EdgeInsets.all(26),
        child: Text('Nothing to show here yet.'),
      ),
    );
  }
}

class _RecordGrid extends StatelessWidget {
  const _RecordGrid({required this.records});

  final List records;

  @override
  Widget build(BuildContext context) {
    final items = records.whereType<Map<String, dynamic>>().toList();
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760 ? 2 : 1;
        final width = (constraints.maxWidth - (columns - 1) * 14) / columns;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: items
              .map(
                (record) => SizedBox(
                  width: width,
                  child: RecordCard(record: record),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

List<(String, String)> metricsFor(
  String role,
  String title,
  Map<String, dynamic> data,
) {
  String value(dynamic source, String key) =>
      source is Map<String, dynamic> ? (source[key]?.toString() ?? '0') : '0';

  if (role == 'ADMIN' && title == 'Finance') {
    final finance = data['finance'];
    return [
      ('Invoices', value(finance?['invoices'], 'total')),
      ('Collected', value(finance?['collections'], 'collectedAmount')),
      ('Outstanding', value(finance?['invoices'], 'outstandingBalance')),
    ];
  }
  if (role == 'TEACHER' && title == 'Teaching home') {
    final summary = data['summary'];
    return [
      ('Classes', value(summary, 'assignedClasses')),
      ('Students', value(summary, 'assignedStudents')),
      ('Attendance today', value(summary, 'attendanceMarkedToday')),
    ];
  }
  if (role == 'PARENT') {
    return [
      (
        'Linked students',
        (data['students'] as List?)?.length.toString() ?? '0',
      ),
    ];
  }
  if (role == 'LEARNER' && title == 'Learning home') {
    final student = data['student'];
    return [
      ('Your name', value(student, 'fullName')),
      ('Admission number', value(student, 'admissionNo')),
      ('Study path', value(student, 'programCategory').replaceAll('_', ' ')),
    ];
  }
  if (role == 'LEARNER' && title == 'My progress') {
    final summary = data['summary'];
    return [
      ('Active courses', value(summary, 'activeCourses')),
      ('Completed lessons', value(summary, 'completedLessons')),
      ('Average progress', '${value(summary, 'averageProgressPercent')}%'),
    ];
  }
  return [];
}

class MetricCard extends StatelessWidget {
  const MetricCard({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final lower = label.toLowerCase();
    return DashboardMetric(
      label: label.toUpperCase(),
      value: value,
      icon: lower.contains('course')
          ? Icons.auto_stories_outlined
          : lower.contains('progress')
          ? Icons.trending_up_outlined
          : Icons.receipt_long_outlined,
      accent: lower.contains('outstanding') ? gold : blue,
    );
  }
}

class RecordCard extends StatelessWidget {
  const RecordCard({super.key, required this.record});

  final Map<String, dynamic> record;

  @override
  Widget build(BuildContext context) {
    final subject = record['subject'] is Map ? record['subject'] as Map : null;
    final course = record['course'] is Map ? record['course'] as Map : null;
    final lesson = record['lesson'] is Map ? record['lesson'] as Map : null;
    final currentClass = record['currentClass'] is Map
        ? record['currentClass'] as Map
        : null;
    final teacher = record['teacher'] is Map ? record['teacher'] as Map : null;
    final stats = record['stats'] is Map ? record['stats'] as Map : null;

    final title =
        lesson?['title'] ??
        record['title'] ??
        record['fullName'] ??
        record['invoiceNo'] ??
        record['name'] ??
        record['reference'] ??
        course?['title'] ??
        'Record';
    final summary =
        record['summary'] ??
        record['message'] ??
        record['level'] ??
        course?['title'];
    final status =
        record['status'] ??
        record['publicationStatus'] ??
        record['accessState'];
    final details = [
      if (record['admissionNo'] != null) record['admissionNo'].toString(),
      if (currentClass?['name'] != null) currentClass!['name'].toString(),
      if (teacher?['fullName'] != null) teacher!['fullName'].toString(),
      if (stats?['currentStudents'] != null)
        'Students: ${stats!['currentStudents']}',
      if (subject?['name'] != null) subject!['name'].toString(),
      if (record['amountDue'] != null)
        '${record['currency'] ?? 'TZS'} ${record['amountDue']}',
      if (record['amount'] != null)
        '${record['currency'] ?? 'TZS'} ${record['amount']}',
      if (record['balanceRemaining'] != null)
        'Balance ${record['balanceRemaining']}',
      if (record['progressPercent'] != null)
        '${record['progressPercent']}% complete',
    ].join('  •  ');
    final icon = record['admissionNo'] != null
        ? Icons.school_outlined
        : record['invoiceNo'] != null
        ? Icons.receipt_long_outlined
        : stats != null
        ? Icons.menu_book_outlined
        : record['message'] != null
        ? Icons.campaign_outlined
        : Icons.auto_stories_outlined;

    return SurfacePanel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 47,
            height: 47,
            decoration: BoxDecoration(
              color: blue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: blue, size: AfaqDesign.iconSize),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (status != null) ...[
                  const SizedBox(height: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: forest.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      status.toString().replaceAll('_', ' '),
                      style: const TextStyle(
                        color: forest,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
                if (summary != null && summary.toString().isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    summary.toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: muted, fontSize: 13),
                  ),
                ],
                if (details.isNotEmpty) ...[
                  const SizedBox(height: 11),
                  Text(
                    details,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF8B6A29),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
